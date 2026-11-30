#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
[[ -n ${WAYLAND_DISPLAY:-} && -d ${XDG_RUNTIME_DIR:-} ]] ||
    { printf 'Run from the dev VM Wayland desktop.\n' >&2; exit 1; }
scratch=$(mktemp -d -- "$XDG_RUNTIME_DIR/jadro-test.XXXXXXXX")
launcher=
cleanup() {
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    rm -rf -- "$scratch"
}
trap cleanup EXIT

mkdir -- "$scratch/bin" "$scratch/config" "$scratch/state"
export JADRO_TEST_DIR="$scratch" JADRO_TEST_PARENT_DISPLAY="$WAYLAND_DISPLAY"
export XDG_CONFIG_HOME="$scratch/config" XDG_STATE_HOME="$scratch/state"

cat > "$scratch/bin/kwin_wayland" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == --drm ]]
shift
printf '%s\n' "$DBUS_SESSION_BUS_ADDRESS" > "$JADRO_TEST_DIR/bus"
exec /usr/bin/kwin_wayland --wayland-display "$JADRO_TEST_PARENT_DISPLAY" \
    --socket "$JADRO_TEST_DIR/wayland" --no-lockscreen --no-global-shortcuts "$@"
SH
# Record user-manager calls without touching any service on the host desktop.
cat > "$scratch/bin/systemctl" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$JADRO_TEST_DIR/services"
SH
cat > "$scratch/bin/dbus-update-activation-environment" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == --systemd && -n ${DISPLAY:-} && -n ${WAYLAND_DISPLAY:-} ]]
[[ $XDG_CURRENT_DESKTOP == JadroOS:KDE ]]
shift
exec /usr/bin/dbus-update-activation-environment "$@"
SH
chmod +x "$scratch/bin/"*

if "$repo/platform/session/jadro-session" > "$scratch/guard.log" 2>&1; then
    printf 'Launcher unexpectedly accepted a running desktop.\n' >&2
    exit 1
fi
rg -q 'Log out of the current desktop' "$scratch/guard.log"

PATH="$scratch/bin:$PATH" timeout --kill-after=5s 45s dbus-run-session -- \
    env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u DISPLAY "$repo/platform/session/jadro-session" \
    > "$scratch/session.log" 2>&1 &
launcher=$!
for ((attempt = 0; attempt < 200; attempt++)); do
    rg -q 'Configuration Loaded' "$scratch/session.log" && break
    kill -0 "$launcher" 2>/dev/null || break
    sleep 0.1
done
if ! rg -q 'Configuration Loaded' "$scratch/session.log"; then
    cat -- "$scratch/session.log" >&2
    exit 1
fi

units='plasma-kactivitymanagerd.service plasma-kded6.service plasma-polkit-agent.service plasma-xdg-desktop-portal-kde.service xdg-desktop-portal.service'
rg -Fxq -- "--user start $units" "$scratch/services"
bus=$(<"$scratch/bus")
busctl --address="$bus" --timeout=10s call org.freedesktop.portal.Desktop \
    /org/freedesktop/portal/desktop org.freedesktop.portal.Settings Read \
    ss org.freedesktop.appearance color-scheme
name_owner() {
    busctl --address="$bus" call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus NameHasOwner s "$1"
}
[[ $(name_owner org.freedesktop.impl.portal.desktop.kde) == 'b true' ]]
[[ $(name_owner org.kde.plasmashell) == 'b false' ]]
if [[ -n ${1:-} ]]; then
    "$repo/tools/screenshot-nested.sh" "$scratch" "$1"
fi
WAYLAND_DISPLAY="$scratch/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml"
wait "$launcher"
launcher=
rg -Fxq -- "--user stop $units" "$scratch/services"
rg -q -- '^--user unset-environment ' "$scratch/services"
[[ ! -S $scratch/wayland ]]
printf 'Session guard, KWin/XWayland environment, Quickshell load, portal settings, and logout passed.\n'
