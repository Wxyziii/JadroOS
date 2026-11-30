#!/usr/bin/env bash
# Run the nested KWin session (tools/dev-nested.sh) with the JadroOS decoration loaded
# from the build tree. Nothing is installed and the host session is not changed.
#
#   cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
#   desktop/compositor/decoration/dev/run-nested.sh [--dark] [quickshell-config.qml]
#
# --dark layers a dark color scheme (from tokens.json) so apps and the decoration go dark.
# Open test windows with desktop/compositor/decoration/dev/TestWindow.qml (see README).
set -euo pipefail

fail() {
    printf 'run-nested: %s\n' "$*" >&2
    exit 1
}

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../../.." && pwd)
build=${JADRO_DECORATION_BUILD:-$repo/build/decoration}
mode=light
if [[ ${1:-} == --dark ]]; then
    mode=dark
    shift
fi
if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
fi
plugin=$build/plugins/org.kde.kdecoration3/org.jadroos.decoration.so
[[ -f $plugin ]] || fail "No plugin at $plugin. Build it first (see --help) or set JADRO_DECORATION_BUILD."

config_dir=$(mktemp -d)
trap 'rm -rf -- "$config_dir"' EXIT
cp -- "$here/config/kwinrc" "$config_dir/kwinrc"
python3 "$here/write-kdeglobals.py" "$mode" "$config_dir/kdeglobals"

export QT_PLUGIN_PATH="$build/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
export XDG_CONFIG_DIRS="$config_dir:${XDG_CONFIG_DIRS:-/etc/xdg}"
printf 'Decoration: %s (%s)\n' "$plugin" "$mode"
printf 'Open a test window (use the session dir printed below):\n'
# XDG_CONFIG_HOME=<session-dir>/config keeps the host's own kdeglobals from overriding the scheme.
printf '  XDG_CONFIG_DIRS=%q XDG_CONFIG_HOME=<session-dir>/config QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY=<session-dir>/wayland /usr/lib/qt6/bin/qml %q -- "Title" [WIDTHxHEIGHT]\n' \
    "$XDG_CONFIG_DIRS" "$here/TestWindow.qml"
"$repo/tools/dev-nested.sh" "$@"
