#!/usr/bin/env bash
set -euo pipefail

tools_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
session=
launcher=
cleanup() {
    if [[ -n $launcher ]]; then
        # timeout forwards the signal to the launcher and its child processes.
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    rm -rf -- "$scratch"
}
trap cleanup EXIT

cp -- "$tools_dir/tests/nested-smoke.qml" "$scratch/smoke.qml"
timeout --kill-after=5s 30s "$tools_dir/dev-nested.sh" "$scratch/smoke.qml" > "$scratch/session.log" 2>&1 &
launcher=$!
for ((attempt = 0; attempt < 150; attempt++)); do
    if rg -q 'Configuration Loaded' "$scratch/session.log"; then
        break
    fi
    kill -0 "$launcher" 2>/dev/null || break
    sleep 0.1
done
if ! rg -q 'Configuration Loaded' "$scratch/session.log"; then
    cat -- "$scratch/session.log" >&2
    exit 1
fi

session=$(sed -n 's/^Nested session: //p' "$scratch/session.log")
"$tools_dir/screenshot-nested.sh" "$session" "$scratch/nested.png"
[[ -s $scratch/nested.png ]]
WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$scratch/smoke.qml"
wait "$launcher"
launcher=
[[ ! -e $session ]]
if "$tools_dir/screenshot-nested.sh" "$session" "$scratch/stale.png"; then
    printf 'Capture unexpectedly succeeded after session exit.\n' >&2
    exit 1
fi
[[ ! -e $scratch/stale.png ]]

printf 'invalid qml\n' > "$scratch/bad.qml"
status=0
timeout --kill-after=5s 15s "$tools_dir/dev-nested.sh" "$scratch/bad.qml" > "$scratch/bad.log" 2>&1 || status=$?
if (( status == 0 || status == 124 || status == 137 )) || ! rg -q 'Syntax error' "$scratch/bad.log"; then
    cat -- "$scratch/bad.log" >&2
    exit 1
fi
bad_session=$(sed -n 's/^Nested session: //p' "$scratch/bad.log")
[[ -n $bad_session && ! -e $bad_session ]]
printf 'Nested launch, PNG capture, exit cleanup, stale capture, and QML failure passed.\n'
