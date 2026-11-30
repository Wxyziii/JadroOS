#!/usr/bin/env bash
set -euo pipefail

fail() {
    printf 'screenshot-nested: %s\n' "$*" >&2
    exit 1
}

if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    printf 'Usage: %s session-directory [output.png]\n' "${0##*/}"
    exit 0
fi
(( $# >= 1 && $# <= 2 )) || fail "Pass the session directory printed by dev-nested.sh. See --help."
session_dir=$(realpath -- "$1")
[[ -S $session_dir/wayland && -r $session_dir/bus ]] || fail "No running nested session at $session_dir."
IFS= read -r bus < "$session_dir/bus" && [[ -n $bus ]] || fail "Cannot read the nested D-Bus address."
command -v spectacle >/dev/null || fail "Missing spectacle."

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
output=${2:-"$script_dir/../out/nested.png"}
[[ $output == *.png ]] || fail "Output filename must end in .png."
if (( $# == 1 )); then
    mkdir -p -- "$(dirname -- "$output")"
fi
output=$(realpath -m -- "$output")
capture=$(mktemp --suffix=.png -- "$(dirname -- "$output")/.jadro-capture.XXXXXXXX")
trap 'rm -f -- "$capture"' EXIT

# Connect to the nested compositor and its private screenshot service.
env -u WAYLAND_SOCKET WAYLAND_DISPLAY="$session_dir/wayland" \
    DBUS_SESSION_BUS_ADDRESS="$bus" XDG_CONFIG_HOME="$session_dir/config" \
    QT_QPA_PLATFORM=wayland timeout 15s spectacle --new-instance \
    --background --nonotify --fullscreen --output "$capture" ||
    fail "Spectacle could not capture the nested output."
signature=$(od -An -tx1 -N8 -- "$capture" | tr -d ' \n')
[[ $signature == 89504e470d0a1a0a ]] || fail "Spectacle did not write a PNG."
mv -T -- "$capture" "$output"
printf 'Saved %s\n' "$output"
