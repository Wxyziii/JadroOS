#!/usr/bin/env bash
# Automated interaction test for the window decoration in the nested KWin session.
# Drives the pointer with jadro-fake-input (KWin fake input), sets up and reads window
# state with KWin scripts on the session's private D-Bus, and checks screenshot pixels.
#
#   cmake --build build/decoration     # builds the plugin and jadro-fake-input
#   desktop/compositor/decoration/dev/interaction-test.sh [--dark] [output-dir]
#
# Covers: hover glyphs (active and inactive window), zoom (maximize and restore), minimize,
# resize from the edge, disabled zoom on a fixed-size window, close. Prints PASS/FAIL per
# check, saves screenshots to output-dir, exits 1 on any failure.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
if [[ ${1:-} == --dark ]]; then
    flag=(--dark)
    shift
fi
out=${1:-$repo/out/decoration-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "interaction-test: build jadro-fake-input first (cmake --build build/decoration)" >&2; exit 2; }
for dep in qdbus6 ffmpeg; do
    command -v "$dep" >/dev/null || { echo "interaction-test: missing $dep" >&2; exit 2; }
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
check() { # name, condition result (0 = pass)
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
open_window() { # title size [fixed]
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml "$here/TestWindow.qml" -- "$@" >/dev/null 2>&1 &
    clients+=($!)
    sleep 2
}
script_n=0
kwin_js() { # javascript; prints the lines it logged with "JADRO "
    script_n=$((script_n + 1))
    local file=$work/s$script_n.js name=jadro$script_n before
    printf '%s\n' "$1" > "$file"
    before=$(grep -ac "JADRO " "$log" || true)
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    sleep 0.4
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null || true
    grep -a "JADRO " "$log" | tail -n +"$((before + 1))" | sed 's/.*JADRO //'
}
find_js='function find(t) { return workspace.windowList().find(w => w.caption === t); }'
state() { # caption -> "x y w h minimized active maximized" or "gone"
    kwin_js "$find_js
const w = find('$1');
if (!w) { print('JADRO gone'); } else {
  const a = workspace.clientArea(KWin.MaximizeArea, w);
  const g = w.frameGeometry;
  const max = Math.round(g.x) === Math.round(a.x) && Math.round(g.y) === Math.round(a.y)
           && Math.round(g.width) === Math.round(a.width) && Math.round(g.height) === Math.round(a.height);
  print('JADRO ' + [Math.round(g.x), Math.round(g.y), Math.round(g.width), Math.round(g.height), w.minimized, w.active, max].join(' '));
}"
}
place() { # caption x y w h
    kwin_js "$find_js const w = find('$1'); w.frameGeometry = {x: $2, y: $3, width: $4, height: $5}; print('JADRO ok');" >/dev/null
}
activate() {
    kwin_js "$find_js const w = find('$1'); w.minimized = false; workspace.activeWindow = w; print('JADRO ok');" >/dev/null
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
pixel() { ffmpeg -loglevel error -i "$out/$1.png" -vf "crop=1:1:$2:$3" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs; }
lum() { set -- $1; echo $(((2126 * $1 + 7152 * $2 + 722 * $3) / 10000)); }
spread() { set -- $1; local mx=$1 mn=$1; for v in "$2" "$3"; do ((v > mx)) && mx=$v; ((v < mn)) && mn=$v; done; echo $((mx - mn)); }
move() { WAYLAND_DISPLAY="$session/wayland" "$inject" move "$1" "$2" sleep 250; }
click() { WAYLAND_DISPLAY="$session/wayland" "$inject" move "$1" "$2" sleep 200 click sleep 500; }

# Light centers relative to a window's top-left: inset 12 + 6, pitch 12 + 8, title bar 28 / 2.
light_x() { echo $(($1 + 18 + 20 * $2)); } # x, index 0 close 1 minimize 2 zoom
light_y() { echo $(($1 + 14)); }

open_window "Back" 380x240
open_window "Front" 380x240
place Back 60 80 380 240
place Front 520 360 380 240
activate Front
move 980 740 # park the pointer away from everything
sleep 0.5

# 1. Inactive window: gray lights; hovering shows colors and glyphs.
shot 01-idle
bx=$(light_x 60 0); by=$(light_y 80)
idle=$(pixel 01-idle "$bx" "$by")
check "inactive close light is gray (no hue)" $(( $(spread "$idle") < 30 ? 0 : 1 )) "rgb=$idle"
move "$(light_x 60 1)" "$by"
shot 02-hover-inactive
ring=$(pixel 02-hover-inactive "$bx" $((by - 4)))
check "hover on inactive window shows close color" $(( $(spread "$ring") > 80 ? 0 : 1 )) "rgb=$ring"
glyph=$(pixel 02-hover-inactive "$bx" "$by")
check "hover shows glyph in close light" $(( $(lum "$glyph") + 40 < $(lum "$ring") ? 0 : 1 )) "center=$glyph ring=$ring"
s=$(state Back)
check "hover doesn't activate the window" $([[ $(cut -d' ' -f6 <<<"$s") == false ]]; echo $?) "$s"

# 2. Active window: colored without hover, no glyph.
fx=$(light_x 520 0); fy=$(light_y 360)
move 980 740
shot 03-active
c=$(pixel 03-active "$fx" "$fy")
check "active close light is colored, no glyph" $(( $(spread "$c") > 80 ? 0 : 1 )) "rgb=$c"

# 3. Zoom maximizes, zoom again restores.
click "$(light_x 520 2)" "$fy"
s=$(state Front)
check "zoom maximizes" $([[ $(cut -d' ' -f7 <<<"$s") == true ]]; echo $?) "$s"
shot 04-maximized
read -r mx my _ <<<"$s"
click "$(light_x "$mx" 2)" "$(light_y "$my")"
s=$(state Front)
check "zoom again restores" $([[ $(cut -d' ' -f7 <<<"$s") == false && $(cut -d' ' -f3 <<<"$s") == 380 ]]; echo $?) "$s"

# 4. Minimize.
place Front 520 360 380 240
click "$(light_x 520 1)" "$fy"
s=$(state Front)
check "minimize minimizes" $([[ $(cut -d' ' -f5 <<<"$s") == true ]]; echo $?) "$s"
activate Front
place Front 520 360 380 240

# 5. Resize by dragging just outside the right edge (resize-only border).
WAYLAND_DISPLAY="$session/wayland" "$inject" move $((520 + 380 + 3)) 480 sleep 200 press sleep 150 \
    move $((520 + 380 + 40)) 480 sleep 150 move $((520 + 380 + 63)) 480 sleep 200 release sleep 400
s=$(state Front)
w=$(cut -d' ' -f3 <<<"$s")
check "drag right edge resizes (+60 px)" $(( w >= 430 && w <= 450 ? 0 : 1 )) "$s"
place Front 520 360 380 240

# 6. Fixed-size window: zoom is disabled (gray), clicking it does nothing.
open_window "Fixed" 300x180 fixed
place Fixed 560 120 300 180
activate Fixed
move 980 740
shot 05-fixed
zx=$(light_x 560 2); zy=$(light_y 120)
z=$(pixel 05-fixed "$zx" "$zy")
check "disabled zoom light is gray" $(( $(spread "$z") < 30 ? 0 : 1 )) "rgb=$z"
click "$zx" "$zy"
s=$(state Fixed)
check "clicking disabled zoom does nothing" $([[ $(cut -d' ' -f3-4 <<<"$s") == "300 180" && $(cut -d' ' -f7 <<<"$s") == false ]]; echo $?) "$s"

# 7. Close.
activate Front
click "$(light_x 520 0)" "$fy"
sleep 0.5
s=$(state Front)
check "close closes the window" $([[ $s == gone ]]; echo $?) "$s"

shot 06-end
printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
