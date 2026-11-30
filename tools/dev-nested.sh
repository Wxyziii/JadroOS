#!/usr/bin/env bash
set -euo pipefail

fail() {
    printf 'dev-nested: %s\n' "$*" >&2
    exit 1
}

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    printf 'Usage: %s [quickshell-config.qml]\n' "${0##*/}"
    exit 0
fi
(( $# <= 1 )) || fail "Expected at most one Quickshell config path. See --help."
config=${1:-"$script_dir/../desktop/shell/shell.qml"}
[[ -f $config && -r $config ]] || fail "Cannot read $config. The default shell arrives in T0.8. Pass an existing QML entry point to test now."
[[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR && -n ${WAYLAND_DISPLAY:-} ]] ||
    fail "Run from a Wayland desktop session with XDG_RUNTIME_DIR and WAYLAND_DISPLAY set."
for dependency in kwin_wayland quickshell dbus-daemon; do
    command -v "$dependency" >/dev/null || fail "Missing $dependency."
done
config=$(realpath -- "$config")

session_dir=$(mktemp -d -- "$XDG_RUNTIME_DIR/jadro.XXXXXXXX")
kwin_pid=
shell_pid=
bus_pid=
cleanup() {
    trap '' HUP INT TERM
    for pid in "$shell_pid" "$kwin_pid" "$bus_pid"; do
        if [[ -n $pid ]]; then
            kill "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
        fi
    done
    rm -f -- "$session_dir/bus" "$session_dir/wayland" "$session_dir/wayland.lock"
    # Only the temporary configuration tree belongs to this session.
    rm -rf -- "$session_dir/config"
    rmdir -- "$session_dir"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

export XDG_CONFIG_HOME="$session_dir/config"
mkdir -- "$XDG_CONFIG_HOME"
export QT_QPA_PLATFORM=wayland
# The shell imports the design tokens as the JadroOS.DesignSystem module.
export QML_IMPORT_PATH="$(realpath -- "$script_dir/../desktop/design-system/qml")${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
unset WAYLAND_SOCKET
socket="$session_dir/wayland"

# Keep KWin's service names and screenshot endpoint off the host session bus.
unset DBUS_SESSION_BUS_ADDRESS DBUS_SESSION_BUS_PID DBUS_SESSION_BUS_WINDOWID
dbus-daemon --session --nofork --print-address > "$session_dir/bus" &
bus_pid=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    if [[ -s $session_dir/bus ]] && IFS= read -r DBUS_SESSION_BUS_ADDRESS < "$session_dir/bus" && [[ -n $DBUS_SESSION_BUS_ADDRESS ]]; then
        break
    fi
    kill -0 "$bus_pid" 2>/dev/null || fail "The private D-Bus daemon exited before publishing its address."
    sleep 0.1
done
[[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] || fail "Timed out waiting for the private D-Bus address."
export DBUS_SESSION_BUS_ADDRESS

shortcut_flags=(--no-global-shortcuts)
if [[ ${JADRO_NESTED_GLOBAL_SHORTCUTS:-0} == 1 ]]; then
    shortcut_flags=()
fi

# KWin selects windowed mode when given the parent Wayland display.
kwin_wayland --wayland-display "$WAYLAND_DISPLAY" --socket "$socket" \
    --width 1024 --height 768 --no-lockscreen "${shortcut_flags[@]}" --no-kactivities &
kwin_pid=$!
for ((attempt = 0; attempt < 100; attempt++)); do
    [[ ! -S $socket ]] || break
    kill -0 "$kwin_pid" 2>/dev/null || fail "KWin exited before opening its Wayland socket."
    sleep 0.1
done
[[ -S $socket ]] || fail "Timed out waiting for the nested Wayland socket."

WAYLAND_DISPLAY="$socket" quickshell --path "$config" &
shell_pid=$!
printf 'Nested session: %s\n' "$session_dir"
printf 'Capture with: %q %q [output.png]\n' "$script_dir/screenshot-nested.sh" "$session_dir"
wait -n "$kwin_pid" "$shell_pid" "$bus_pid"
