#!/usr/bin/env bash
# Snap layout popup and edge-drag preview test in the nested KWin session (T2.3).
# Drives pointer and keyboard with jadro-fake-input, reads window geometry and the work area
# with KWin scripts, checks screenshot pixels for the popup and the drag preview.
#
#   cmake --build build/decoration
#   desktop/compositor/decoration/dev/snap-test.sh [--dark] [output-dir]
#
# The quarters and thirds come from the JadroOS Snap script (T2.2), which run-nested.sh loads.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
if [[ ${1:-} == --dark ]]; then
    flag=(--dark)
    shift
fi
out=${1:-$repo/out/snap-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "snap-test: build jadro-fake-input first (cmake --build build/decoration)" >&2; exit 2; }
for dep in qdbus6 ffmpeg python3; do
    command -v "$dep" >/dev/null || { echo "snap-test: missing $dep" >&2; exit 2; }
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
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" timeout --kill-after=5s 300s \
    "$here/run-nested.sh" "${flag[@]}" > "$log" 2>&1 &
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
open_window() {
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$here/TestWindow.qml" -- "$1" 440x300 >/dev/null 2>&1 &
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
find_js='function find(t) { return workspace.windowList().find(w => w.caption === t); }'
geometry() { # caption -> "x y w h"
    kwin_js "$find_js const g = find('$1').frameGeometry; print('JADRO ' + [g.x, g.y, g.width, g.height].map(Math.round).join(' '));"
}
area() { # caption -> work area "x y w h"
    kwin_js "$find_js const a = workspace.clientArea(KWin.MaximizeArea, find('$1')); print('JADRO ' + [a.x, a.y, a.width, a.height].map(Math.round).join(' '));"
}
reset() { # caption: back to a known floating place, active
    kwin_js "$find_js const w = find('$1'); if (w.tile) w.tile = null; w.setMaximize(false, false); w.minimized = false;
        w.frameGeometry = {x: 300, y: 200, width: 440, height: 300}; workspace.activeWindow = w; print('JADRO ok');" >/dev/null
    sleep 0.4
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
pixel() { ffmpeg -loglevel error -i "$out/$1.png" -vf "crop=1:1:$2:$3" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs; }
# Expected rectangle for a cell [column row columns rows] of the work area, rounded like the
# snap script; KWin's halves are checked with a 2 px tolerance.
expect() { # area-string column row columns rows
    python3 -c "
x,y,w,h=map(int,'$1'.split()); c,r,cs,rs=$2,$3,$4,$5
L=round(x+w*c/cs); T=round(y+h*r/rs); R=round(x+w*(c+1)/cs); B=round(y+h*(r+1)/rs)
print(L,T,R-L,B-T)"
}
near() { python3 -c "a='$1'.split(); b='$2'.split(); print(int(len(a)==4 and all(abs(int(x)-int(y))<=2 for x,y in zip(a,b))))"; }
GREEN_X=$((300 + 18 + 40)) # third light: inset 12 + radius 6 + 2 * (12 + 8)
GREEN_Y=$((200 + 14))
# Open the popup on Notes' green light (wherever the window is), pick the n-th item with the
# keyboard (1 = Fill).
pick() { # n
    local gx gy
    read -r gx gy _ < <(geometry Notes)
    inj move $((gx + 18 + 40)) $((gy + 14)) sleep 1100
    local keys=()
    for ((k = 0; k < $1; k++)); do keys+=(key down sleep 120); done
    inj "${keys[@]}" key enter sleep 900
    inj move 980 740 sleep 200
}

open_window Back
open_window Notes
reset Notes
inj move 980 740 sleep 300
shot 00-before
wa=$(area Notes)
# A maximized window hides the Dock and takes its space too.
read -r wax way waw _ <<<"$wa"
full="$wax $way $waw $((768 - way))"

# 1. Hovering the green light opens the layout popup (below and right of the button).
inj move "$GREEN_X" "$GREEN_Y" sleep 1100
shot 01-popup
check "hovering the green button opens the snap popup" $([[ $(pixel 00-before 450 470) != "$(pixel 01-popup 450 470)" ]]; echo $?) \
    "$(pixel 00-before 450 470) -> $(pixel 01-popup 450 470)"
inj key escape sleep 400 move 980 740 sleep 300
check "Escape closes it without changes" $([[ $(geometry Notes) == "300 200 440 300" ]]; echo $?) "$(geometry Notes)"

# 2. Every layout in the popup, chosen with the keyboard.
names=(Fill "Left Half" "Right Half" "Top Left" "Top Right" "Bottom Left" "Bottom Right" "Left Third" "Center Third" "Right Third")
cells=("0 0 1 1" "0 0 2 1" "1 0 2 1" "0 0 2 2" "1 0 2 2" "0 1 2 2" "1 1 2 2" "0 0 3 1" "1 0 3 1" "2 0 3 1")
for i in "${!names[@]}"; do
    reset Notes
    pick $((i + 1))
    [[ $i == 3 ]] && shot 02-after-quarter
    got=$(geometry Notes)
    want=$(expect "$wa" ${cells[$i]})
    [[ ${names[$i]} != Fill ]] || want=$full
    check "popup: ${names[$i]}" $([[ $(near "$got" "$want") == 1 ]]; echo $?) "got $got, want $want"
done
# Fill toggles: choosing it on a filled window restores it.
reset Notes
pick 1
pick 1
check "popup: Fill twice restores" $([[ $(geometry Notes) == "300 200 440 300" ]]; echo $?) "$(geometry Notes)"

# 3. A plain click still zooms (and doesn't open the popup); clicking again restores.
reset Notes
inj move "$GREEN_X" "$GREEN_Y" sleep 150 click sleep 700 move 980 740 sleep 300
check "clicking the green button still maximizes" $([[ $(near "$(geometry Notes)" "$full") == 1 ]]; echo $?) "$(geometry Notes)"
reset Notes

# 4. No popup on an inactive window (its layouts act on the active window).
kwin_js "$find_js workspace.activeWindow = find('Back'); print('JADRO ok');" >/dev/null
sleep 0.4
inj move 980 740 sleep 300
shot 03-inactive-before
inj move "$GREEN_X" "$GREEN_Y" sleep 1200
shot 03-inactive-hover
check "no popup on an inactive window" $([[ $(pixel 03-inactive-before 450 470) == "$(pixel 03-inactive-hover 450 470)" ]]; echo $?)
inj move 980 740 sleep 300

# 5. Edge drag: the JadroOS preview shows while dragging; releasing snaps to the left half.
reset Notes
inj move 980 740 sleep 300
shot 04-drag-before
inj move 520 214 sleep 200 press sleep 200 move 400 300 sleep 150 move 150 380 sleep 150 move 0 380 sleep 1800 release sleep 600 &
dragger=$!
sleep 1.7
shot 05-drag-preview
wait "$dragger"
# Inside the left half but away from the window: tinted by the preview during the drag.
check "edge-drag preview shows the target" $([[ $(pixel 04-drag-before 60 120) != "$(pixel 05-drag-preview 60 120)" ]]; echo $?) \
    "$(pixel 04-drag-before 60 120) -> $(pixel 05-drag-preview 60 120)"
check "releasing at the edge snaps to the left half" $([[ $(near "$(geometry Notes)" "$(expect "$wa" 0 0 2 1)") == 1 ]]; echo $?) "$(geometry Notes)"

# 6. Reduce motion: the preview no longer grows out of the window. With animations slowed it is
# still small a second after reaching the edge; with the shell's Reduce motion (which sets
# KDE's animation speed to instant) it is at the target right away.
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
speed() { XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --default 1; }
drag_preview() { # screenshot name
    reset Notes
    inj move 980 740 sleep 300
    inj move 520 214 sleep 200 press sleep 200 move 400 300 sleep 150 move 150 380 sleep 150 move 0 380 sleep 1800 release sleep 600 &
    dragger=$!
    sleep 1.7
    shot "$1"
    wait "$dragger"
}
DBUS_SESSION_BUS_ADDRESS=$bus XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify 20
DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null
sleep 1
drag_preview 06-drag-slow
check "slowed down, the preview grows out of the window" $([[ $(pixel 04-drag-before 20 60) == "$(pixel 06-drag-slow 20 60)" ]]; echo $?) \
    "$(pixel 04-drag-before 20 60) -> $(pixel 06-drag-slow 20 60)"
ipc appearance reduceMotion true >/dev/null
for ((i = 0; i < 25; i++)); do [[ $(speed) == 0 ]] && break; sleep 0.2; done
sleep 1
drag_preview 07-drag-reduce-motion
check "with Reduce motion, the preview is at the target at once" $([[ $(speed) == 0 && $(pixel 04-drag-before 20 60) != "$(pixel 07-drag-reduce-motion 20 60)" ]]; echo $?) \
    "speed $(speed), $(pixel 04-drag-before 20 60) -> $(pixel 07-drag-reduce-motion 20 60)"
ipc appearance reduceMotion false >/dev/null
for ((i = 0; i < 25; i++)); do [[ $(speed) == 20 ]] && break; sleep 0.2; done
check "turning Reduce motion off puts the speed back" $([[ $(speed) == 20 ]]; echo $?) "speed $(speed)"

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
