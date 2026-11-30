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
printf '[Windows]\nFocusPolicy=FocusFollowsMouse\n' > "$scratch/partial/jadroos/kwinrc"
XDG_CONFIG_HOME="$scratch/partial" "$installer" >/dev/null
grep -Fxq 'FocusPolicy=FocusFollowsMouse' "$scratch/partial/jadroos/kwinrc"
cmp -- "$session_dir/defaults/kglobalshortcutsrc" "$scratch/partial/jadroos/kglobalshortcutsrc"

setting() {
    kreadconfig6 --file "$1" --group Plugins --key "$2"
}

legacy="$scratch/legacy/jadroos"
mkdir -p -- "$legacy"
cat > "$legacy/kwinrc" <<'EOF'
[Desktops]
Number=2
Name_1=Work

[Plugins]
org.jadroos.snapEnabled=false
blurEnabled=true

[Effect-org.jadroos.minimize]
ReduceMotion=true
EOF
printf '[kwin]\nWindow Minimize=none,none,Minimize Window\n' > "$legacy/kglobalshortcutsrc"
legacy_shortcuts=$(sha256sum -- "$legacy/kglobalshortcutsrc")
cp -- "$legacy/kwinrc" "$scratch/legacy-original"

# Fail during the second KConfig write. The first write must stay staged.
mkdir -- "$scratch/bin"
export JADRO_TEST_REAL_KWRITECONFIG=$(command -v kwriteconfig6)
cat > "$scratch/bin/kwriteconfig6" <<'EOF'
#!/usr/bin/env bash
[[ $6 != magiclampEnabled ]] || exit 1
exec "$JADRO_TEST_REAL_KWRITECONFIG" "$@"
EOF
chmod +x "$scratch/bin/kwriteconfig6"
must_fail 'Cannot set [Plugins] magiclampEnabled' env PATH="$scratch/bin:$PATH" \
    XDG_CONFIG_HOME="$scratch/legacy" "$installer"
cmp -- "$scratch/legacy-original" "$legacy/kwinrc"

for choice in org.jadroos.minimizeEnabled=false squashEnabled=true magiclampEnabled=true; do
    custom="$scratch/${choice%%=*}"
    mkdir -p -- "$custom/jadroos"
    printf '[Plugins]\n%s\n' "$choice" > "$custom/jadroos/kwinrc"
    custom_hash=$(sha256sum -- "$custom/jadroos/kwinrc")
    XDG_CONFIG_HOME="$custom" "$installer" >/dev/null
    [[ $(sha256sum -- "$custom/jadroos/kwinrc") == "$custom_hash" ]]
done

pids=()
for attempt in {1..6}; do
    XDG_CONFIG_HOME="$scratch/legacy" "$installer" > "$scratch/legacy-$attempt.log" &
    pids+=("$!")
done
for pid in "${pids[@]}"; do
    wait "$pid"
done
[[ $(setting "$legacy/kwinrc" org.jadroos.minimizeEnabled) == true ]]
[[ $(setting "$legacy/kwinrc" squashEnabled) == false ]]
[[ $(setting "$legacy/kwinrc" magiclampEnabled) == false ]]
[[ $(setting "$legacy/kwinrc" org.jadroos.snapEnabled) == false ]]
[[ $(setting "$legacy/kwinrc" blurEnabled) == true ]]
[[ $(kreadconfig6 --file "$legacy/kwinrc" --group Desktops --key Name_1) == Work ]]
[[ $(kreadconfig6 --file "$legacy/kwinrc" --group Effect-org.jadroos.minimize --key ReduceMotion) == true ]]
[[ $(sha256sum -- "$legacy/kglobalshortcutsrc") == "$legacy_shortcuts" ]]
[[ $(sha256sum -- "$XDG_CONFIG_HOME/"{kwinrc,kglobalshortcutsrc}) == "$before" ]]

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
printf 'Fresh, repeated, partial, concurrent, and rejected installs and migrations passed. Plasma files stayed byte-identical.\n'
