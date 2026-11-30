#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../../../.." && pwd)
fixture="$repo/desktop/compositor/decoration/dev/TestWindow.qml"
package="$repo/desktop/compositor/scripts/snap"
build=${JADRO_DECORATION_BUILD:-"$repo/build/decoration"}
inject="$build/jadro-fake-input"
[[ -n ${WAYLAND_DISPLAY:-} && -x $inject ]] ||
    { printf 'Run in the Wayland dev VM after building the decoration and its pointer driver.\n' >&2; exit 1; }

scratch=$(mktemp -d)
launcher=
clients=()
cleanup() {
    for pid in "${clients[@]}"; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    rm -rf -- "$scratch"
}
trap cleanup EXIT
mkdir -- "$scratch/bin" "$scratch/data" "$scratch/state"

# The ordinary nested tool turns off global shortcuts. Enable them only in
# this private session so KWin registers the real action IDs and bindings.
cat > "$scratch/bin/kwin_wayland" <<'SH'
#!/usr/bin/env bash
args=()
for arg in "$@"; do
    [[ $arg == --no-global-shortcuts ]] || args+=("$arg")
done
exec /usr/bin/kwin_wayland "${args[@]}"
SH
chmod +x "$scratch/bin/kwin_wayland"
export XDG_DATA_HOME="$scratch/data" XDG_STATE_HOME="$scratch/state"
XDG_CONFIG_DIRS=/etc/xdg kpackagetool6 --type KWin/Script --install "$package"

log="$scratch/nested.log"
env PATH="$scratch/bin:$PATH" QT_PLUGIN_PATH="$build/plugins" \
    XDG_CONFIG_DIRS="$repo/platform/session/defaults:/etc/xdg" \
    QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES='kwin_scripting=true' \
    timeout --kill-after=5s 60s "$repo/tools/dev-nested.sh" > "$log" 2>&1 &
launcher=$!
for ((attempt = 0; attempt < 150; attempt++)); do
    rg -q 'Configuration Loaded' "$log" && break
    kill -0 "$launcher" 2>/dev/null || break
    sleep 0.1
done
if ! rg -q 'Configuration Loaded' "$log"; then
    cat -- "$log" >&2
    exit 1
fi

session=$(sed -n 's/^Nested session: //p' "$log")
export WAYLAND_DISPLAY="$session/wayland" DBUS_SESSION_BUS_ADDRESS="$(cat "$session/bus")"
export XDG_CONFIG_HOME="$session/config" QT_QPA_PLATFORM=wayland
busctl --address="$DBUS_SESSION_BUS_ADDRESS" --json=short call org.kde.kglobalaccel \
    /component/kwin org.kde.kglobalaccel.Component allShortcutInfos > "$scratch/shortcuts.json"
python3 - "$scratch/shortcuts.json" <<'PYKEYS'
import json
import sys

with open(sys.argv[1]) as stream:
    rows = json.load(stream)["data"][0]
bindings = {row[0].removeprefix("jadro-snap-"): row[6]
            for row in rows if row[0].startswith("jadro-snap-")}
names = ("top-left", "top-right", "bottom-left", "bottom-right",
         "left-third", "center-third", "right-third", "save", "restore")
expected = {name: [0x18000000 | ord(key)] for name, key in zip(names, "1234567SR", strict=True)}
assert bindings == expected, bindings
print("KWin registered all nine snap shortcuts with the expected key bindings.")
PYKEYS

kwin_bus() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$1" "${@:2}"; }
shortcut() {
    qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "jadro-snap-$1"
    sleep 0.35
}
probe() {
    printf 'const alpha = workspace.windowList().find(w => w.caption === "Alpha");\n' > "$scratch/probe.js"
    printf 'const beta = workspace.windowList().find(w => w.caption === "Beta");\n' >> "$scratch/probe.js"
    printf '%s\n' "$1" >> "$scratch/probe.js"
    local before
    before=$(wc -l < "$log")
    kwin_bus loadScript "$scratch/probe.js" jadro-snap-probe >/dev/null
    kwin_bus start
    sleep 0.25
    kwin_bus unloadScript jadro-snap-probe >/dev/null
    tail -n "+$((before + 1))" "$log" > "$scratch/probe.log"
    if ! rg -Fq 'JADRO SNAP PASS' "$scratch/probe.log"; then
        cat -- "$scratch/probe.log" >&2
        exit 1
    fi
}
open_client() {
    local title=$1
    shift
    /usr/lib/qt6/bin/qml --software "$fixture" -- "$title" 380x230 "$@" > "$scratch/$title.log" 2>&1 &
    clients+=("$!")
    sleep 0.45
}

open_client Alpha
open_client Beta
probe 'assertTrue(!!alpha && !!beta); workspace.activeWindow = alpha; print("JADRO SNAP PASS");'
shortcut top-left
probe '
const a = workspace.clientArea(KWin.MaximizeArea, alpha);
assertEquals(a.x, alpha.frameGeometry.x);
assertEquals(a.y, alpha.frameGeometry.y);
assertEquals(Math.round(a.width / 2), alpha.frameGeometry.width);
assertEquals(Math.round(a.height / 2), alpha.frameGeometry.height);
beta.frameGeometry = {x: 500, y: 210, width: 380, height: 230};
workspace.activeWindow = beta;
print("JADRO SNAP PASS");'

shortcut right-third
probe '
const a = workspace.clientArea(KWin.MaximizeArea, beta);
assertEquals(Math.round(a.x + 2 * a.width / 3), beta.frameGeometry.x);
assertEquals(a.height, beta.frameGeometry.height);
beta.frameGeometry = {x: 500, y: 210, width: 380, height: 230};
print("JADRO SNAP PASS");'

"$inject" move 675 224 sleep 150 press sleep 150 move 730 265 sleep 150 \
    move 1023 380 sleep 450 release sleep 450
probe 'assertTrue(!!beta.tile, "Native edge drag should apply a tile"); print("JADRO SNAP PASS");'
shortcut save

probe '
beta.tile = null;
alpha.frameGeometry = {x: 340, y: 220, width: 380, height: 230};
beta.frameGeometry = {x: 100, y: 80, width: 380, height: 230};
alpha.minimized = true;
beta.minimized = true;
print("JADRO SNAP PASS");'
shortcut restore
probe '
const a = workspace.clientArea(KWin.MaximizeArea, alpha);
assertFalse(alpha.minimized || beta.minimized);
assertEquals(a.x, alpha.frameGeometry.x);
assertEquals(Math.round(a.width / 2), alpha.frameGeometry.width);
assertEquals(a.x + Math.round(a.width / 2), beta.frameGeometry.x);
assertEquals(a.y, beta.frameGeometry.y);
assertEquals(Math.floor(a.width / 2), beta.frameGeometry.width);
assertEquals(a.height, beta.frameGeometry.height);
assertTrue(beta.active);
print("JADRO SNAP PASS");'
if [[ -n ${1:-} ]]; then
    "$repo/tools/screenshot-nested.sh" "$session" "$1"
fi

kill "${clients[1]}"
wait "${clients[1]}" || true
unset 'clients[1]'
probe 'assertFalse(!!beta); alpha.minimized = true; print("JADRO SNAP PASS");'
shortcut restore
probe 'assertFalse(alpha.minimized); assertTrue(alpha.active); print("JADRO SNAP PASS");'

open_client Beta fixed
probe 'assertFalse(beta.resizeable); beta.frameGeometry = {x: 351, y: 200, width: 380, height: 258}; workspace.activeWindow = beta; print("JADRO SNAP PASS");'
shortcut right-third
probe 'assertEquals(351, beta.frameGeometry.x); assertEquals(200, beta.frameGeometry.y); print("JADRO SNAP PASS");'
quickshell kill --path "$repo/desktop/shell/shell.qml"
wait "$launcher"
launcher=
printf 'Quarter and third layouts, native edge drag, group restore, closed-member handling, and fixed-size exclusion passed.\n'
