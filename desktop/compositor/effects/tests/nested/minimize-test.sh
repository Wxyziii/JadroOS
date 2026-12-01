#!/usr/bin/env bash
# Minimize-to-Dock effect test in the nested KWin session (T2.4).
# Minimizes and restores test windows filled with a vivid color, with KWin's animation speed
# slowed down, and finds the window in screenshots taken mid-animation (find-color.py).
# Reads window state and the icon rectangles the Dock publishes with KWin scripts, and the
# Dock's own icon positions over the shell's IPC.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/compositor/effects/tests/nested/minimize-test.sh [--dark] [output-dir]
#
# Minimizing uses KWin's Magic Lamp (Genie style); with Reduce motion the shell swaps in
# org.jadroos.minimize, which cross-fades. Both are checked.
# Covers: unpinned and pinned apps (System Settings, pinned by default), two windows of one
# app, no Dock target (the shell's About window), a restore that interrupts a minimize, reduce motion.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
if [[ ${1:-} == --dark ]]; then
    flag=(--dark)
    shift
fi
out=${1:-$repo/out/minimize-test}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "minimize-test: build jadro-fake-input first (see the header)" >&2; exit 2; }
for dep in qdbus6 ffmpeg ffprobe python3 kwriteconfig6 kreadconfig6 systemsettings; do
    command -v "$dep" >/dev/null || { echo "minimize-test: missing $dep" >&2; exit 2; }
done

work=$(mktemp -d)
export XDG_STATE_HOME="$work/state"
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
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" timeout --kill-after=5s 400s \
    "$repo/desktop/compositor/decoration/dev/run-nested.sh" "${flag[@]}" > "$log" 2>&1 &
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
sleep 1.5 # the shell's desktop entries load asynchronously

failures=0
check() {
    if [[ $2 == 0 ]]; then printf 'PASS %s\n' "$1"; else printf 'FAIL %s %s\n' "$1" "${3:-}"; failures=$((failures + 1)); fi
}
inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
appearance=light
[[ ${#flag[@]} == 0 ]] || appearance=dark
ipc appearance set "$appearance" >/dev/null
client_env=(env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config"
    QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" DBUS_SESSION_BUS_ADDRESS="$bus")
open_window() { # title color
    "${client_env[@]}" /usr/lib/qt6/bin/qml "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$1" 440x300 "$2" >/dev/null 2>&1 &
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
    sleep 0.3
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$name" >/dev/null || true
    grep -a "JADRO " "$log" | tail -n +"$((before + 1))" | sed 's/.*JADRO //' || true
}
find_js='function find(t) { return workspace.windowList().find(w => w.caption === t); }'
# No waiting for output, so screenshots can follow right away. The script runs during
# start; it's unloaded at once (KWin's start runs every loaded script again).
set_minimized() { # caption true|false
    script_n=$((script_n + 1))
    printf '%s\n' "$find_js const w = find('$1'); w.minimized = $2; if (!$2) workspace.activeWindow = w;" > "$work/m$script_n.js"
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$work/m$script_n.js" "jadrom$script_n" >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null
    DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "jadrom$script_n" >/dev/null || true
}
minimized() { kwin_js "$find_js print('JADRO ' + find('$1').minimized);"; }
# Icon rectangle KWin has for a window (from the Dock), "x y w h".
icon_rect() {
    kwin_js "$find_js const g = find('$1').iconGeometry; print('JADRO ' + [g.x, g.y, g.width, g.height].map(Math.round).join(' '));"
}
place() { # caption x y
    kwin_js "$find_js const w = find('$1'); w.frameGeometry = {x: $2, y: $3, width: 440, height: 328}; print('JADRO ok');" >/dev/null
}
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; }
# Where windows are looked for: below the menu bar, above the Dock.
TOP=24
DOCK_TOP=684
blob() { python3 "$here/find-color.py" "$out/$1.png" "$2" "$TOP" "$DOCK_TOP"; } # "count x y w h"
py() { python3 -c "$1"; }
holds() { py "c, x, y, w, h = map(int, '$1'.split()); print(0 if ($2) else 1)"; }
# In the nested session KWin paints (and advances animations) only when a frame is asked
# for, by the host compositor or a screenshot; a hidden nested window gets few. So the test
# never waits on the clock: it screenshots until it sees the state it's looking for.
wait_frame() { # name color condition [tries] -> "count x y w h" of the first match, or "none"
    local k v
    for ((k = 0; k < ${4:-30}; k++)); do
        shot "$1"
        v=$(blob "$1" "$2")
        if [[ $(holds "$v" "$3") == 0 ]]; then
            echo "$v"
            return
        fi
    done
    echo "none"
}
# Two screenshots look the same (small and gray, within rendering noise; the PNG bytes can
# differ when nothing visible changed).
same_frame() { # a.png b.png
    python3 - "$1" "$2" <<'PY'
import subprocess, sys
def small(path):
    return subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-vf", "scale=128:96",
                           "-f", "rawvideo", "-pix_fmt", "gray", "-"], check=True, capture_output=True).stdout
a, b = small(sys.argv[1]), small(sys.argv[2])
sys.exit(0 if max(abs(x - y) for x, y in zip(a, b)) <= 1 else 1)
PY
}
# Screenshots name-0, name-1... until the screen has changed and then stayed the same for
# three frames (the animation is over; a slow fade changes little from frame to frame).
record() { # name -> index of the last frame
    local k changed=0 still=0
    shot "$1-0"
    for ((k = 1; k < 49; k++)); do
        shot "$1-$k"
        if same_frame "$out/$1-$((k - 1)).png" "$out/$1-$k.png"; then
            still=$((still + 1))
            ((still >= 2 && (changed || k >= 8))) && break # over, or nothing happening
        else
            changed=1
            still=0
        fi
    done
    echo "$((k < 49 ? k : 48))"
}
# Recorded frames name-0..name-n, each "count x y w h" for a color.
frames() { # name color n
    local k
    for ((k = 0; k <= $3; k++)); do blob "$1-$k" "$2"; done
}
# The first of the frames (one per line) that meets a condition, or "none".
first_frame() { # frames condition
    local v
    while read -r v; do
        if [[ $(holds "$v" "$2") == 0 ]]; then echo "$v"; return; fi
    done <<<"$1"
    echo "none"
}
# Dock item for an app key: "centerX fromBottom".
dock_item() {
    ipc dock state | python3 -c "import json,sys; d=json.load(sys.stdin); i=[i for i in d['items'] if i['key']=='$1'][0]; print(i['x'], i['fromBottom'])"
}
center_pixel() { # name x y
    ffmpeg -loglevel error -i "$out/$1.png" -vf "crop=1:1:$2:$3" -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs
}
# Minimizes a window that has no test color and finds it in each frame by its difference
# from the last one (minimized). Prints the window's extent before, then one line per frame
# that still shows it: "count x y w h".
minimize_extents() { # caption name
    local n k
    shot "$2-before"
    set_minimized "$1" true
    n=$(record "$2")
    python3 "$here/find-color.py" "$out/$2-before.png" "diff:$out/$2-$n.png" "$TOP" "$DOCK_TOP"
    for ((k = 0; k < n; k++)); do
        python3 "$here/find-color.py" "$out/$2-$k.png" "diff:$out/$2-$n.png" "$TOP" "$DOCK_TOP"
    done | grep -v '^0 ' || true
}
# Some frame shows the window smaller and moved toward (tx, ty) from where it was.
# First line: the window before; the rest: frames. Each "count x y w h".
shrank_toward() { # extents tx ty
    printf '%s\n' "$1" | python3 -c "
import sys
rows = [list(map(int, l.split())) for l in sys.stdin if l.strip()]
c0, x0, y0, w0, h0 = rows[0]
ox, oy = x0 + w0 / 2, y0 + h0 / 2
def ok(c, x, y, w, h):
    cx, cy = x + w / 2, y + h / 2
    return 0 < c < 0.9 * c0 and ((cx - $2) ** 2 + (cy - $3) ** 2) ** 0.5 < ((ox - $2) ** 2 + (oy - $3) ** 2) ** 0.5 - 10
print(0 if c0 > 0 and any(ok(*r) for r in rows[1:]) else 1)"
}
screen_w=1024
screen_h=768

# Slow animations so screenshots catch mid-flight frames. The short run
# still uses multi-second transitions, and keeps the nested test within a
# remote runner's wall-clock limit.
factor=${JADRO_TEST_ANIMATION_FACTOR:-20}
[[ $factor =~ ^[1-9][0-9]?$ ]] || { echo 'Expected a positive animation factor below 100.' >&2; exit 2; }
DBUS_SESSION_BUS_ADDRESS=$bus XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify "$factor"
DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null
effects() { DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects | tr '\n' ' '; }
# The shell applies its setting at startup: Magic Lamp (Genie style) minimizes into the Dock.
for ((i = 0; i < 20; i++)); do [[ $(ipc appearance minimizeEffect) == magiclamp ]] && break; sleep 0.2; done
loaded=$(effects)
check "Magic Lamp is the minimize effect (not Squash, not the cross-fade one)" \
    $([[ $(ipc appearance minimizeEffect) == magiclamp && " $loaded " == *" magiclamp "* && " $loaded " != *" org.jadroos.minimize "* && " $loaded " != *" squash "* ]]; echo $?) "$loaded"
window_ms=$(python3 -c "import json; print(json.load(open('$repo/desktop/design-system/tokens.json'))['motion']['duration']['window'])")
# As KWin sees it: the session's own config over the dev defaults (XDG_CONFIG_DIRS).
lamp() { XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kwinrc --group Effect-magiclamp --key AnimationDuration; }
# Magic Lamp uses a duration set in its config as is, so the shell writes it scaled by KDE's
# animation speed: slowed down above, it runs for motion.duration.window times the factor.
for ((i = 0; i < 25; i++)); do [[ $(lamp) == $((window_ms * factor)) ]] && break; sleep 0.2; done
check "Magic Lamp runs for motion.duration.window, scaled by KDE's animation speed" $([[ $(lamp) == $((window_ms * factor)) ]]; echo $?) "kwinrc $(lamp), token $window_ms, speed $factor"

open_window Notes "#ff00ff"
place Notes 292 120
inj move 980 300 sleep 200
# The client area (magenta) below the 28 px title bar.
before=$(wait_frame 00-before magenta "c > 0 and x == 292 and y == 148")
read -r _ bx by bw bh <<<"$before"
check "test window in place" $([[ $before != none ]]; echo $?)

# 1. The Dock publishes the window's icon: KWin's icon rectangle is the Dock icon.
read -r ix iy iw ih < <(icon_rect Notes)
read -r dx dfb < <(dock_item org.qt-project.qml)
check "unpinned app: KWin has the Dock icon as the window's icon" \
    $(py "print(0 if $iw > 0 and abs($ix + $iw / 2 - $dx) <= 1 and abs($screen_h - ($iy + $ih / 2) - $dfb) <= 1 else 1)") \
    "icon $ix $iy ${iw}x$ih, Dock item at $dx (from bottom $dfb)"
tx=$((ix + iw / 2))
ty=$((iy + ih / 2))

# 2. Minimize: mid-way the window is smaller and closer to the icon; then it's gone.
# Screenshots are recorded first and looked at afterwards (looking takes longer than a frame).
set_minimized Notes true
n=$(record 01-minimize)
seen=$(frames 01-minimize magenta "$n")
c0=$(awk '{print $1}' <<<"$before")
# Genie keeps the window's top wide until late, so "smaller" means less of it visible.
mid=$(first_frame "$seen" "c > 2000 and c < 0.8 * $c0")
check "minimize: mid-way the window shrinks toward its Dock icon" \
    $([[ $mid != none && $(shrank_toward "$before"$'\n'"$mid" "$tx" "$ty") == 0 ]]; echo $?) "before $before, mid $mid, icon center $tx $ty"
check "minimize: the window ends up hidden" $([[ $(minimized Notes) == true && $(tail -n 1 <<<"$seen") == "0 0 0 0 0" ]]; echo $?) "$(tail -n 1 <<<"$seen")"
# Once the window is gone it stays gone: it never disappears and comes back (it did when a
# separate fade ended before the move). Genie first stretches the window toward the Dock, so
# its visible area may grow on the way; what matters is that it never shows again once gone.
# Counted over the whole screen, Dock included; "gone" is what's left when it's over (Dock
# icons).
whole=$(for ((k = 0; k <= n; k++)); do python3 "$here/find-color.py" "$out/01-minimize-$k.png" magenta 0 "$screen_h"; done | awk '{print $1}' | xargs)
check "minimize: the window never reappears on its way in" \
    $(py "
c = [int(v) for v in '$whole'.split()]
rest = c[-1]  # what's magenta once it's over (Dock icons)
gone = next((i for i, v in enumerate(c) if v <= rest + 20), len(c))
print(0 if gone < len(c) and all(v <= rest + 20 for v in c[gone:]) else 1)") "visible pixels per frame: $whole"

# 3. Restore by clicking the Dock icon: grows back out of the icon to its place.
# Frames are recorded first and looked at afterwards: the restore starts fast.
inj move "$dx" $((screen_h - dfb)) sleep 150 click sleep 50 move 980 300
n=$(record 03-restore)
seen=$(frames 03-restore magenta "$n")
mid=$(first_frame "$seen" "c > 2000 and c < 0.8 * $c0")
# (In case recording stopped before the restore was over.)
full=$(wait_frame 04-restored magenta "c > 0 and w == $bw" 10)
check "restore: mid-way the window grows out of the Dock icon" \
    $([[ $mid != none && $(shrank_toward "$before"$'\n'"$mid" "$tx" "$ty") == 0 ]]; echo $?) "mid $mid"
check "restore: the window is back where it was" $([[ $(minimized Notes) == false && ${full#* } == "${before#* }" ]]; echo $?) "$full vs $before"

# 4. Interrupted: restoring during a minimize turns the window around where it is: it never
#    disappears or jumps back to full size, it grows from its current size.
set_minimized Notes true
mid=$(wait_frame 05-interrupt-mid magenta "c > 2000 and c < 0.85 * $c0")
set_minimized Notes false
n=$(record 06-interrupted)
# Visible area per frame, starting from the frame that caught it shrinking (the turn can be
# over before recording).
areas=$( (echo "$mid"; for ((k = 0; k <= n; k++)); do blob "06-interrupted-$k" magenta; done) | awk '{print $1}' | xargs)
# The window got well into the minimize, then turned back: never hidden, never shrinking
# below where it turned, ending exactly full. (Genie overshoots the window's own area on the way
# back, so growth isn't required to be steady.)
check "interrupted minimize turns around mid-way (no jump, never hidden)" \
    $(py "
a = [int(v) for v in '$areas'.split()]
low = a.index(min(a))
print(0 if 0 not in a and min(a) < 0.9 * $c0 and all(v >= min(a) * 0.97 for v in a[low:]) and abs(a[-1] - $c0) <= 0.01 * $c0 else 1)") \
    "visible area after the restore request: $areas (full $c0)"
last=$(wait_frame 06-interrupted-end magenta "c > 0 and w == $bw and h == $bh" 10)
check "interrupted minimize ends restored in place" $([[ $(minimized Notes) == false && ${last#* } == "${before#* }" ]]; echo $?) "$last"

# 5. Two windows of one app share its Dock icon; the second one shrinks into it too.
open_window Notes2 "#ffff00"
place Notes2 80 60
inj move 980 300 sleep 200
check "two windows of one app: both have the same Dock icon" \
    $([[ $(icon_rect Notes2) == "$(icon_rect Notes)" && $(icon_rect Notes2) != "0 0 0 0" ]]; echo $?) "$(icon_rect Notes) / $(icon_rect Notes2)"
# (The title bar's yellow minimize light can count too, so the top edge isn't checked.)
cbefore=$(wait_frame 07-two-before yellow "c > 0 and x == 80 and w == 440")
read -r cc0 _ _ cw0 _ <<<"$cbefore"
set_minimized Notes2 true
n=$(record 08-second)
cmid=$(first_frame "$(frames 08-second yellow "$n")" "c > 2000 and c < 0.8 * ${cc0:-0}")
check "two windows of one app: the second shrinks toward the same icon" \
    $([[ $cbefore != none && $cmid != none && $(shrank_toward "$cbefore"$'\n'"$cmid" "$tx" "$ty") == 0 ]]; echo $?) "before $cbefore, mid $cmid"
wait_frame 09-second-gone yellow "c < 2000" 10 >/dev/null
set_minimized Notes2 false
wait_frame 09-second-back yellow "c > 0 and w == ${cw0:-0}" >/dev/null

# 6. Pinned app: System Settings (pinned by default) uses its pinned icon.
"${client_env[@]}" systemsettings >/dev/null 2>&1 &
clients+=($!)
settings_js="const s = workspace.windowList().find(w => w.resourceClass === 'systemsettings');"
for ((i = 0; i < 40; i++)); do
    [[ -n $(kwin_js "$settings_js if (s) print('JADRO ' + s.caption);") ]] && break
    sleep 0.3
done
sleep 2
settings=$(kwin_js "$settings_js print('JADRO ' + (s ? s.caption : ''));")
kwin_js "$settings_js s.frameGeometry = {x: 40, y: 60, width: 700, height: 500}; workspace.activeWindow = s; print('JADRO ok');" >/dev/null
inj move 980 300 sleep 1000
read -r sx sy sw sh < <(icon_rect "$settings")
read -r pdx pdfb < <(dock_item systemsettings)
pinned=$(ipc dock state | python3 -c "import json,sys; print([i['pinned'] for i in json.load(sys.stdin)['items'] if i['key']=='systemsettings'][0])")
check "pinned app: KWin has its pinned Dock icon" \
    $(py "print(0 if '$pinned' == 'True' and $sw > 0 and abs($sx + $sw / 2 - $pdx) <= 1 and abs($screen_h - ($sy + $sh / 2) - $pdfb) <= 1 and abs($pdx - $dx) > 20 else 1)") \
    "'$settings' icon $sx $sy ${sw}x$sh, Dock item at $pdx (pinned: $pinned)"
extents=$(minimize_extents "$settings" 10-settings)
check "pinned app: the window shrinks toward its pinned icon" \
    $([[ $(minimized "$settings") == true && $(shrank_toward "$extents" $((sx + sw / 2)) $((sy + sh / 2))) == 0 ]]; echo $?) "$(xargs <<<"$extents")"
kwin_js "$settings_js s.closeWindow(); print('JADRO ok');" >/dev/null
sleep 1

# 7. No Dock target: the shell's own About window has no Dock icon. Magic Lamp then warps the
#    window toward the mouse pointer (resting at 980,300 here).
kwin_js "$find_js workspace.activeWindow = find('Notes'); print('JADRO ok');" >/dev/null
sleep 0.3
shot 11-no-dock-pre
ipc menubar open >/dev/null
sleep 0.4
inj key enter sleep 1500 move 980 300 sleep 300
about=$(kwin_js "const a = workspace.windowList().find(w => w.caption.startsWith('About')); print('JADRO ' + (a ? a.caption : ''));")
# Wait until it's drawn (it can take a moment after the window exists).
for ((k = 0; k < 15; k++)); do
    shot 11-no-dock-shown
    (( $(python3 "$here/find-color.py" "$out/11-no-dock-shown.png" "diff:$out/11-no-dock-pre.png" "$TOP" "$DOCK_TOP" | awk '{print $1}') > 2000 )) && break
done
check "no Dock target: the shell's About window has no icon" \
    $([[ -n $about && $(icon_rect "$about") == "0 0 0 0" ]]; echo $?) "'$about' $(icon_rect "$about")"
extents=$(minimize_extents "$about" 11-no-dock)
check "no Dock target: warps toward the pointer and hides" \
    $([[ $(minimized "$about") == true && $(shrank_toward "$extents" 980 300) == 0 ]]; echo $?) "$(xargs <<<"$extents")"
kwin_js "const a = workspace.windowList().find(w => w.caption.startsWith('About')); a.closeWindow(); print('JADRO ok');" >/dev/null

# 8. Reduce motion: the shell passes it to KWin; minimizing cross-fades in place.
# KDE's animation speed (KWin's own animations follow it), as KWin sees it.
speed() { XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --default 1; }
speed_before=$(speed)
ipc appearance reduceMotion true >/dev/null
for ((i = 0; i < 20; i++)); do [[ $(ipc appearance compositorReduceMotion) == true ]] && break; sleep 0.2; done
check "reduce motion sets KDE's animation speed to instant (Alt+Tab, edge-drag preview)" $([[ $(speed) == 0 ]]; echo $?) "speed $(speed)"
effect_setting() { XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kwinrc --group Effect-org.jadroos.minimize --key ReduceMotion; }
check "reduce motion reaches the effect's config" $([[ $(ipc appearance compositorReduceMotion) == true && $(effect_setting) == true ]]; echo $?) "ipc $(ipc appearance compositorReduceMotion), kwinrc $(effect_setting)"
loaded=$(effects)
check "reduce motion swaps Magic Lamp for the cross-fade effect" \
    $([[ $(ipc appearance minimizeEffect) == org.jadroos.minimize && " $loaded " == *" org.jadroos.minimize "* && " $loaded " != *" magiclamp "* ]]; echo $?) "$loaded"
# Slowed again to see the fade (at "instant" it keeps motion.duration.fast); less than the
# moves, so the whole fade fits in the recording.
DBUS_SESSION_BUS_ADDRESS=$bus XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify 6
DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null
kwin_js "$find_js workspace.activeWindow = find('Notes'); print('JADRO ok');" >/dev/null
sleep 0.5
set_minimized Notes true
n=$(record 12-reduce-motion)
frames=$(for ((k = 0; k <= n; k++)); do echo "$(blob "12-reduce-motion-$k" magenta) $(center_pixel "12-reduce-motion-$k" $((bx + bw / 2)) $((by + 40)))"; done)
check "reduce motion: the window fades in place (never smaller or moved)" \
    $(printf '%s\n' "$frames" | python3 -c "
import sys
rows = [list(map(int, l.split())) for l in sys.stdin if l.strip()]
# Every frame shows the window inside its own rectangle (a scale would leave it toward the
# Dock), and the first one still at full size. Nearly faded out, parts of it fall below the
# color threshold, so later frames can look smaller.
shown = [r for r in rows if r[0] > 0]
fading = [r for r in shown if r[6] > 40]  # green rises as magenta fades into the wallpaper
inside = all(r[1] >= $bx and r[2] >= $by and r[1] + r[3] <= $bx + $bw and r[2] + r[4] <= $by + $bh for r in shown)
same = inside and shown and shown[0][1:5] == [$bx, $by, $bw, $bh]
print(0 if same and fading and rows[-1][0] == 0 else 1)") "$(xargs <<<"$frames")"
check "reduce motion: the window ends up hidden" $([[ $(minimized Notes) == true ]]; echo $?)
set_minimized Notes false
wait_frame 13-reduce-motion-back magenta "c > 0 and w == $bw" >/dev/null
# Back to what Reduce motion set, so turning it off has to restore the speed.
DBUS_SESSION_BUS_ADDRESS=$bus XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify 0
ipc appearance reduceMotion false >/dev/null
for ((i = 0; i < 20; i++)); do [[ $(ipc appearance compositorReduceMotion) == false ]] && break; sleep 0.2; done
check "turning reduce motion off puts KDE's animation speed back" $([[ $(speed) == "$speed_before" ]]; echo $?) "speed $(speed), was $speed_before"
check "turning reduce motion off reaches the effect's config" $([[ $(ipc appearance compositorReduceMotion) == false && $(effect_setting) == false ]]; echo $?) "kwinrc $(effect_setting)"
loaded=$(effects)
check "and brings Magic Lamp back" $([[ " $loaded " == *" magiclamp "* && " $loaded " != *" org.jadroos.minimize "* ]]; echo $?) "$loaded"
for ((i = 0; i < 25; i++)); do [[ $(lamp) == $((window_ms * factor)) ]] && break; sleep 0.2; done
check "with Magic Lamp back at motion.duration.window times the speed" $([[ $(lamp) == $((window_ms * factor)) ]]; echo $?) "kwinrc $(lamp)"
# KDE's speed at "instant" without Reduce motion: Magic Lamp follows it too (0 = KWin's
# default duration scaled to nothing).
DBUS_SESSION_BUS_ADDRESS=$bus XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify 0
for ((i = 0; i < 25; i++)); do [[ $(lamp) == 0 ]] && break; sleep 0.2; done
check "KDE's animation speed at instant turns Magic Lamp off" $([[ $(lamp) == 0 ]]; echo $?) "kwinrc $(lamp)"

printf '%s failure(s); screenshots in %s\n' "$failures" "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
(( failures == 0 ))
