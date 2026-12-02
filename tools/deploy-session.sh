#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() { printf 'deploy-session: %s\n' "$*" >&2; exit 1; }
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
runtime=/usr/local/share/jadroos
plugin="${XDG_DATA_HOME:-$HOME/.local/share}/jadroos/lib/qt6/plugins/org.kde.kdecoration3/org.jadroos.decoration.so"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/jadroos/decoration"

verify_runtime() {
    [[ -r $runtime/REVISION && -r $runtime/runtime.sha256 ]] ||
        fail "This installation has no deploy receipt. Run deploy to update it."
    local installed
    installed=$(<"$runtime/REVISION")
    printf 'Installed runtime: %s\n' "$installed"
    [[ $installed == "$1" ]] || fail "Expected revision $1."
    (cd / && sha256sum --check --quiet "$runtime/runtime.sha256")
    [[ $(readlink /usr/local/bin/jadro-session) == "$runtime/platform/session/jadro-session" ]] ||
        fail "The session entry points at the wrong launcher."
    [[ -r $plugin && -r $cache/installed.sha256 && -r $cache/installed-revision ]] ||
        fail "The user decoration or its deploy receipt is missing."
    [[ $(<"$cache/installed-revision") == "$installed" ]] ||
        fail "The user decoration receipt belongs to another deployment."
    sha256sum --check --quiet "$cache/installed.sha256"
    printf 'Verified managed runtime files, launcher link and user decoration.\n'
}

(( EUID != 0 )) || fail "Run as the desktop user."
action=${1:-deploy}
case $action in
    -h|--help)
        printf 'Usage: deploy-session.sh [deploy|prepare|status] [GIT_REF]\n'
        exit 0 ;;
    deploy|prepare|status) ;;
    *) fail "Use deploy, prepare or status." ;;
esac
(( $# <= 2 )) || fail "Specify at most one Git ref."
ref=${2:-origin/main}
if [[ $action != status && $ref == origin/main ]]; then
    git -C "$repo" fetch origin main
fi
revision=$(git -C "$repo" rev-parse --verify --end-of-options "$ref^{commit}")
if [[ $action == status ]]; then
    verify_runtime "$revision"
    exit
fi

mkdir -p -- "$cache"
exec {lock}>"$cache/deploy.lock"
flock -x "$lock"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
git -C "$repo" archive "$revision" | tar -xf - -C "$scratch"
mkdir -- "$scratch/staged"
"$scratch/platform/session/install-system" --destdir "$scratch/staged" --revision "$revision" ||
    fail "Runtime staging failed. Use a revision that includes the deploy installer."

for dependency in kwin_wayland Xwayland quickshell busctl loginctl dbus-monitor stdbuf plasma-apply-colorscheme; do
    command -v "$dependency" >/dev/null ||
        fail "Missing $dependency. See the Arch dependency list in platform/session/README.md."
done

versions=$(pacman -Q kwin kdecoration kcoreaddons qt6-base gcc cmake ninja) ||
    fail "Install the Arch decoration build dependencies in platform/session/README.md."
key=$({
    git -C "$repo" rev-parse "$revision:desktop/compositor/decoration" "$revision:desktop/design-system/cpp/jadro/tokens.h"
    printf '%s\n' "$versions"
} | sha256sum)
key=${key%% *}
artifact="$cache/$key.so"
if [[ ! -s $artifact ]]; then
    cmake -S "$scratch/desktop/compositor/decoration" -B "$scratch/build" -G Ninja -DCMAKE_INSTALL_LIBDIR=lib
    cmake --build "$scratch/build"
    QT_QPA_PLATFORM=offscreen ctest --test-dir "$scratch/build" --output-on-failure --no-tests=error
    cmake --install "$scratch/build" --prefix "$scratch/plugin"
    install -m 0644 -- "$scratch/plugin/lib/qt6/plugins/org.kde.kdecoration3/org.jadroos.decoration.so" "$artifact.tmp"
    mv -T -- "$artifact.tmp" "$artifact"
else
    printf 'Using cached decoration for this source and toolchain.\n'
fi

if [[ $action == prepare ]]; then
    printf 'Prepared and verified the staged runtime and decoration for %s.\n' "$revision"
    exit
fi

if pgrep -u "$UID" -f -- "^quickshell --path $runtime/desktop/shell/shell[.]qml$" >/dev/null; then
    fail "Log out of JadroOS before updating its active runtime."
fi
mkdir -p -- "$(dirname -- "$plugin")"
sudo "$scratch/platform/session/install-system" --revision "$revision"
install -m 0644 -- "$artifact" "$plugin"
sha256sum -- "$plugin" > "$cache/installed.sha256"
printf '%s\n' "$revision" > "$cache/installed-revision"
verify_runtime "$revision"
printf 'Log out, then select JadroOS to load this update.\n'
