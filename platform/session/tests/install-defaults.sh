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
printf '[kwin]\nOverview=Meta+W,Meta+W,Toggle Overview\nWindow Minimize=none,none,Minimize Window\n' > "$legacy/kglobalshortcutsrc"
legacy_shortcuts=$(sha256sum -- "$legacy/kglobalshortcutsrc")
cp -- "$legacy/kwinrc" "$scratch/legacy-original"

# Fail during the second KConfig write. The first write must stay staged.
mkdir -- "$scratch/bin"
export JADRO_TEST_REAL_KWRITECONFIG=$(command -v kwriteconfig6)
cat > "$scratch/bin/kwriteconfig6" <<'EOF'
#!/usr/bin/env bash
[[ $6 != "${JADRO_TEST_FAIL_PLUGIN:-magiclampEnabled}" ]] || exit 1
exec "$JADRO_TEST_REAL_KWRITECONFIG" "$@"
EOF
chmod +x "$scratch/bin/kwriteconfig6"
must_fail 'Cannot set [Plugins] magiclampEnabled' env PATH="$scratch/bin:$PATH" \
    XDG_CONFIG_HOME="$scratch/legacy" "$installer"
cmp -- "$scratch/legacy-original" "$legacy/kwinrc"

for choice in org.jadroos.minimizeEnabled=false squashEnabled=true magiclampEnabled=true magiclampEnabled=false; do
    custom="$scratch/$choice"
    mkdir -p -- "$custom/jadroos"
    printf '[Plugins]\n%s\n' "$choice" > "$custom/jadroos/kwinrc"
    printf '[kwin]\nOverview=Meta+O,Meta+W,Toggle Overview\n' > "$custom/jadroos/kglobalshortcutsrc"
    custom_hash=$(sha256sum -- "$custom/jadroos/"{kwinrc,kglobalshortcutsrc})
    XDG_CONFIG_HOME="$custom" "$installer" >/dev/null
    [[ $(sha256sum -- "$custom/jadroos/"{kwinrc,kglobalshortcutsrc}) == "$custom_hash" ]]
done

# Explicit opt-out and custom timing distinguish these profiles from PR #32's defaults.
for customized_group in JadroOS Effect-magiclamp; do
    custom="$scratch/$customized_group"
    mkdir -p -- "$custom/jadroos"
    printf '[Plugins]\norg.jadroos.minimizeEnabled=true\nsquashEnabled=false\nmagiclampEnabled=false\n' > "$custom/jadroos/kwinrc"
    if [[ $customized_group == JadroOS ]]; then
        printf '\n[JadroOS]\nManageMinimizeEffect=false\n' >> "$custom/jadroos/kwinrc"
    else
        printf '\n[Effect-magiclamp]\nAnimationDuration=725\n' >> "$custom/jadroos/kwinrc"
    fi
    printf '[kwin]\nOverview=Meta+O,Meta+W,Toggle Overview\n' > "$custom/jadroos/kglobalshortcutsrc"
    custom_hash=$(sha256sum -- "$custom/jadroos/"{kwinrc,kglobalshortcutsrc})
    XDG_CONFIG_HOME="$custom" "$installer" >/dev/null
    [[ $(sha256sum -- "$custom/jadroos/"{kwinrc,kglobalshortcutsrc}) == "$custom_hash" ]]
done

for choice in overviewEnabled=true overviewEnabled=false org.jadroos.missioncontrolEnabled=false; do
    custom="$scratch/$choice"
    mkdir -p -- "$custom/jadroos"
    printf '[JadroOS]\nManageMinimizeEffect=false\n[Plugins]\n%s\n' "$choice" > "$custom/jadroos/kwinrc"
    custom_hash=$(sha256sum -- "$custom/jadroos/kwinrc")
    XDG_CONFIG_HOME="$custom" "$installer" >/dev/null
    [[ $(sha256sum -- "$custom/jadroos/kwinrc") == "$custom_hash" ]]
done

scale="$scratch/scale/jadroos"
mkdir -p -- "$scale"
cp -- "$scratch/legacy-original" "$scale/kwinrc"
kwriteconfig6 --file "$scale/kwinrc" --group Plugins --key org.jadroos.minimizeEnabled true
kwriteconfig6 --file "$scale/kwinrc" --group Plugins --key squashEnabled false
kwriteconfig6 --file "$scale/kwinrc" --group Plugins --key magiclampEnabled false
XDG_CONFIG_HOME="$scratch/scale" "$installer" >/dev/null
[[ $(setting "$scale/kwinrc" magiclampEnabled) == false ]]
[[ $(setting "$scale/kwinrc" org.jadroos.minimizeEnabled) == true ]]

# A previously managed Magic Lamp profile adopts window motion. Keep the
# inactive duration and unrelated preferences in case the user opts out later.
managed="$scratch/managed/jadroos"
mkdir -p -- "$managed"
cat > "$managed/kwinrc" <<'EOF'
[JadroOS]
ManageMinimizeEffect=true
[Plugins]
org.jadroos.minimizeEnabled=false
magiclampEnabled=true
squashEnabled=false
overviewEnabled=false
[Effect-magiclamp]
AnimationDuration=725
EOF
XDG_CONFIG_HOME="$scratch/managed" "$installer" >/dev/null
[[ $(setting "$managed/kwinrc" org.jadroos.minimizeEnabled) == true ]]
[[ $(setting "$managed/kwinrc" magiclampEnabled) == false ]]
[[ $(kreadconfig6 --file "$managed/kwinrc" --group Effect-magiclamp --key AnimationDuration) == 725 ]]
managed_hash=$(sha256sum "$managed/kwinrc")
XDG_CONFIG_HOME="$scratch/managed" "$installer" >/dev/null
[[ $(sha256sum "$managed/kwinrc") == "$managed_hash" ]]

# Fail after Overview is staged but before Mission Control can be enabled.
legacy_overview="$scratch/legacy-overview/jadroos"
mkdir -p -- "$legacy_overview"
printf '[JadroOS]\nManageMinimizeEffect=true\n[Plugins]\norg.jadroos.minimizeEnabled=true\nmagiclampEnabled=false\nsquashEnabled=false\n' > "$legacy_overview/kwinrc"
printf '[kwin]\nOverview=Meta+W,Meta+W,Übersicht umschalten\n' > "$legacy_overview/kglobalshortcutsrc"
original=$(sha256sum -- "$legacy_overview/"{kwinrc,kglobalshortcutsrc})
must_fail 'Cannot set [Plugins] org.jadroos.missioncontrolEnabled' env PATH="$scratch/bin:$PATH" \
    JADRO_TEST_FAIL_PLUGIN=org.jadroos.missioncontrolEnabled \
    XDG_CONFIG_HOME="$scratch/legacy-overview" "$installer"
[[ $(sha256sum -- "$legacy_overview/"{kwinrc,kglobalshortcutsrc}) == "$original" ]]
XDG_CONFIG_HOME="$scratch/legacy-overview" "$installer" >/dev/null
[[ $(setting "$legacy_overview/kwinrc" org.jadroos.missioncontrolEnabled) == true ]]
[[ $(setting "$legacy_overview/kwinrc" overviewEnabled) == false ]]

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
[[ $(setting "$legacy/kwinrc" org.jadroos.missioncontrolEnabled) == true ]]
[[ $(setting "$legacy/kwinrc" overviewEnabled) == false ]]
[[ -z $(kreadconfig6 --file "$legacy/kwinrc" --group Effect-magiclamp --key AnimationDuration) ]]
[[ $(kreadconfig6 --file "$legacy/kwinrc" --group JadroOS --key ManageMinimizeEffect) == true ]]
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
