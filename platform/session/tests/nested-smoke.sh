#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cleanup_test=
case ${1:-} in
    --test-cleanup|--test-cleanup-missing-stub)
        cleanup_test=$1
        export WAYLAND_DISPLAY=jadro-test-parent XDG_RUNTIME_DIR=${TMPDIR:-/tmp}
        ;;
esac
[[ -n ${WAYLAND_DISPLAY:-} && -d ${XDG_RUNTIME_DIR:-} ]] ||
    { printf 'Run from the dev VM Wayland desktop.\n' >&2; exit 1; }
parent_display=$WAYLAND_DISPLAY
if [[ $parent_display != /* ]]; then
    parent_display="$XDG_RUNTIME_DIR/$parent_display"
fi
scratch=$(mktemp -d -- "$XDG_RUNTIME_DIR/jadro.XXXXXXXX")
launcher=
bus_pid=
check_cleanup=
client=
second_client=
cleanup() {
    local status=$?
    trap '' HUP INT TERM
    if [[ -n $second_client ]]; then
        kill "$second_client" 2>/dev/null || true
        wait "$second_client" 2>/dev/null || true
    fi
    if [[ -n $client ]]; then
        kill "$client" 2>/dev/null || true
        wait "$client" 2>/dev/null || true
    fi
    if [[ -n $launcher ]]; then
        kill -TERM "$launcher" 2>/dev/null || true
        wait "$launcher" 2>/dev/null || true
    fi
    if [[ -n $bus_pid ]]; then
        kill "$bus_pid" 2>/dev/null || true
        wait "$bus_pid" 2>/dev/null || true
    fi
    if [[ -n $check_cleanup ]]; then
        if [[ $status == 42 ]] && verify_test_cleanup; then
            status=0
        else
            cat -- "$scratch/session.log" >&2
            status=1
        fi
    fi
    # The document portal can briefly keep its private FUSE mount after D-Bus exits.
    for ((attempt = 0; attempt < 50; attempt++)); do
        if ! mountpoint -q -- "$scratch/runtime/doc" &&
            rm -rf --one-file-system -- "$scratch" 2>/dev/null; then
            exit "$status"
        fi
        sleep 0.1
    done
    printf 'Could not clean up the private smoke-test directory: %s\n' "$scratch" >&2
    exit 1
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir -- "$scratch/bin" "$scratch/config" "$scratch/state"
mkdir -m 700 -- "$scratch/runtime"
# A private runtime directory also hides the host's systemd private socket.
export XDG_RUNTIME_DIR="$scratch/runtime"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
export JADRO_TEST_DIR="$scratch" JADRO_TEST_PARENT_DISPLAY="$parent_display"
export JADRO_TEST_CLEANUP="$cleanup_test"
export JADRO_TEST_DESIGN_IMPORT="$repo/desktop/design-system/qml"
export XDG_CONFIG_HOME="$scratch/config" XDG_STATE_HOME="$scratch/state" XDG_DATA_HOME="$scratch/data"
printf 'Plasma profile sentinel\n' > "$XDG_CONFIG_HOME/kwinrc"
printf 'Plasma shortcut sentinel\n' > "$XDG_CONFIG_HOME/kglobalshortcutsrc"
stock_hashes=$(sha256sum -- "$XDG_CONFIG_HOME/"{kwinrc,kglobalshortcutsrc})
mkdir -- "$XDG_CONFIG_HOME/jadroos"
kwriteconfig6 --file "$XDG_CONFIG_HOME/jadroos/kdeglobals" --group KDE --key AnimationDurationFactor 0.5
custom_minimize=${JADRO_TEST_CUSTOM_MINIMIZE:-0}
if [[ $custom_minimize == 1 ]]; then
    custom_kwinrc="$XDG_CONFIG_HOME/jadroos/kwinrc"
    cp -- "$repo/platform/session/defaults/kwinrc" "$custom_kwinrc"
    kwriteconfig6 --file "$custom_kwinrc" --group JadroOS --key ManageMinimizeEffect false
    kwriteconfig6 --file "$custom_kwinrc" --group Plugins --key magiclampEnabled false
    kwriteconfig6 --file "$custom_kwinrc" --group Plugins --key squashEnabled true
    kwriteconfig6 --file "$custom_kwinrc" --group Effect-magiclamp --key AnimationDuration 725
fi
if [[ ${JADRO_TEST_LOGIND_FALLBACK:-0} == 1 ]]; then
    if [[ ! -f $XDG_CONFIG_HOME/jadroos/kwinrc ]]; then
        cp -- "$repo/platform/session/defaults/kwinrc" "$XDG_CONFIG_HOME/jadroos/kwinrc"
    fi
    kwriteconfig6 --file "$XDG_CONFIG_HOME/jadroos/kwinrc" --group JadroOS --key SessionControl logind
    export XDG_SESSION_ID=jadro-test-invalid-session
fi
if [[ -n ${JADRO_DECORATION_BUILD:-} ]]; then
    cmake --install "$JADRO_DECORATION_BUILD" --prefix "$XDG_DATA_HOME/jadroos"
fi

cat > "$scratch/bin/kwin_wayland" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == --drm ]]
shift
[[ $XDG_CONFIG_HOME == "$JADRO_TEST_DIR/config/jadroos" ]]
data_dir=${XDG_DATA_DIRS%%:*}
[[ $data_dir == "$XDG_RUNTIME_DIR"/jadro-data.* ]]
[[ -L $data_dir/kwin/effects/org.jadroos.minimize && -L $data_dir/kwin/effects/org.jadroos.missioncontrol ]]
[[ ${QML_IMPORT_PATH%%:*} == "$JADRO_TEST_DESIGN_IMPORT" ]]
[[ -r $data_dir/color-schemes/JadroOSLight.colors && -r $data_dir/color-schemes/JadroOSDark.colors ]]
printf '%s\n' "$data_dir" > "$JADRO_TEST_DIR/data-dir"
printf '%s\n' "$DBUS_SESSION_BUS_ADDRESS" > "$JADRO_TEST_DIR/bus"
if [[ -n $JADRO_TEST_CLEANUP ]]; then
    export WAYLAND_DISPLAY=jadro-test-child DISPLAY=:99
    exec jadro-session --desktop
fi
exec /usr/bin/kwin_wayland --wayland-display "$JADRO_TEST_PARENT_DISPLAY" \
    --socket "$JADRO_TEST_DIR/wayland" --no-lockscreen "$@"
SH
# Record user-manager calls without touching any service on the host desktop.
cat > "$scratch/bin/systemctl" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$JADRO_TEST_DIR/services"
[[ $2 != is-active ]] || exit 1
if [[ -n $JADRO_TEST_CLEANUP && $2 == stop ]]; then
    sleep 0.2
    touch -- "$JADRO_TEST_DIR/service-stop-complete"
fi
SH
cat > "$scratch/bin/dbus-update-activation-environment" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == --systemd && -n ${DISPLAY:-} && -n ${WAYLAND_DISPLAY:-} ]]
[[ $XDG_CURRENT_DESKTOP == JadroOS:KDE ]]
if [[ -n $JADRO_TEST_CLEANUP ]]; then
    touch -- "$JADRO_TEST_DIR/activation-published"
    exit 0
fi
shift
exec /usr/bin/dbus-update-activation-environment "$@"
SH
test_path="$scratch/bin:$PATH"
if [[ -n $cleanup_test ]]; then
    mkdir -- "$scratch/canary"
    cat > "$scratch/canary/systemctl" <<'SH'
#!/usr/bin/env bash
touch -- "$JADRO_TEST_DIR/unexpected-path-fallback"
exit 99
SH
    chmod +x "$scratch/canary/systemctl"
    test_path="$scratch/bin:$scratch/canary:$PATH"
    cat > "$scratch/bin/quickshell" <<'SH'
#!/usr/bin/env bash
if [[ $1 == ipc ]]; then
    exit 0
fi
exec sleep 120
SH
fi
chmod +x "$scratch/bin/"*

verify_test_cleanup() {
    [[ ! -e $scratch/unexpected-path-fallback ]] || return 1
    [[ -s $scratch/data-dir && ! -e $(<"$scratch/data-dir") ]] || return 1
    if [[ $cleanup_test == --test-cleanup-missing-stub ]]; then
        rg -q 'Could not confirm that all JadroOS services stopped' "$scratch/session.log" || return 1
        rg -q 'Could not clear the startup activation variables' "$scratch/session.log" || return 1
    else
        [[ -f $scratch/service-stop-complete ]] || return 1
        rg -q '^--user unset-environment ' "$scratch/services" || return 1
    fi
    printf 'Verified nested cleanup: %s\n' "$cleanup_test"
}

if "$repo/platform/session/jadro-session" > "$scratch/guard.log" 2>&1; then
    printf 'Launcher unexpectedly accepted a running desktop.\n' >&2
    exit 1
fi
rg -q 'Log out of the current desktop' "$scratch/guard.log"

if [[ -z $cleanup_test && -n ${4:-} ]]; then
    export QML_IMPORT_TRACE=1
fi
dbus-daemon --session --nofork --address="$DBUS_SESSION_BUS_ADDRESS" > "$scratch/dbus.log" 2>&1 &
bus_pid=$!
for ((attempt = 0; attempt < 50; attempt++)); do
    [[ ! -S $XDG_RUNTIME_DIR/bus ]] || break
    kill -0 "$bus_pid" 2>/dev/null || break
    sleep 0.02
done
if [[ ! -S $XDG_RUNTIME_DIR/bus ]]; then
    cat -- "$scratch/dbus.log" >&2
    exit 1
fi

# Own the launcher PID so wait includes its EXIT trap.
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES=kwin_scripting=true PATH="$test_path" \
    env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET -u DISPLAY "$repo/platform/session/jadro-session" \
    > "$scratch/session.log" 2>&1 &
launcher=$!
ready='Configuration Loaded'
[[ -z $cleanup_test ]] || ready='Desktop ready'
for ((attempt = 0; attempt < 200; attempt++)); do
    rg -q "$ready" "$scratch/session.log" && break
    kill -0 "$launcher" 2>/dev/null || break
    sleep 0.1
done
if ! rg -q "$ready" "$scratch/session.log"; then
    cat -- "$scratch/session.log" >&2
    exit 1
fi

if [[ -n $cleanup_test ]]; then
    [[ -e $scratch/activation-published ]]
    if [[ $cleanup_test == --test-cleanup-missing-stub ]]; then
        rm -- "$scratch/bin/systemctl"
    fi
    check_cleanup=1
    exit 42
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
profile="$XDG_CONFIG_HOME/jadroos"
[[ -f $profile/kwinrc && -f $profile/kglobalshortcutsrc ]]
export DBUS_SESSION_BUS_ADDRESS="$bus" WAYLAND_DISPLAY="$scratch/wayland"

effect_loaded() {
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded "$1"
}
[[ $(effect_loaded org.jadroos.missioncontrol) == true ]]
[[ $(effect_loaded overview) == false ]]
expect_effect() {
    local selected=$1 effect
    for effect in magiclamp org.jadroos.minimize squash; do
        if [[ $effect == "$selected" ]]; then
            [[ $(effect_loaded "$effect") == true ]] || return 1
        else
            [[ $(effect_loaded "$effect") == false ]] || return 1
        fi
    done
}

appearance() {
    quickshell --path "$repo/desktop/shell/shell.qml" ipc call appearance "$@"
}
config_value() {
    kreadconfig6 --file "$profile/kwinrc" --group "$1" --key "$2" --default unset
}
[[ $(quickshell --path "$repo/desktop/shell/shell.qml" ipc call session state) == *'"adapter":"exit"'* ]]
if [[ ${JADRO_TEST_LOGIND_FALLBACK:-0} == 1 ]]; then
    rg -q 'logind controls unavailable' "$XDG_STATE_HOME/jadroos/session-startup.log"
fi
kde_value() {
    kreadconfig6 --file "$profile/kdeglobals" --group "$1" --key "$2" --default unset
}
for mode in light dark; do
    appearance set "$mode" >/dev/null
    expected="JadroOS${mode^}"
    for ((attempt = 0; attempt < 50; attempt++)); do
        [[ $(kde_value General ColorScheme) != "$expected" ]] || break
        sleep 0.1
    done
    [[ $(kde_value General ColorScheme) == "$expected" ]]
done
printf 'Both production token color schemes applied through the shell.\n'
if [[ $custom_minimize == 1 ]]; then
    expect_effect squash
    appearance reduceMotion true >/dev/null
    for ((attempt = 0; attempt < 30; attempt++)); do
        [[ $(appearance compositorReduceMotion) == true ]] && break
        sleep 0.1
    done
    [[ $(appearance compositorReduceMotion) == true ]]
    [[ $(config_value Effect-org.jadroos.missioncontrol ReduceMotion) == true ]]
    [[ $(appearance minimizeEffect) == '' ]]
    expect_effect squash
    [[ $(config_value Plugins squashEnabled) == true ]]
    [[ $(config_value Effect-magiclamp AnimationDuration) == 725 ]]
    [[ $(config_value Effect-org.jadroos.minimize ReduceMotion) == unset ]]
    printf 'Explicit Squash selection and custom timing survived the shell appearance change.\n'
else
    for ((attempt = 0; attempt < 60; attempt++)); do
        [[ $(appearance minimizeEffect) != magiclamp ]] || break
        sleep 0.1
    done
    [[ $(appearance minimizeEffect) == magiclamp ]]
    expect_effect magiclamp
    for ((attempt = 0; attempt < 50; attempt++)); do
        [[ $(config_value Effect-magiclamp AnimationDuration) != 200 ]] || break
        sleep 0.1
    done
    [[ $(config_value Effect-magiclamp AnimationDuration) == 200 ]]
    for reduced in true false; do
        selected=magiclamp
        other=org.jadroos.minimize
        if [[ $reduced == true ]]; then
            selected=org.jadroos.minimize
            other=magiclamp
        fi
        appearance reduceMotion "$reduced" >/dev/null
        for ((attempt = 0; attempt < 60; attempt++)); do
            [[ $(appearance compositorReduceMotion) != "$reduced" ]] || break
            sleep 0.1
        done
        [[ $(appearance compositorReduceMotion) == "$reduced" ]]
        [[ $(config_value Effect-org.jadroos.minimize ReduceMotion) == "$reduced" ]]
        [[ $(config_value Effect-org.jadroos.missioncontrol ReduceMotion) == "$reduced" ]]
        if [[ $reduced == true ]]; then
            [[ $(kde_value KDE AnimationDurationFactor) == 0 ]]
            [[ $(config_value JadroOS SavedAnimationDurationFactor) == 0.5 ]]
        else
            [[ $(kde_value KDE AnimationDurationFactor) == 0.5 ]]
        fi
        [[ $(config_value Plugins "${selected}Enabled") == true ]]
        [[ $(config_value Plugins "${other}Enabled") == false ]]
        [[ $(config_value Plugins squashEnabled) == false ]]
        expect_effect "$selected"
    done
    for ((attempt = 0; attempt < 50; attempt++)); do
        [[ $(config_value Effect-magiclamp AnimationDuration) != 200 ]] || break
        sleep 0.1
    done
    [[ $(config_value Effect-magiclamp AnimationDuration) == 200 ]]
    printf 'Magic Lamp uses the configured animation speed and restores it after Reduce Motion.\n'
fi
desktop_property() {
    qdbus6 org.kde.KWin /VirtualDesktopManager "org.kde.KWin.VirtualDesktopManager.$1"
}
[[ $(desktop_property count) == 4 && $(desktop_property rows) == 1 ]]
support=$(qdbus6 org.kde.KWin /KWin org.kde.KWin.supportInformation)
printf '%s\n' "$support" | rg -i '^Plugin:|focusPolicy:|placement:|Compositing is'
[[ $support == *"focusPolicy: ClickToFocus"* && $support == *"placement: 4"* ]]
[[ $support == *"Compositing is active"* ]]
if [[ -n ${JADRO_DECORATION_BUILD:-} ]]; then
    XDG_CONFIG_HOME="$profile" QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde \
        /usr/lib/qt6/bin/qml --software "$repo/desktop/compositor/decoration/dev/TestWindow.qml" \
        -- 'JadroOS session defaults' 490x290 > "$scratch/window.log" 2>&1 &
    client=$!
    [[ $support == *"Plugin: org.jadroos.decoration"* ]]
    busctl --address="$bus" --json=short call org.kde.kglobalaccel /component/org_kde_krunner_desktop \
        org.kde.kglobalaccel.Component allShortcutInfos > "$scratch/krunner.json"
    busctl --address="$bus" --json=short call org.kde.kglobalaccel /component/kwin \
        org.kde.kglobalaccel.Component allShortcutInfos > "$scratch/shortcuts.json"
    python3 - "$scratch/shortcuts.json" "$scratch/krunner.json" <<'PYSHORTCUTS'
import json
import sys

with open(sys.argv[1]) as stream:
    data = json.load(stream)
bindings = {row[0]: row[6] for row in data["data"][0]}
# Qt::KeyboardModifier and Qt::Key values from KGlobalAccel's D-Bus response.
shift, ctrl, alt, meta = 0x02000000, 0x04000000, 0x08000000, 0x10000000
tab, f3, f4, page_up, page_down = 0x01000001, 0x01000032, 0x01000033, 0x01000016, 0x01000017
expected = {
    "Walk Through Windows": alt | tab,
    "Walk Through Windows (Reverse)": alt | shift | tab,
    "Window Close": alt | f4,
    "Window Maximize": meta | page_up,
    "Window Minimize": meta | page_down,
    "Window Operations Menu": alt | f3,
    "JadroOS Mission Control": ctrl | 0x01000013,
    **{f"Switch to Desktop {n}": ctrl | (0x0100002F + n) for n in range(1, 5)},
    **{f"Window to Desktop {n}": ctrl | shift | (0x0100002F + n) for n in range(1, 5)},
}
for action, key in expected.items():
    assert bindings.get(action) == [key], (action, bindings.get(action))
assert not bindings.get("Overview")
assert all((alt | 0x20) not in keys for keys in bindings.values())
with open(sys.argv[2]) as stream:
    runner = {row[0]: row[6] for row in json.load(stream)["data"][0]}
assert runner["_launch"] == [alt | 0x01000031], runner
print("KWin registered all fifteen expected shortcuts. KRunner retains Alt+F2 and releases Alt+Space.")
PYSHORTCUTS
    sleep 0.5
    [[ $(quickshell --path "$repo/desktop/shell/shell.qml" ipc call appearance set light) == 'light (light)' ]]
else
    [[ $support == *"Plugin: org.kde.breeze"* ]]
fi
if [[ -n ${1:-} ]]; then
    "$repo/tools/screenshot-nested.sh" "$scratch" "$1"
fi
if [[ -n ${2:-} ]]; then
    [[ -n ${JADRO_DECORATION_BUILD:-} ]]
    [[ $(quickshell --path "$repo/desktop/shell/shell.qml" ipc call appearance set dark) == 'dark (dark)' ]]
    sleep 0.5
    "$repo/tools/screenshot-nested.sh" "$scratch" "$2"
    rg -l '"mode"\s*:\s*"dark"' "$XDG_STATE_HOME"
fi
if [[ -n ${JADRO_DECORATION_BUILD:-} ]]; then
    shortcut() {
        qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "$1"
    }
    first=$(desktop_property current)
    shortcut "Window to Desktop 3"
    shortcut "Switch to Desktop 3"
    third=$(desktop_property current)
    [[ $first != "$third" ]]
    cat > "$scratch/workspace-check.js" <<'JSWORKSPACE'
const window = workspace.windowList().find(window => window.caption === "JadroOS session defaults");
assertTrue(!!window && window.desktops.length === 1);
assertEquals(workspace.currentDesktop.id, window.desktops[0].id);
print("JADRO WORKSPACE PASS");
JSWORKSPACE
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
        "$scratch/workspace-check.js" jadro-workspace-test >/dev/null
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
    for ((attempt = 0; attempt < 30; attempt++)); do
        rg -q 'JADRO WORKSPACE PASS' "$scratch/session.log" && break
        sleep 0.1
    done
    if ! rg -q 'JADRO WORKSPACE PASS' "$scratch/session.log"; then
        cat -- "$scratch/session.log" >&2
        exit 1
    fi
    shortcut "Switch to Desktop 1"
    [[ $(desktop_property current) == "$first" ]]
    active_effects() {
        qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.activeEffects
    }
    for ((attempt = 0; attempt < 30; attempt++)); do
        active_effects | rg -qx slide || break
        sleep 0.1
    done
    shortcut "JadroOS Mission Control"
    for ((attempt = 0; attempt < 30; attempt++)); do
        active_effects | rg -qx org.jadroos.missioncontrol && break
        sleep 0.1
    done
    active_effects | rg -qx org.jadroos.missioncontrol
    if [[ -n ${3:-} ]]; then
        "$repo/tools/screenshot-nested.sh" "$scratch" "$3"
    fi
    shortcut "JadroOS Mission Control"
    for ((attempt = 0; attempt < 30; attempt++)); do
        active_effects | rg -qx org.jadroos.missioncontrol || break
        sleep 0.1
    done
    if active_effects | rg -qx org.jadroos.missioncontrol; then
        printf 'Mission Control did not close.\n' >&2
        exit 1
    fi
    printf 'Four workspaces in one row, switching, moving a window, and opening Mission Control passed.\n'
fi
if [[ -n ${4:-} ]]; then
    inject="${JADRO_DECORATION_BUILD:?Build the decoration and dev input driver first}/jadro-fake-input"
    shortcut "Switch to Desktop 3"
    /usr/lib/qt6/bin/qml --software "$repo/desktop/compositor/decoration/dev/TestWindow.qml" \
        -- 'JadroOS second window' 390x240 > "$scratch/second-window.log" 2>&1 &
    second_client=$!
    sleep 1
    "$inject" move 980 740 keydown alt sleep 150 key tab sleep 1200 keyup alt sleep 300 &
    input=$!
    sleep 0.8
    "$repo/tools/screenshot-nested.sh" "$scratch" "$4"
    wait "$input"
    if ! rg -q 'org\.jadroos\.switcher/contents/ui/|SwitcherView\.qml' "$scratch/session.log"; then
        rg -i 'switcher|tabbox|error' "$scratch/session.log" | tail -30 >&2
        exit 1
    fi

    cat > "$scratch/outline-check.js" <<'JSOUTLINE'
const window = workspace.windowList().find(window => window.caption === "JadroOS second window");
window.frameGeometry = {x: 420, y: 220, width: 390, height: 268};
workspace.activeWindow = window;
JSOUTLINE
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
        "$scratch/outline-check.js" jadro-outline-test >/dev/null
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
    sleep 0.4
    "$inject" move 580 234 press sleep 150 move 680 280 sleep 150 move 1023 380 \
        sleep 1200 release sleep 300 &
    input=$!
    sleep 0.8
    if [[ -n ${5:-} ]]; then
        "$repo/tools/screenshot-nested.sh" "$scratch" "$5"
    fi
    wait "$input"
    if ! rg -q '/(compositor/outline|kwin/outline/jadroos)/outline\.qml' "$scratch/session.log"; then
        rg -i 'outline|error' "$scratch/session.log" | tail -30 >&2
        exit 1
    fi
    if rg -i '(SwitcherView|outline|org.jadroos.switcher).*(:[0-9]+:[0-9]+:|is not installed|failed to load|TypeError)' "$scratch/session.log"; then
        exit 1
    fi
    printf 'JadroOS session loaded its switcher and outline QML without reported errors.\n'
fi

quickshell --path "$repo/desktop/shell/shell.qml" ipc call session request logout >/dev/null
[[ $(quickshell --path "$repo/desktop/shell/shell.qml" ipc call session state) == *'"phase":"confirming"'* ]]
quickshell --path "$repo/desktop/shell/shell.qml" ipc call session confirm >/dev/null
timeout 45s tail --pid="$launcher" -f /dev/null
wait "$launcher"
launcher=
rg -Fxq -- "--user stop $units" "$scratch/services"
rg -q -- '^--user unset-environment ' "$scratch/services"
[[ ! -S $scratch/wayland && ! -e $(<"$scratch/data-dir") ]]
[[ $(sha256sum -- "$XDG_CONFIG_HOME/"{kwinrc,kglobalshortcutsrc}) == "$stock_hashes" ]]
printf 'Session guard, KWin/XWayland environment, Quickshell load, portal settings, and logout passed.\n'
