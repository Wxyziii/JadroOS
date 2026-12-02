#!/usr/bin/env bash
set -euo pipefail

session=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
root=$(realpath -- "$session/../..")
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
umask 077

runtime="$scratch/usr/local/share/jadroos"
mkdir -p -- "$runtime/desktop/compositor/effects" "$scratch/usr/share/wayland-sessions"
printf 'stock Plasma sentinel\n' > "$scratch/usr/share/wayland-sessions/plasma.desktop"
cp -R --no-preserve=ownership,mode "$root/desktop/shell" "$runtime/desktop/"
cp -R --no-preserve=ownership,mode "$root/desktop/compositor/effects/org.jadroos.missioncontrol" "$runtime/desktop/compositor/effects/"
[[ $(stat -c %a -- "$runtime/desktop/shell") == 700 ]]
[[ $(stat -c %a -- "$runtime/desktop/compositor/effects/org.jadroos.missioncontrol") == 700 ]]
revision=0123456789abcdef0123456789abcdef01234567
for attempt in 1 2; do
    "$session/install-system" --destdir "$scratch" --revision "$revision"
    [[ $(<"$runtime/REVISION") == "$revision" ]]
    (cd "$scratch" && sha256sum --check --quiet "$runtime/runtime.sha256")
    [[ -z $(find "$runtime/desktop" -type f ! -perm 0644 -print) ]]
    [[ -z $(find "$runtime" -type d ! -perm 0755 -print) ]]
    [[ $(stat -c %a -- "$runtime/platform/session/jadro-session") == 755 ]]
    [[ $(stat -c %a -- "$runtime/desktop/shell/shell.qml") == 644 ]]
    cmp -- "$root/desktop/shell/shell.qml" "$runtime/desktop/shell/shell.qml"
    cmp -- "$session/jadroos.desktop" "$scratch/usr/share/wayland-sessions/jadroos.desktop"
    [[ $(readlink "$scratch/usr/local/bin/jadro-session") == /usr/local/share/jadroos/platform/session/jadro-session ]]
    [[ $(<"$scratch/usr/share/wayland-sessions/plasma.desktop") == 'stock Plasma sentinel' ]]
done
printf 'Private-umask regression, repair, reinstall and Plasma entry preservation passed.\n'

printf 'tampered fixture\n' >> "$runtime/desktop/shell/shell.qml"
if (cd "$scratch" && sha256sum --check --quiet "$runtime/runtime.sha256") >/dev/null 2>&1; then
    printf 'The manifest unexpectedly accepted a modified runtime.\n' >&2
    exit 1
fi
printf 'The deploy receipt detected a modified runtime file.\n'
