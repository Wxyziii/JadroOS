#!/usr/bin/env bash
# Run the nested KWin session (tools/dev-nested.sh) with the JadroOS decoration loaded
# from the build tree and the window switcher, snapping and minimize pieces from the repo.
# Nothing is installed and the host session is not changed.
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
# Edge-drag snapping preview (T2.3): KWin looks QmlPath up in the data directories.
mkdir -p -- "$config_dir/data/kwin/outline/jadroos"
ln -s -- "$repo/desktop/compositor/outline/outline.qml" "$config_dir/data/kwin/outline/jadroos/outline.qml"
ln -s -- "$repo/desktop/compositor/outline/OutlineView.qml" "$config_dir/data/kwin/outline/jadroos/OutlineView.qml"
printf '\n[Outline]\nQmlPath=kwin/outline/jadroos/outline.qml\n' >> "$config_dir/kwinrc"
python3 "$here/write-kdeglobals.py" "$mode" "$config_dir/kdeglobals"
# The JadroOS color schemes, which the shell applies when its appearance is set to light or dark.
mkdir -p -- "$config_dir/data/color-schemes"
ln -s -- "$repo/desktop/design-system/kde/JadroOSLight.colors" "$repo/desktop/design-system/kde/JadroOSDark.colors" \
    "$config_dir/data/color-schemes/"
# JADRO_ANIMATION_FACTOR slows (or speeds) KDE's animations from the start; QML effects read
# it once (through Kirigami) when KWin starts. Tests use it to catch animations mid-way.
if [[ -n ${JADRO_ANIMATION_FACTOR:-} ]]; then
    [[ $JADRO_ANIMATION_FACTOR =~ ^[0-9]+([.][0-9]+)?$ ]] || fail "JADRO_ANIMATION_FACTOR must be a number."
    printf '\n[KDE]\nAnimationDurationFactor=%s\n' "$JADRO_ANIMATION_FACTOR" >> "$config_dir/kdeglobals"
fi

# The window switcher theme (T2.1) is found through XDG_DATA_DIRS as kwin/tabbox/<id>.
mkdir -p -- "$config_dir/data/kwin/tabbox"
ln -s -- "$repo/desktop/compositor/tabbox/org.jadroos.switcher" "$config_dir/data/kwin/tabbox/org.jadroos.switcher"
# The JadroOS Snap script (T2.2), whose layouts the green button's popup uses (T2.3).
mkdir -p -- "$config_dir/data/kwin/scripts"
ln -s -- "$repo/desktop/compositor/scripts/snap" "$config_dir/data/kwin/scripts/org.jadroos.snap"
# The minimize-to-Dock effect (T2.4), which the shell loads while Reduce motion is on.
mkdir -p -- "$config_dir/data/kwin/effects"
ln -s -- "$repo/desktop/compositor/effects/org.jadroos.minimize" "$config_dir/data/kwin/effects/org.jadroos.minimize"
# Mission Control (T2.5), enabled in config/kwinrc.
ln -s -- "$repo/desktop/compositor/effects/org.jadroos.missioncontrol" "$config_dir/data/kwin/effects/org.jadroos.missioncontrol"

export QT_PLUGIN_PATH="$build/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
export XDG_CONFIG_DIRS="$config_dir:${XDG_CONFIG_DIRS:-/etc/xdg}"
export XDG_DATA_DIRS="$config_dir/data:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
printf 'Decoration: %s (%s)\n' "$plugin" "$mode"
printf 'Open a test window (use the session dir printed below):\n'
# XDG_CONFIG_HOME=<session-dir>/config keeps the host's own kdeglobals from overriding the scheme.
printf '  XDG_CONFIG_DIRS=%q XDG_CONFIG_HOME=<session-dir>/config QT_QPA_PLATFORMTHEME=kde QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY=<session-dir>/wayland /usr/lib/qt6/bin/qml %q -- "Title" [WIDTHxHEIGHT]\n' \
    "$XDG_CONFIG_DIRS" "$here/TestWindow.qml"
# JADRO_DEV_NESTED may name another launcher with the same interface (the window switcher
# test uses a copy with global shortcuts enabled until tools/dev-nested.sh has an option).
"${JADRO_DEV_NESTED:-$repo/tools/dev-nested.sh}" "$@"
