#!/usr/bin/env bash
# Exercise the same fixture on Wayland and XWayland with rule off/on.
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd -- "$here/../../.." && pwd)
out=$(realpath -m -- "$1")
mkdir -p -- "$out"
scratch=$(mktemp -d)
launcher=
client=
cleanup() {
    for pid in "$client" "$launcher"; do
        if [[ -n $pid ]]; then
            kill "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
        fi
    done
    rm -rf -- "$scratch"
}
trap cleanup EXIT
mkdir -- "$scratch/bin" "$scratch/rules"
cp "$here/kwinrulesrc" "$scratch/rules/"
export JADRO_SPIKE_SCRATCH="$scratch"
cat > "$scratch/bin/jadro-spike-display" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$DISPLAY" "$XAUTHORITY" > "$JADRO_SPIKE_SCRATCH/display"
SH
cat > "$scratch/bin/kwin_wayland" <<'SH'
#!/usr/bin/env bash
exec /usr/bin/kwin_wayland --xwayland "$@" jadro-spike-display
SH
chmod +x "$scratch/bin/"*
for rule in default forced; do
    config_dirs=${XDG_CONFIG_DIRS:-/etc/xdg}
    if [[ $rule == forced ]]; then
        config_dirs="$scratch/rules:$config_dirs"
    fi
    env PATH="$scratch/bin:$PATH" XDG_CONFIG_DIRS="$config_dirs" QT_FORCE_STDERR_LOGGING=1 \
        QT_LOGGING_RULES=kwin_scripting=true \
        "$repo/desktop/compositor/decoration/dev/run-nested.sh" > "$out/$rule.log" 2>&1 &
    launcher=$!
    for ((i=0; i<80; i++)); do
        if [[ -s $scratch/display ]] && rg -q 'Configuration Loaded' "$out/$rule.log"; then break; fi
        sleep 0.1
    done
    rg -q 'Configuration Loaded' "$out/$rule.log"
    mapfile -t xserver < "$scratch/display"
    [[ ${xserver[0]} == :* ]]
    session=$(sed -n 's/^Nested session: //p' "$out/$rule.log")
    bus=$(<"$session/bus")
    for backend in wayland xcb; do
        for geometry in native embedded; do
            env DISPLAY="${xserver[0]}" XAUTHORITY="${xserver[1]}" WAYLAND_DISPLAY="$session/wayland" \
                DBUS_SESSION_BUS_ADDRESS="$bus" QT_QPA_PLATFORM="$backend" \
                /usr/lib/qt6/bin/qml --software "$here/FrameProbe.qml" -- "$geometry" > /dev/null 2>&1 &
            client=$!
            sleep 0.7
            "$repo/tools/screenshot-nested.sh" "$session" "$out/$rule-$backend-$geometry.png"
            kill "$client"
            wait "$client" || true
            client=
        done
    done
    WAYLAND_DISPLAY="$session/wayland" quickshell kill --path "$repo/desktop/shell/shell.qml"
    wait "$launcher"
    launcher=
    rm -- "$scratch/display"
done
