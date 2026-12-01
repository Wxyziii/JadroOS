#!/usr/bin/env bash
# Mission Control test in the nested KWin session (T2.5).
# Opens Mission Control with the real Ctrl+Up shortcut (KWin fake input), finds three test
# windows filled with magenta, yellow and red in screenshots, clicks and drags with the fake
# pointer, and reads windows and spaces with KWin scripts.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/compositor/effects/tests/nested/missioncontrol-test.sh [--dark] [output-dir]
#
# Covers: opening (windows move from where they are) and the layout (no overlap, below the
# spaces bar, above the Dock), keyboard (arrows, Enter, Escape, Ctrl+Up again), clicking a
# window, adding a space, dragging a window onto a space, Ctrl+Right, clicking a space,
# removing a space, and reduce motion (a cross-fade: windows never seen mid-way).
# The three-finger swipe can't be tested here: KWin's fake input has no touchpad gestures.
#
# Opt in to global shortcuts in the private nested session.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
if [[ ${1:-} == --dark ]]; then
    flag=(--dark)
    shift
fi
out=${1:-$repo/out/missioncontrol-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "missioncontrol-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 ffmpeg ffprobe python3 kwriteconfig6 kreadconfig6; do
    command -v "$dep" >/dev/null || { echo "missioncontrol-test: missing $dep" >&2; exit 2; }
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
# KDE's animation speed 4x slower from the start, so screenshots catch Mission Control on its way.
JADRO_ANIMATION_FACTOR=4 JADRO_NESTED_GLOBAL_SHORTCUTS=1 QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" \
    timeout --kill-after=5s 400s "$repo/desktop/compositor/decoration/dev/run-nested.sh" "${flag[@]}" > "$log" 2>&1 &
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
sleep 1.5

failures=0
check() {
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
open_window() { # title color x y
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$1" 360x240 "$2" >/dev/null 2>&1 &
    clients+=($!)
    sleep 2
    kwin_js "$find_js const w = find('$1'); w.frameGeometry = {x: $3, y: $4, width: 360, height: 268}; print('JADRO ok');" >/dev/null
}
script_n=0
kwin_js() {
    script_n=$((script_n + 1))
    local file=$work/s$script_n.js name=jadro$script_n before
    printf '%s\n' "$1" > "$file"
    before=$(grep -ac "JADRO " "$log" || true)
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$file" "$name" >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    sleep 0.3
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null || true
    grep -a "JADRO " "$log" | tail -n +"$((before + 1))" | sed 's/.*JADRO //' || true
}
find_js='function find(t) { return workspace.windowList().find(w => w.caption === t); }'
active() { kwin_js "print('JADRO ' + (workspace.activeWindow ? workspace.activeWindow.caption : 'none'));"; }
activate() { kwin_js "$find_js workspace.activeWindow = find('$1'); print('JADRO ok');" >/dev/null; }
desktop_count() { kwin_js "print('JADRO ' + workspace.desktops.length);"; }
current_desktop() { kwin_js "print('JADRO ' + workspace.desktops.indexOf(workspace.currentDesktop));"; }
# Index of the (single) desktop a window is on, -1 when on several or all.
desktop_of() { kwin_js "$find_js const w = find('$1'); print('JADRO ' + (w.desktops.length === 1 ? workspace.desktops.indexOf(w.desktops[0]) : -1));"; }
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
DOCK_TOP=684
# Windows on the desktop: anywhere above the Dock. In Mission Control (blob_mc): below the spaces
# bar too, whose previews show the windows in miniature.
TOP=0
# Small specks of a color (traffic lights) don't stretch a window's box.
export FIND_COLOR_MIN_RUN=12
blob() { python3 "$here/find-color.py" "$out/$1.png" "$2" "$TOP" "$DOCK_TOP" "${3:-}"; } # "count x y w h"
py() { python3 -c "$1"; }
holds() { py "c, x, y, w, h = map(int, '$1'.split()); print(0 if ($2) else 1)"; }
wait_frame() { # name color condition [tries] -> "count x y w h", or "none"
    local k v
    for ((k = 0; k < ${4:-30}; k++)); do
        shot "$1"
        v=$(blob "$1" "$2")
        if [[ $(holds "$v" "$3") == 0 ]]; then echo "$v"; return; fi
    done
    echo "none"
}
same_frame() {
    python3 - "$1" "$2" <<'PY'
import subprocess, sys
def small(path):
    return subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-vf", "scale=128:96",
                           "-f", "rawvideo", "-pix_fmt", "gray", "-"], check=True, capture_output=True).stdout
a, b = small(sys.argv[1]), small(sys.argv[2])
sys.exit(0 if max(abs(x - y) for x, y in zip(a, b)) <= 1 else 1)
PY
}
record() { # name -> index of the last frame (screenshots until the screen changed and settled)
    local k changed=0 still=0
    shot "$1-0"
    for ((k = 1; k < 40; k++)); do
        shot "$1-$k"
        if same_frame "$out/$1-$((k - 1)).png" "$out/$1-$k.png"; then
            still=$((still + 1))
            ((still >= 2 && (changed || k >= 6))) && break
        else
            changed=1
            still=0
        fi
    done
    echo "$((k < 40 ? k : 39))"
}
ctrl_up() { inj keydown ctrl sleep 80 key up sleep 80 keyup ctrl sleep 100; }
# Whether Mission Control is up, as KWin reports it (a screenshot is kept as evidence).
is_open() { # [name]
    [[ -z ${1:-} ]] || shot "$1"
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.activeEffects | grep -qx org.jadroos.missioncontrol
}
wait_open() { # name
    local k
    for ((k = 0; k < 20; k++)); do is_open && { shot "$1"; return 0; }; sleep 0.2; done
    return 1
}
wait_closed() { # name
    local k
    for ((k = 0; k < 20; k++)); do is_open || { shot "$1"; return 0; }; sleep 0.2; done
    return 1
}

# Geometry from the tokens: the spaces bar previews and the add button (see MissionControlView).
read -r XL L S TARGET_LARGE TARGET_MIN < <(python3 -c "
import json; t = json.load(open('$repo/desktop/design-system/tokens.json'))
print(t['spacing']['xl'], t['spacing']['l'], t['spacing']['s'], t['size']['targetLarge'], t['size']['targetMinimum'])")
SCREEN_W=1024
SCREEN_H=768
PREVIEW_H=$(( SCREEN_H / 8 ))
PREVIEW_W=$(( PREVIEW_H * SCREEN_W / SCREEN_H ))
preview_center() { # index count -> "x y"
    local row=$(( $2 * PREVIEW_W + ($2 - 1) * L ))
    echo "$(( (SCREEN_W - row) / 2 + $1 * (PREVIEW_W + L) + PREVIEW_W / 2 )) $(( S + PREVIEW_H / 2 ))"
}
BAR_BOTTOM=$(( S + PREVIEW_H + 30 ))
blob_mc() { TOP=$BAR_BOTTOM blob "$@"; }
ADD_X=$(( SCREEN_W - XL - TARGET_LARGE / 2 ))
ADD_Y=$(( S + PREVIEW_H / 2 ))


loaded=$(DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects | tr '\n' ' ')
check "Mission Control is loaded instead of KDE's Overview" \
    $([[ " $loaded " == *" org.jadroos.missioncontrol "* && " $loaded " != *" overview "* ]]; echo $?) "$loaded"

open_window Notes "#ff00ff" 60 80
open_window Mail "#ffff00" 560 80
open_window Terminal "#ff0000" 300 380
activate Terminal
inj move 1000 300 sleep 300
shot 00-desktop
natural_m=$(blob 00-desktop magenta)
natural_y=$(blob 00-desktop yellow)
natural_r=$(blob 00-desktop red)

# 1. Ctrl+Up opens it: windows move from where they are to their places.
ctrl_up
n=$(record 01-opening)
open_m=$(blob_mc "01-opening-$n" magenta)
open_y=$(blob_mc "01-opening-$n" yellow)
open_r=$(blob_mc "01-opening-$n" red)
check "Ctrl+Up opens Mission Control" $(is_open; echo $?)
check "the three windows are laid out: apart, below the spaces bar, above the Dock" \
    $(py "
rs = [list(map(int, v.split()))[1:] for v in ['$open_m', '$open_y', '$open_r']]
ok = all(r[2] > 0 for r in rs)
for i, a in enumerate(rs):
    ok = ok and a[1] >= $S + $PREVIEW_H and a[1] + a[3] <= $DOCK_TOP
    for b in rs[i + 1:]:
        ok = ok and not (a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3])
print(0 if ok else 1)") "magenta $open_m, yellow $open_y, red $open_r"
# Mid-way, magenta shows somewhere that's neither where it was nor where it ends: it moved.
read -r _ ax ay aw ah <<<"$natural_m"
read -r _ bx by bw bh <<<"$open_m"
except="except=$((ax - 4)),$((ay - 4)),$((aw + 8)),$((ah + 8));$((bx - 4)),$((by - 4)),$((bw + 8)),$((bh + 8))"
moving=0
for ((k = 0; k < n; k++)); do
    c=$(blob_mc "01-opening-$k" magenta "$except" | awk '{print $1}')
    (( c > moving )) && moving=$c
done
check "windows travel from where they are to their places" $(( moving > 200 ? 0 : 1 )) "pixels seen mid-way: $moving"

# 2. Keyboard: Right selects the first window (Notes, bottom of the stack), Enter opens it.
inj key right sleep 300
shot 02-selected
inj key enter sleep 200
check "arrow keys and Enter open the selected window" $([[ $(active) == Notes ]] && wait_closed 03-closed; echo $?) "active $(active)"

# 3. Escape and Ctrl+Up close it, focus unchanged.
ctrl_up
wait_open 04-open >/dev/null || true
inj key escape sleep 200
check "Escape closes it, focus unchanged" $(wait_closed 05-closed && [[ $(active) == Notes ]]; echo $?)
ctrl_up
wait_open 06-open >/dev/null || true
ctrl_up
check "Ctrl+Up again closes it" $(wait_closed 07-closed; echo $?)

# 4. Clicking a window opens it.
ctrl_up
wait_open 08-open >/dev/null || true
read -r _ yx yy yw yh < <(blob_mc 08-open yellow)
inj move $((yx + yw / 2)) $((yy + yh / 2)) sleep 200 click sleep 200 move 1000 300
check "clicking a window opens it" $([[ $(active) == Mail ]] && wait_closed 09-closed; echo $?) "active $(active)"

# 5. The + button adds a space.
ctrl_up
wait_open 10-open >/dev/null || true
inj move "$ADD_X" "$ADD_Y" sleep 300 click sleep 600
check "the + button adds a space" $([[ $(desktop_count) == 2 ]]; echo $?) "spaces: $(desktop_count)"
shot 11-two-spaces

# 6. Dragging a window onto the new space's preview moves it there.
read -r _ mx my mw mh < <(blob_mc 11-two-spaces magenta)
read -r px pyy < <(preview_center 1 2)
fx=$((mx + mw / 2)); fy=$((my + mh / 2))
moves=()
for ((k = 1; k <= 12; k++)); do moves+=(move $((fx + (px - fx) * k / 12)) $((fy + (pyy - fy) * k / 12)) sleep 40); done
# One injector run holds the button (it's let go when a run ends); the screenshot is taken
# while the window is over the preview.
inj move "$fx" "$fy" sleep 150 press sleep 150 "${moves[@]}" sleep 1500 release sleep 600 move 1000 300 &
dragger=$!
sleep 1.4
shot 12-dragging
wait "$dragger"
gone=$(TOP=$BAR_BOTTOM wait_frame 13-after-drag magenta "c < 300" 10)
check "dragging a window onto a space moves it there" \
    $([[ $(desktop_of Notes) == 1 && $gone != none ]]; echo $?) "Notes on space $(desktop_of Notes), shown here: $gone"
check "Mission Control stays open after the drag" $(is_open; echo $?)

# 7. Ctrl+Right shows the next space and stays open.
inj keydown ctrl sleep 80 key right sleep 80 keyup ctrl sleep 600
there=$(TOP=$BAR_BOTTOM wait_frame 14-space-2 magenta "c > 1000" 10)
check "Ctrl+Right shows the next space, still open" \
    $([[ $(current_desktop) == 1 && $there != none ]] && is_open; echo $?) "current $(current_desktop)"

# 8. Clicking a space's preview switches to it and closes.
read -r qx qy < <(preview_center 0 2)
inj move "$qx" "$qy" sleep 200 click sleep 200 move 1000 300
check "clicking a space switches to it and closes" $([[ $(current_desktop) == 0 ]] && wait_closed 15-closed; echo $?) "current $(current_desktop)"

# 9. The × on a hovered preview removes the space; its windows move to the remaining one.
ctrl_up
wait_open 16-open >/dev/null || true
read -r px pyy < <(preview_center 1 2)
x0=$((px - PREVIEW_W / 2)); y0=$S
inj move "$px" "$pyy" sleep 400 move $((x0 + TARGET_MIN / 6)) $((y0 + TARGET_MIN / 6)) sleep 300
shot 17-remove-hover
inj click sleep 600 move 1000 300
check "the × removes a space" $([[ $(desktop_count) == 1 ]]; echo $?) "spaces: $(desktop_count)"
check "its windows move to a remaining space" $([[ $(desktop_of Notes) == 0 ]]; echo $?) "Notes on space $(desktop_of Notes)"
inj key escape sleep 200
wait_closed 18-closed >/dev/null || true

# 9b. The Dock in Mission Control: clicking a running app's icon opens its top window, here a
# minimized one (a plain dismiss would leave it minimized).
activate Notes
sleep 0.3
kwin_js "$find_js find('Notes').minimized = true; print('JADRO ok');" >/dev/null
sleep 1.5
read -r ix iy < <(kwin_js "$find_js const g = find('Notes').iconGeometry; print('JADRO ' + Math.round(g.x + g.width / 2) + ' ' + Math.round(g.y + g.height / 2));")
ctrl_up
wait_open 18b-open >/dev/null || true
inj move "$ix" "$iy" sleep 300 click sleep 200 move 1000 300
notes_min=$(kwin_js "$find_js print('JADRO ' + find('Notes').minimized);")
check "clicking an app's Dock icon opens its window" \
    $([[ $(active) == Notes && $notes_min == false ]] && wait_closed 18c-closed; echo $?) "icon at $ix $iy, active $(active), minimized $notes_min"

# 10. Reduce motion: the shell passes it on; opening cross-fades (nothing seen mid-way).
ipc appearance reduceMotion true >/dev/null
for ((i = 0; i < 20; i++)); do [[ $(ipc appearance compositorReduceMotion) == true ]] && break; sleep 0.2; done
setting=$(XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kwinrc --group Effect-org.jadroos.missioncontrol --key ReduceMotion)
check "reduce motion reaches Mission Control's config" $([[ $setting == true ]]; echo $?) "kwinrc $setting"
activate Terminal
inj move 1000 300 sleep 300
shot 19-desktop
ctrl_up
n=$(record 20-fading)
read -r _ ax ay aw ah < <(blob 19-desktop magenta)
read -r _ bx by bw bh < <(blob_mc "20-fading-$n" magenta)
except="except=$((ax - 4)),$((ay - 4)),$((aw + 8)),$((ah + 8));$((bx - 4)),$((by - 4)),$((bw + 8)),$((bh + 8))"
moving=0
for ((k = 0; k <= n; k++)); do
    c=$(blob_mc "20-fading-$k" magenta "$except" | awk '{print $1}')
    (( c > moving )) && moving=$c
done
check "with reduce motion, windows cross-fade (never seen mid-way)" \
    $([[ $moving -lt 50 ]] && is_open; echo $?) "pixels seen mid-way: $moving"
inj key escape sleep 200
wait_closed 21-closed >/dev/null || true
ipc appearance reduceMotion false >/dev/null

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
