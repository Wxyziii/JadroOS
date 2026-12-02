#!/usr/bin/env bash
# Automated Dock test in the nested KWin session (T1.3).
# Drives pointer and keyboard with jadro-fake-input (built with the decoration), reads the
# Dock's state over IPC and window state with KWin scripts on the session's private D-Bus.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/shell/tests/nested/dock-test.sh [output-dir]
#
# Launches System Settings from the Dock (installed in the dev VM). Prints PASS/FAIL per check,
# saves screenshots, exits 1 on any failure.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
out=${1:-$repo/out/dock-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "dock-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 python3; do
    command -v "$dep" >/dev/null || { echo "dock-test: missing $dep" >&2; exit 2; }
done

work=$(mktemp -d)
launcher=
clients=()
cleanup() {
    if declare -F restore_user_dock >/dev/null; then restore_user_dock; fi
    for pid in "${clients[@]}"; do kill "$pid" 2>/dev/null || true; done
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT

log=$work/session.log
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
SCREEN_H=768 # tools/dev-nested.sh output height
sleep 1.5    # desktop entries load asynchronously

# Pin/unpin below rewrites the user's Dock config (Quickshell state dir); keep a copy.
shell_id=$(sed -n 's/.*Shell ID: "\([0-9a-f]*\)".*/\1/p' "$log" | head -1)
user_dock=${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/by-shell/$shell_id/dock.json
[[ -n $shell_id ]] || { echo "dock-test: couldn't find the shell id" >&2; exit 1; }
if [[ -f $user_dock ]]; then cp -- "$user_dock" "$work/dock.json.saved"; fi
restore_user_dock() {
    if [[ -f $work/dock.json.saved ]]; then cp -- "$work/dock.json.saved" "$user_dock"; else rm -f -- "$user_dock"; fi
}

failures=0
check() {
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
# Query the dock state with a python expression over `d` (the JSON).
q() { ipc dock state | python3 -c "import json,sys; d=json.load(sys.stdin); v=$1; print(str(v).lower() if isinstance(v,bool) else v)"; }
# Screen center of the item with this key
xy() { ipc dock state | python3 -c "
import json,sys
d=json.load(sys.stdin)
i=[i for i in d['items'] if i['key']=='$1'][0]
print(i['x'], $SCREEN_H - i['fromBottom'])"; }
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
# "caption:minimized:active" for every app window (layer surfaces have no caption).
windows() {
    kwin_js "print('JADRO ' + workspace.windowList().filter(w => w.normalWindow && w.caption !== '')
        .map(w => w.caption + ':' + w.minimized + ':' + w.active).join('|'));"
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
park() { inj move 900 300 sleep 300; }

# 1. Pinned apps from config; uninstalled pins skipped.
keys=$(q "','.join(i['key'] for i in d['items'])")
check "installed pins in config order" $([[ $keys == *"systemsettings"* && $keys != *"dolphin"* ]]; echo $?) "$keys"
check "uninstalled pins reported as missing" $([[ $(q "'org.kde.dolphin.desktop' in d['missingPins']") == true ]]; echo $?)
check "no separator without unpinned apps" $([[ $(q "d['separatorIndex']") == -1 ]]; echo $?)
check "nothing running yet: no dots" $([[ $(q "any(i['running'] for i in d['items'])") == false ]]; echo $?)
shot 01-dock-rest

# 2. An unpinned app gets an icon after a separator.
open_window "Notes"
n=$(q "len(d['items'])")
check "running unpinned app appears after the pinned ones" $([[ $(q "d['items'][-1]['key']") == org.qt-project.qml && $(q "d['items'][-1]['pinned']") == false && $(q "d['separatorIndex']") == $((n - 1)) ]]; echo $?) "sep=$(q "d['separatorIndex']") n=$n"

# 3. Magnification and the name label on hover.
read -r sx sy < <(xy systemsettings)
inj move "$sx" "$sy" sleep 150 move $((sx + 2)) "$sy" sleep 400
check "hovering an icon reports it" $([[ $(q "d['items'][d['hoveredIndex']]['key'] if d['hoveredIndex']>=0 else ''") == systemsettings ]]; echo $?) "hovered=$(q "d['hoveredIndex']") at $sx,$sy; icons: $(q "[(i['key'],i['x'],i['fromBottom']) for i in d['items']]")"
shot 02-magnified
layout=$(ipc dock state | python3 -c "
import json,sys
g=[r for r in json.load(sys.stdin)['geometry'] if r]
overlap=any(a[0]+a[2] > b[0]+1 for a,b in zip(g, g[1:]))
bottoms={a[1]+a[3] for a in g}
grown=max(a[2] for a in g) > min(a[2] for a in g)
print('ok' if grown and not overlap and max(bottoms)-min(bottoms) <= 1 else 'bad %s' % g)")
check "magnified icons grow, don't overlap and share a baseline" $([[ $layout == ok ]]; echo $?) "$layout"
park
check "leaving the Dock ends hover" $([[ $(q "d['hoveredIndex']") == -1 ]]; echo $?)

# 4. Clicking a pinned app that isn't running launches it.
read -r sx sy < <(xy systemsettings)
inj move "$sx" "$sy" sleep 200 click sleep 300
check "click launches: launching indicator" $([[ $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['launching']") == true || $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['running']") == true ]]; echo $?)
for ((i = 0; i < 40; i++)); do
    [[ $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['running']") == true ]] && break
    sleep 0.5
done
check "launched app is running (dot) and active" $([[ $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['running']") == true && $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['launching']") == false ]]; echo $?)
park
sleep 1.5
shot 03-running

# 5. Clicking a running app with only minimized windows brings its window back.
kwin_js "workspace.windowList().filter(w => w.caption === 'Notes').forEach(w => w.minimized = true); print('JADRO ok');" >/dev/null
sleep 0.5
read -r nx ny < <(xy org.qt-project.qml)
inj move "$nx" "$ny" sleep 200 click sleep 900
w=$(windows)
check "click restores and activates a minimized app" $([[ $w == *"Notes:false:true"* ]]; echo $?) "$w"

# 6. Clicking another running app switches to it.
read -r sx sy < <(xy systemsettings)
inj move "$sx" "$sy" sleep 200 click sleep 900
check "click focuses a running app" $([[ $(q "[i for i in d['items'] if i['key']=='systemsettings'][0]['active']") == true ]]; echo $?)
park

# 7. Keyboard: focus, move, activate; Escape gives focus back.
ipc dock focus >/dev/null
sleep 0.4
check "IPC focus puts the Dock in keyboard mode" $([[ $(q "d['keyboardActive']") == true && $(q "d['focusedIndex']") == 0 ]]; echo $?)
last=$(( $(q "len(d['items'])") - 1 ))
inj key left sleep 300
check "Left wraps to the last icon" $([[ $(q "d['focusedIndex']") == "$last" ]]; echo $?) "focused=$(q "d['focusedIndex']")"
shot 04-keyboard
inj key enter sleep 900
check "Enter activates and leaves keyboard mode" $([[ $(q "d['keyboardActive']") == false && $(q "d['items'][-1]['active']") == true ]]; echo $?)
ipc dock focus >/dev/null
sleep 0.4
inj key escape sleep 900
w=$(windows)
check "Escape leaves and gives focus back to the app" $([[ $(q "d['keyboardActive']") == false && $w == *"Notes:false:true"* ]]; echo $?) "$w"

# 8. Pin and unpin (saved in the user's dock.json).
ipc dock unpin org.kde.spectacle.desktop >/dev/null
sleep 0.8
check "unpin removes the icon" $([[ $(q "'org.kde.spectacle' in [i['key'] for i in d['items']]") == false ]]; echo $?)
ipc dock pin org.kde.spectacle.desktop >/dev/null
sleep 0.8
check "pin adds it back at the end of the pinned group" $([[ $(q "'org.kde.spectacle' in [i['key'] for i in d['items'] if i['pinned']]") == true ]]; echo $?)
r=$(ipc dock pin no.such.app.desktop)
check "pinning an uninstalled app is refused" $([[ $r == error* ]]; echo $?) "$r"

# 9. Edits to the user's file from outside the shell apply live; a broken file means defaults.
printf '{"pinned": ["systemsettings.desktop"], "magnification": true}\n' > "$user_dock"
sleep 1.2
check "external edit of dock.json applies" $([[ $(q "[i['key'] for i in d['items'] if i['pinned']]") == "['systemsettings']" ]]; echo $?) "$(q "[i['key'] for i in d['items'] if i['pinned']]")"
printf 'not json{\n' > "$user_dock"
sleep 1.2
check "broken dock.json falls back to the defaults" $([[ $(q "len([i for i in d['items'] if i['pinned']])") -ge 3 ]]; echo $?) "$(q "[i['key'] for i in d['items'] if i['pinned']]")"
rm -f -- "$user_dock"

# 10. Full screen and zoomed windows: the Dock slides away and gives its space up; the bottom
# edge brings it back; leaving full screen restores it.
hidden() { q "d['hidden']"; }
wait_hidden() { for ((i = 0; i < 25; i++)); do [[ $(hidden) == "$1" ]] && return; sleep 0.2; done; }
notes_js="const w = workspace.windowList().find(w => w.caption === 'Notes');"
bottom() { kwin_js "$notes_js const g = w.frameGeometry; print('JADRO ' + Math.round(g.y + g.height));"; }
open_window "Other" 300x200
kwin_js "$notes_js w.minimized = false; workspace.activeWindow = w; print('JADRO ok');" >/dev/null
for mode in fullScreen zoomed; do
    on="w.fullScreen = true"; off="w.fullScreen = false"
    [[ $mode == fullScreen ]] || { on="w.setMaximize(true, true)"; off="w.setMaximize(false, false)"; }
    park
    kwin_js "$notes_js $on; print('JADRO ok');" >/dev/null
    wait_hidden true
    sleep 1
    check "$mode: the Dock hides" $([[ $(hidden) == true ]]; echo $?)
    check "$mode: the window reaches the bottom of the screen" $([[ $(bottom) == "$SCREEN_H" ]]; echo $?) "$(bottom)"
    shot "06-$mode-hidden"
    inj move 900 $((SCREEN_H - 1)) sleep 800
    check "$mode: the bottom edge brings the Dock back" $([[ $(hidden) == false ]]; echo $?)
    check "$mode: the window keeps its size meanwhile" $([[ $(bottom) == "$SCREEN_H" ]]; echo $?) "$(bottom)"
    read -r sx sy < <(xy systemsettings)
    inj move "$sx" "$sy" sleep 600
    check "$mode: it stays while the pointer is in it" $([[ $(hidden) == false ]]; echo $?)
    shot "07-$mode-revealed"
    park
    wait_hidden true
    check "$mode: moving away hides it again" $([[ $(hidden) == true ]]; echo $?)
    ipc dock focus >/dev/null; sleep 0.8
    check "$mode: keyboard focus shows it" $([[ $(hidden) == false ]]; echo $?)
    inj key escape sleep 800
    check "$mode: and Escape hides it" $([[ $(hidden) == true ]]; echo $?)
    kwin_js "$notes_js $off; print('JADRO ok');" >/dev/null
    wait_hidden false
    check "$mode: leaving brings the Dock back" $([[ $(hidden) == false ]]; echo $?)
done
shot 08-after-fullscreen

# 11. Dark appearance.
ipc appearance set dark >/dev/null
read -r sx sy < <(xy systemsettings)
inj move "$sx" "$sy" sleep 150 move $((sx + 2)) "$sy" sleep 500
shot 05-dark-magnified
park
ipc appearance set auto >/dev/null

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
# Apps launched from the Dock are clients of the nested compositor and exit with it.
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
