#!/usr/bin/env bash
set -euo pipefail

session=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -- "$scratch/bin" "$scratch/runtime"
export PATH="$scratch/bin:$PATH"
export XDG_CONFIG_HOME="$scratch/config" XDG_STATE_HOME="$scratch/state"
export XDG_RUNTIME_DIR="$scratch/runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$scratch/unused"
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY
cat > "$scratch/bin/busctl" <<'SH'
#!/usr/bin/env bash
printf 'b false\n'
SH
cat > "$scratch/bin/kwin_wayland" <<'SH'
#!/usr/bin/env bash
if [[ ${JADRO_TEST_HANG:-} ]]; then
    exec /usr/bin/sleep 90
fi
exit 17
SH
# Compress the watchdog's sleeps without changing its process and signal path.
cat > "$scratch/bin/sleep" <<'SH'
#!/usr/bin/env bash
exec /usr/bin/sleep 0.01
SH
chmod +x "$scratch/bin/"*
log="$XDG_STATE_HOME/jadroos/session-startup.log"
expect_failure() {
    local diagnostic=$1 status=0
    shift
    timeout --kill-after=2s 15s "$@" > "$scratch/launcher.log" 2>&1 || status=$?
    [[ $status == 1 ]] || { cat "$scratch/launcher.log" >&2; return 1; }
    grep -Fq -- "$diagnostic" "$log"
    [[ -z $(find "$XDG_RUNTIME_DIR" -name 'jadro-data.*' -print -quit) ]]
}
expect_failure 'KWin exited before the desktop was ready (status 17)' "$session/jadro-session"
expect_failure 'KWin and the shell did not become ready within 45 seconds' env JADRO_TEST_HANG=1 "$session/jadro-session"
printf 'Early KWin exit and startup watchdog produced persistent diagnostics and cleaned staging files.\n'
