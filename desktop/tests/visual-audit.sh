#!/usr/bin/env bash
# Phase 2 visual audit: one nested KWin session, every desktop surface in a known state,
# a screenshot of each. For reviewing look and consistency by eye; the per-component tests
# check behavior.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/tests/visual-audit.sh [--dark] [output-dir]
#
# Scenes: desktop (active and inactive windows, menu bar, Dock), app menu, Dock magnification,
# snap layout popup, edge-drag preview, Alt+Tab, Mission Control (one and two spaces), Magic
# Lamp mid-way, About window, the shell's appearance set opposite to the system's, and the
# effects' state with Reduce motion on.
#
# Alt+Tab and Mission Control need KWin's global shortcuts; tools/dev-nested.sh still passes
# --no-global-shortcuts whatever JADRO_NESTED_GLOBAL_SHORTCUTS says, so this runs a copy of it
# without the flag.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
flag=()
mode=light
if [[ ${1:-} == --dark ]]; then
    flag=(--dark)
    mode=dark
    shift
fi
out=${1:-$repo/out/visual-audit-$mode}
mkdir -p -- "$out"
inject=$build/jadro-fake-input
[[ -x $inject ]] || { echo "visual-audit: build jadro-fake-input first (see the header)" >&2; exit 2; }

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

mkdir -p -- "$work/tools"
sed -e 's/ --no-global-shortcuts//' -e "s|\"\$script_dir/\.\./desktop/|\"$repo/desktop/|g" \
    "$repo/tools/dev-nested.sh" > "$work/tools/dev-nested.sh"
chmod +x "$work/tools/dev-nested.sh"

log=$work/session.log
JADRO_DEV_NESTED="$work/tools/dev-nested.sh" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kwin_scripting=true" \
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
sleep 2

inj() { WAYLAND_DISPLAY="$session/wayland" "$inject" "$@"; }
ipc() { WAYLAND_DISPLAY="$session/wayland" quickshell ipc --path "$repo/desktop/shell/shell.qml" call "$@"; }
shot() { "$repo/tools/screenshot-nested.sh" "$session" "$out/$1.png" >/dev/null; printf 'shot %s\n' "$1"; }
note() { printf '%s\n' "$*" | tee -a "$out/notes.txt"; }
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
open_window() { # title x y
    env -u WAYLAND_SOCKET XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" \
        QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY="$session/wayland" \
        DBUS_SESSION_BUS_ADDRESS="$bus" /usr/lib/qt6/bin/qml \
        "$repo/desktop/compositor/decoration/dev/TestWindow.qml" -- "$1" 420x280 >/dev/null 2>&1 &
    clients+=($!)
    sleep 2
    kwin_js "$find_js const w = find('$1'); w.frameGeometry = {x: $2, y: $3, width: 420, height: 308}; print('JADRO ok');" >/dev/null
}
activate() { kwin_js "$find_js workspace.activeWindow = find('$1'); print('JADRO ok');" >/dev/null; sleep 0.4; }
effects() { DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadedEffects | grep -E 'magiclamp|org.jadroos|overview|squash' | sort | xargs; }
away() { inj move 1000 330 sleep 300; }

note "mode: $mode"
note "effects at start: $(effects)"

# 01: right after windows open, then settled (the first shot catches any cross-fades).
open_window Notes 80 90
open_window Mail 520 160
shot 01a-just-opened
sleep 2
activate Mail
away
shot 01b-desktop

# 02: app menu.
inj move 30 12 sleep 200 click sleep 600 move 60 44 sleep 100 move 64 44 sleep 400
shot 02-app-menu
inj key escape sleep 500
away

# 03: Dock magnification and name label.
read -r dx dfb < <(ipc dock state | python3 -c "import json,sys; d=json.load(sys.stdin); i=d['items'][1]; print(i['x'], i['fromBottom'])")
inj move "$dx" $((768 - dfb)) sleep 900
shot 03-dock-hover
away

# 04: snap layout popup on the active window's green button (Mail at 520,160).
inj move $((520 + 18 + 40)) $((160 + 14)) sleep 1200
shot 04-snap-popup
inj key escape sleep 300
away

# 05: edge-drag preview.
inj move $((520 + 200)) $((160 + 14)) sleep 200 press sleep 200 move 900 300 sleep 150 move 1023 300 sleep 1500 release sleep 500 &
dragger=$!
sleep 1.6
shot 05-edge-drag
wait "$dragger"
kwin_js "$find_js const w = find('Mail'); if (w.tile) w.tile = null; w.setMaximize(false, false); w.frameGeometry = {x: 520, y: 160, width: 420, height: 308}; print('JADRO ok');" >/dev/null
away

# 06: Alt+Tab, held.
inj keydown alt sleep 150 key tab sleep 1500 keyup alt sleep 400 &
holder=$!
sleep 1.1
shot 06-alt-tab
wait "$holder"
activate Mail
away

# 07: Mission Control, with a window hovered.
inj keydown ctrl sleep 80 key up sleep 80 keyup ctrl sleep 1200
shot 07a-mission-control
inj move 300 400 sleep 500
shot 07b-mission-control-hover
# Second space from the + button (as the Mission Control test computes it).
read -r XL S TL < <(python3 -c "import json; t=json.load(open('$repo/desktop/design-system/tokens.json')); print(t['spacing']['xl'], t['spacing']['s'], t['size']['targetLarge'])")
inj move $((1024 - XL - TL / 2)) $((S + 48)) sleep 300 click sleep 800 move 1000 600 sleep 300
shot 07c-two-spaces
inj key escape sleep 800
away

# 08: Magic Lamp mid-way (its duration stretched for the shot).
XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kwinrc --group Effect-magiclamp --key AnimationDuration 6000
DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect magiclamp >/dev/null
kwin_js "$find_js find('Notes').minimized = true; print('JADRO ok');" >/dev/null
sleep 1.2
shot 08-magic-lamp
sleep 6
kwin_js "$find_js const w = find('Notes'); w.minimized = false; workspace.activeWindow = w; print('JADRO ok');" >/dev/null
sleep 7
XDG_CONFIG_HOME="$session/config" kwriteconfig6 --file kwinrc --group Effect-magiclamp --key AnimationDuration 400
DBUS_SESSION_BUS_ADDRESS=$bus qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect magiclamp >/dev/null

# 09: About window.
ipc menubar open >/dev/null
sleep 0.4
inj key enter sleep 1500
away
shot 09-about
kwin_js "const a = workspace.windowList().find(w => w.caption.startsWith('About')); if (a) a.closeWindow(); print('JADRO ok');" >/dev/null
sleep 0.5

# 10: the shell's appearance opposite to the system's color scheme.
opposite=$([[ $mode == light ]] && echo dark || echo light)
ipc appearance set "$opposite" >/dev/null
sleep 1
activate Mail
away
shot 10-shell-$opposite-system-$mode
inj keydown ctrl sleep 80 key up sleep 80 keyup ctrl sleep 1200 move 300 400 sleep 500
shot 10b-mission-control-shell-$opposite
inj key escape sleep 800
ipc appearance set auto >/dev/null
sleep 0.5

# 11: Reduce motion: which effects follow it.
ipc appearance reduceMotion true >/dev/null
sleep 2
note "reduce motion on: effects $(effects)"
note "reduce motion on: kwinrc minimize $(XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kwinrc --group Effect-org.jadroos.minimize --key ReduceMotion), mission control $(XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kwinrc --group Effect-org.jadroos.missioncontrol --key ReduceMotion)"
note "reduce motion on: KDE AnimationDurationFactor (switcher, edge-drag preview follow this) = '$(XDG_CONFIG_DIRS="$config_dirs" XDG_CONFIG_HOME="$session/config" kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor)'"
ipc appearance reduceMotion false >/dev/null
sleep 2
note "reduce motion off: effects $(effects)"

printf 'screenshots and notes in %s\n' "$out"
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml" >/dev/null 2>&1 || true
