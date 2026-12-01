#!/usr/bin/env bash
# Automated menu bar test in the nested KWin session (T1.2).
# Drives pointer and keyboard with jadro-fake-input (KWin fake input; built with the decoration),
# reads the shell's state over IPC and window state with KWin scripts on the session's D-Bus.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/shell/tests/nested/menubar-test.sh [output-dir]
#
# Prints PASS/FAIL per check, saves screenshots to output-dir, exits 1 on any failure.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
out=${1:-$repo/out/menubar-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "menubar-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 python3; do
    command -v "$dep" >/dev/null || { echo "menubar-test: missing $dep" >&2; exit 2; }
done

work=$(mktemp -d)
launcher=
clients=()
cleanup() {
    for pid in "${clients[@]}"; do kill "$pid" 2>/dev/null || true; done
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT

log=$work/session.log
# KWin logs to the journal by default; force stderr so script output lands in our log.
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" timeout --kill-after=5s 300s \
    "$repo/desktop/compositor/decoration/dev/run-nested.sh" > "$log" 2>&1 &
launcher=$!
for ((i = 0; i < 150; i++)); do
    grep -aq "Configuration Loaded" "$log" && break
    kill -0 "$launcher" 2>/dev/null || break
    sleep 0.2
done
grep -aq "Configuration Loaded" "$log" || { cat "$log" >&2; exit 1; }
session=$(sed -n 's/^Nested session: //p' "$log")
config_dirs=$(sed -n 's/^  XDG_CONFIG_DIRS=\([^ ]*\) .*/\1/p' "$log")
bus=$(<"$session/bus")

failures=0
check() { # name, 0 = pass, detail
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
# One field of the menubar state, e.g. field app
field() { ipc menubar state | python3 -c "import json,sys; v=json.load(sys.stdin)['$1']; print(str(v).lower() if isinstance(v,bool) else v)"; }
inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
open_window() {
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$@" >/dev/null 2>&1 &
    clients+=($!)
    sleep 2
}
script_n=0
kwin_js() {
    script_n=$((script_n + 1))
    local file=$work/s$script_n.js name=jadro$script_n before
    printf '%s\n' "$1" > "$file"
    before=$(grep -ac "JADRO " "$log" || true)
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    sleep 0.4
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null || true
    grep -a "JADRO " "$log" | tail -n +"$((before + 1))" | sed 's/.*JADRO //' || true
}
# "caption:minimized:active" for every app window. The shell's layer surfaces also count as
# normal windows in KWin scripting; they have no caption, so they're left out.
windows() {
    kwin_js "print('JADRO ' + workspace.windowList().filter(w => w.normalWindow && w.caption !== '')
        .map(w => w.caption + ':' + w.minimized + ':' + w.active).join('|'));"
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
APP_X=80 # the app menu entry in the menu bar (after the JadroOS mark's system menu)
APP_Y=12
ITEM_X=90 # first menu item (About)
ITEM_Y=44

# 1. No window: the system name.
check "no focused app shows JadroOS" $([[ $(field app) == JadroOS && $(field hasApp) == false ]]; echo $?) "$(field app)"

# 2. Focused app name from KDE's task model.
open_window "Notes"
open_window "Second window"
check "focused app name from the task model" $([[ $(field app) == qml && $(field appId) == org.qt-project.qml ]]; echo $?) "$(field app)"

# 3. Mouse: click opens the menu with nothing highlighted; hovering highlights.
inj move "$APP_X" "$APP_Y" sleep 200 click sleep 500
check "click opens the app menu" $([[ $(field menuOpen) == true ]]; echo $?)
check "pointer-opened menu has no highlight" $([[ $(field highlighted) == -1 ]]; echo $?) "hl=$(field highlighted)"
inj move "$ITEM_X" "$ITEM_Y" sleep 100 move $((ITEM_X + 4)) "$ITEM_Y" sleep 300
check "hover highlights About" $([[ $(field highlighted) == 0 ]]; echo $?) "hl=$(field highlighted)"
shot 01-menu-light
inj key escape sleep 700
check "Escape closes the menu" $([[ $(field menuOpen) == false ]]; echo $?)
w=$(windows)
check "focus goes back to the app's window" $([[ $w == *"Second window:false:true"* ]]; echo $?) "$w"

# 4. Keyboard: focus the bar, open, move, close, leave.
ipc menubar focus >/dev/null
sleep 0.4
check "IPC focus puts the menu bar in keyboard mode" $([[ $(field keyboardActive) == true ]]; echo $?)
# Focus starts on the system menu (the JadroOS mark); the app menu is to its right.
inj key right sleep 200 key down sleep 400
check "Down opens the menu with the first item" $([[ $(field menuOpen) == true && $(field highlighted) == 0 ]]; echo $?) "hl=$(field highlighted)"
inj key down sleep 150 key down sleep 300
check "Down moves to Quit (separators skipped)" $([[ $(field highlighted) == 2 ]]; echo $?) "hl=$(field highlighted)"
inj key up sleep 300
check "Up moves back to Hide" $([[ $(field highlighted) == 1 ]]; echo $?) "hl=$(field highlighted)"
inj key escape sleep 400
check "Escape closes the menu, bar keeps the keyboard" $([[ $(field menuOpen) == false && $(field keyboardActive) == true ]]; echo $?)
inj key escape sleep 700
check "second Escape leaves the menu bar" $([[ $(field keyboardActive) == false ]]; echo $?)
check "app name survives keyboard mode" $([[ $(field app) == qml ]]; echo $?) "$(field app)"

# 5. About: a normal window named for the app; the bar keeps the app's name.
inj move "$APP_X" "$APP_Y" sleep 200 click sleep 500 move "$ITEM_X" "$ITEM_Y" sleep 100 move $((ITEM_X + 4)) "$ITEM_Y" sleep 200 click sleep 1200
w=$(windows)
check "About opens a window titled About qml" $([[ $w == *"About qml:false:true"* ]]; echo $?) "$w"
check "menu bar keeps the app name while About is focused" $([[ $(field app) == qml ]]; echo $?) "$(field app)"
shot 02-about
inj key enter sleep 700
check "Enter on OK closes About" $([[ $(field aboutVisible) == false ]]; echo $?)

# 6. Hide: every window of the app is minimized and stays minimized.
ipc menubar open >/dev/null
sleep 0.4
inj key down sleep 200 key enter sleep 1200
w=$(windows)
check "Hide minimizes all the app's windows" $([[ $w == *"Notes:true:false"* && $w == *"Second window:true:false"* ]]; echo $?) "$w"

# 7. Quit: every window of the app closes.
kwin_js "workspace.windowList().filter(w => w.normalWindow && w.caption !== '').forEach(w => { w.minimized = false; workspace.activeWindow = w; }); print('JADRO ok');" >/dev/null
sleep 0.8
ipc menubar open >/dev/null
sleep 0.4
inj key down sleep 150 key down sleep 200 key enter sleep 1500
w=$(windows)
check "Quit closes all the app's windows" $([[ -z $w ]]; echo $?) "$w"
check "no app left: JadroOS again" $([[ $(field app) == JadroOS ]]; echo $?) "$(field app)"

# 8. Dark appearance and reduce motion.
open_window "Notes"
ipc appearance set dark >/dev/null
ipc appearance reduceMotion true >/dev/null
sleep 0.5
check "reduce motion reaches the tokens" $([[ $(field reduceMotion) == true && $(field dark) == true ]]; echo $?)
ipc menubar focus >/dev/null
sleep 0.3
inj key right sleep 150 key down sleep 150 key down sleep 400
shot 03-menu-dark-keyboard
inj key escape sleep 200 key escape sleep 400
ipc appearance reduceMotion false >/dev/null

# 9. One switch: the shell's light/dark choice also sets the system color scheme, so app
# windows (and their title bars) follow it, not only the menu bar and Dock.
scheme() { XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kdeglobals --group General --key ColorScheme; }
pixel() { ffmpeg -loglevel error -i "$out/$1.png" -vf "crop=1:1:$2:$3" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs; }
# A point inside Notes' body, away from its text.
read -r bx by < <(kwin_js "const w = workspace.windowList().find(w => w.caption === 'Notes'); workspace.activeWindow = w; const g = w.frameGeometry; print('JADRO ' + Math.round(g.x + 20) + ' ' + Math.round(g.y + g.height - 20));")
wait_scheme() { for ((i = 0; i < 25; i++)); do [[ $(ipc appearance colorScheme) == "$1" && $(scheme) == "$1" ]] && break; sleep 0.2; done; sleep 1; }
wait_scheme JadroOSDark
shot 04-dark-everywhere
check "dark: the system color scheme is JadroOS Dark" $([[ $(scheme) == JadroOSDark ]]; echo $?) "scheme $(scheme), ipc $(ipc appearance colorScheme)"
read -r r g b <<<"$(pixel 04-dark-everywhere "$bx" "$by")"
check "dark: app windows turn dark too" $(( r + g + b < 3 * 90 ? 0 : 1 )) "window pixel $r $g $b at $bx $by"
ipc appearance set light >/dev/null
wait_scheme JadroOSLight
shot 05-light-everywhere
read -r r g b <<<"$(pixel 05-light-everywhere "$bx" "$by")"
check "light: the scheme and app windows turn light" $([[ $(scheme) == JadroOSLight ]] && (( r + g + b > 3 * 200 )); echo $?) "scheme $(scheme), window pixel $r $g $b"
ipc appearance set auto >/dev/null
sleep 1
check "auto follows the system scheme (light here)" $([[ $(ipc appearance get) == "auto (light)" ]]; echo $?) "$(ipc appearance get)"

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
