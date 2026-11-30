#!/usr/bin/env bash
# Window switcher (Alt+Tab) test in the nested KWin session (T2.1, acceptance UX-02).
# Presses real Alt+Tab through KWin fake input (jadro-fake-input, built with the decoration),
# reads the active window with KWin scripts on the session's private D-Bus, and checks that
# the switcher shows, walks windows most-recent-first, reverses with Shift, cancels with
# Escape, and leaves no keyboard grab behind.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/compositor/tabbox/tests/nested/switcher-test.sh [--dark] [output-dir]
#
# Alt+Tab needs KWin's global shortcuts, which tools/dev-nested.sh turns off. Until it has an
# option for that, this test runs a temporary copy of it without --no-global-shortcuts.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
if [[ ${1:-} == --dark ]]; then
    flag=(--dark) # dark color scheme for KWin and the test windows
    shift
fi
out=${1:-$repo/out/switcher-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "switcher-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 ffmpeg; do
    command -v "$dep" >/dev/null || { echo "switcher-test: missing $dep" >&2; exit 2; }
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

# Temporary launcher: tools/dev-nested.sh with global shortcuts on, paths pointing at the repo.
mkdir -p -- "$work/tools"
sed -e 's/ --no-global-shortcuts//' -e "s|\"\$script_dir/\.\./desktop/|\"$repo/desktop/|g" \
    "$repo/tools/dev-nested.sh" > "$work/tools/dev-nested.sh"
chmod +x "$work/tools/dev-nested.sh"
grep -q -- '--no-global-shortcuts' "$work/tools/dev-nested.sh" && { echo "switcher-test: couldn't enable global shortcuts" >&2; exit 1; }

log=$work/session.log
JADRO_DEV_NESTED="$work/tools/dev-nested.sh" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" \
    timeout --kill-after=5s 300s "$repo/desktop/compositor/decoration/dev/run-nested.sh" "${flag[@]}" > "$log" 2>&1 &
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
check() {
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
open_window() { # title
    # QT_FORCE_STDERR_LOGGING: the client's key log goes to its log file, not the journal.
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$1" 420x280 > "$work/client-$1.log" 2>&1 &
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
active() { kwin_js "print('JADRO ' + (workspace.activeWindow ? workspace.activeWindow.caption : 'none'));"; }
activate() { kwin_js "const w = workspace.windowList().find(w => w.caption === '$1'); w.minimized = false; workspace.activeWindow = w; print('JADRO ok');" >/dev/null; sleep 0.3; }
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
pixel() { ffmpeg -loglevel error -i "$out/$1.png" -vf "crop=1:1:$2:$3" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs; }
# Run a key sequence with Alt held in one injector run (a new run would release Alt), and
# take a screenshot `at` seconds in, while the switcher is open.
alt_sequence() { # name at keys...
    local name=$1 at=$2
    shift 2
    inj keydown alt sleep 150 "$@" sleep 900 keyup alt sleep 400 &
    local pid=$!
    sleep "$at"
    shot "$name"
    wait "$pid"
}

# Focus order Alpha, Beta, Gamma: most recent first is Gamma, Beta, Alpha.
open_window Alpha
open_window Beta
open_window Gamma
activate Gamma
inj move 980 740 sleep 200 # pointer out of the way (hover selects in the switcher)
shot 00-before

# 1. Alt+Tab once: the previous window; the switcher is visible while Alt is held.
alt_sequence 01-switcher-open 0.9 key tab
check "Alt+Tab goes to the previous window" $([[ $(active) == Beta ]]; echo $?) "$(active)"
# A point left of the windows and inside the switcher panel: wallpaper before, panel during.
before=$(pixel 00-before 150 500)
during=$(pixel 01-switcher-open 150 500)
check "the switcher is shown while Alt is held" $([[ $before != "$during" ]]; echo $?) "$before -> $during"

# 2. Most recent order: now Beta, Gamma, Alpha; Tab twice reaches Alpha.
alt_sequence 02-tab-twice 1.2 key tab sleep 200 key tab
check "Tab walks most-recent-first (Alt+Tab+Tab = Alpha)" $([[ $(active) == Alpha ]]; echo $?) "$(active)"

# 3. Shift reverses: from Alpha the order is Alpha, Beta, Gamma; Tab, Tab, Shift+Tab = Beta.
alt_sequence 03-shift-reverse 1.6 key tab sleep 200 key tab sleep 200 keydown shift key tab keyup shift
check "Shift+Tab goes back one" $([[ $(active) == Beta ]]; echo $?) "$(active)"

# 4. Shift reverses from the start: Alt+Shift+Tab = the least recent window.
inj keydown alt sleep 150 keydown shift key tab keyup shift sleep 900 keyup alt sleep 400
check "Alt+Shift+Tab goes to the least recent window" $([[ $(active) == Gamma ]]; echo $?) "$(active)"

# 5. Escape cancels: focus stays where it was.
alt_sequence 04-before-escape 1.0 key tab sleep 200 key tab sleep 400 key escape
check "Escape cancels and keeps the original focus" $([[ $(active) == Gamma ]]; echo $?) "$(active)"

# 6. No key grab left: typing reaches the focused window afterwards.
inj key space sleep 400
check "keys reach the focused window after switching" $(grep -q "JADRO-KEY Gamma 32" "$work/client-Gamma.log"; echo $?)
inj key enter sleep 300
check "Enter reaches the focused window too" $(grep -q "JADRO-KEY Gamma 16777220" "$work/client-Gamma.log"; echo $?)
# A leak is Tab, Escape or any other key reaching a window while the switcher had the
# keyboard. Modifier presses (Alt, Shift) are expected: they reach the focused app before Tab
# completes the shortcut, as on any desktop. Qt keys: Shift, Control, Meta, Alt.
leaked=$(grep -h -o -E "JADRO-KEY (Alpha|Beta) [0-9]+" "$work/client-Alpha.log" "$work/client-Beta.log" \
    | grep -v -E " (16777248|16777249|16777250|16777251)$" | sort | uniq -c | xargs || true)
check "no switcher keys leak to windows (Tab, Escape...)" $([[ -z $leaked ]]; echo $?) "$leaked"

# 7. Minimized windows are listed (and marked), and switching to one restores it.
kwin_js "workspace.windowList().find(w => w.caption === 'Alpha').minimized = true; print('JADRO ok');" >/dev/null
sleep 0.4
# Order now: Gamma (active), Beta, Alpha (minimized, kept in the focus chain).
alt_sequence 05-minimized 0.8 key tab sleep 200 key tab
w=$(kwin_js "const a = workspace.windowList().find(w => w.caption === 'Alpha'); print('JADRO ' + a.minimized + ' ' + a.active);")
check "switching to a minimized window restores it" $([[ $w == "false true" ]]; echo $?) "minimized active = $w"

# The panel is opaque (KWin's blur is off in the session): inside the panel, over a window
# and over the wallpaper, it's the same color.
pa=$(pixel 01-switcher-open 150 500)
pb=$(pixel 01-switcher-open 512 520)
# Within 3 per channel: rendering noise is ±1; a see-through panel differed by far more.
same=$(python3 -c "a='$pa'.split(); b='$pb'.split(); print(int(all(abs(int(x)-int(y)) <= 3 for x, y in zip(a, b))))")
check "the switcher panel is opaque" $([[ $same == 1 ]]; echo $?) "over wallpaper $pa, over a window $pb"

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
