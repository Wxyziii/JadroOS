#!/usr/bin/env bash
set -euo pipefail

session_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
installer="$session_dir/install-defaults"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home"
mkdir -p -- "$HOME/.config"
export XDG_CONFIG_HOME="$scratch/config with spaces"
mkdir -- "$XDG_CONFIG_HOME"
profile="$XDG_CONFIG_HOME/jadroos"
printf 'Plasma KWin settings\n' > "$XDG_CONFIG_HOME/kwinrc"
printf 'Plasma shortcuts\n' > "$XDG_CONFIG_HOME/kglobalshortcutsrc"
before=$(sha256sum -- "$XDG_CONFIG_HOME/"{kwinrc,kglobalshortcutsrc})

[[ $("$installer") == "$profile" ]]
cmp -- "$session_dir/defaults/kwinrc" "$profile/kwinrc"
cmp -- "$session_dir/defaults/kglobalshortcutsrc" "$profile/kglobalshortcutsrc"
[[ $(stat -c %a -- "$profile" "$profile/kwinrc" "$profile/kglobalshortcutsrc") == $'700\n600\n600' ]]
printf '\n# User override\n' >> "$profile/kwinrc"
printf '\n# Custom shortcut\n' >> "$profile/kglobalshortcutsrc"
before_profile=$(sha256sum -- "$profile/"{kwinrc,kglobalshortcutsrc})
before_inode=$(stat -c %i -- "$profile/"{kwinrc,kglobalshortcutsrc})
"$installer" >/dev/null
[[ $(sha256sum -- "$profile/"{kwinrc,kglobalshortcutsrc}) == "$before_profile" ]]
[[ $(stat -c %i -- "$profile/"{kwinrc,kglobalshortcutsrc}) == "$before_inode" ]]

must_fail() {
    local diagnostic=$1
    shift
    if "$@" > "$scratch/install.log" 2>&1; then
        printf 'Unexpected installation success: %s\n' "$*" >&2
        exit 1
    fi
    rg -Fq -- "$diagnostic" "$scratch/install.log"
}

must_fail 'must be an absolute path' env XDG_CONFIG_HOME=relative "$installer"
mkdir -p -- "$scratch/symlink-profile" "$scratch/blocked/jadroos"
ln -s -- "$profile" "$scratch/symlink-profile/jadroos"
must_fail 'profile cannot be a symlink' env XDG_CONFIG_HOME="$scratch/symlink-profile" "$installer"
ln -s -- "$XDG_CONFIG_HOME/kwinrc" "$scratch/blocked/jadroos/kglobalshortcutsrc"
must_fail 'config cannot be a symlink' env XDG_CONFIG_HOME="$scratch/blocked" "$installer"
[[ ! -e $scratch/blocked/jadroos/kwinrc ]]
[[ $(sha256sum -- "$XDG_CONFIG_HOME/"{kwinrc,kglobalshortcutsrc}) == "$before" ]]

mkdir -p -- "$scratch/partial/jadroos"
printf 'Keep this\n' > "$scratch/partial/jadroos/kwinrc"
XDG_CONFIG_HOME="$scratch/partial" "$installer" >/dev/null
[[ $(<"$scratch/partial/jadroos/kwinrc") == 'Keep this' ]]
cmp -- "$session_dir/defaults/kglobalshortcutsrc" "$scratch/partial/jadroos/kglobalshortcutsrc"

pids=()
for attempt in {1..6}; do
    XDG_CONFIG_HOME="$scratch/concurrent" "$installer" > "$scratch/concurrent-$attempt.log" &
    pids+=("$!")
done
for pid in "${pids[@]}"; do
    wait "$pid"
done
cmp -- "$session_dir/defaults/kwinrc" "$scratch/concurrent/jadroos/kwinrc"
cmp -- "$session_dir/defaults/kglobalshortcutsrc" "$scratch/concurrent/jadroos/kglobalshortcutsrc"
[[ $(env -u XDG_CONFIG_HOME "$installer") == "$HOME/.config/jadroos" ]]
printf 'Fresh, repeated, partial, concurrent, and rejected installs passed. Plasma files stayed byte-identical.\n'
