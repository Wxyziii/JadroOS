# T0.5 window-list probe

Run from the repository root in the Arch Plasma Wayland dev VM. Installations
with `kwin`, `quickshell`, `plasma-workspace`, `qt6-declarative`,
`qt6-wayland`, `wayland-utils`, and `qt6-tools` provide the tools below.
Spectacle is needed to capture the two outputs. The spike recorded a
[2048 × 768 capture of both test windows](two-outputs.png).

Use a temporary wrapper to add a second output to the T0.4 launcher.

```bash
mkdir -p out/t0.5/bin
cat > out/t0.5/bin/kwin_wayland <<'SH'
#!/usr/bin/env bash
exec /usr/bin/kwin_wayland "$@" --output-count 2
SH
chmod +x out/t0.5/bin/kwin_wayland
PATH="$PWD/out/t0.5/bin:$PATH" tools/dev-nested.sh tools/spikes/window-list/probe.qml
```

Once the probe reports `Configuration Loaded`, run these commands in a second
terminal from the repository root. Set `session` to the directory printed by
the launcher. Both the Wayland socket and D-Bus address below belong to the
nested session.

```bash
session=/run/user/1000/jadro.REPLACE_ME
fixture="$PWD/tools/spikes/window-list"
export WAYLAND_DISPLAY="$session/wayland" QT_QPA_PLATFORM=wayland
export DBUS_SESSION_BUS_ADDRESS="$(cat "$session/bus")"
spike() { quickshell --path "$fixture/probe.qml" ipc call spike "$@"; }

wayland-info | rg 'plasma_window_management|foreign_toplevel|wl_output'
spike snapshot
/usr/lib/qt6/bin/qml --software "$fixture/client.qml" -- Alpha &
# Wait for Alpha to appear before starting Beta.
/usr/lib/qt6/bin/qml --software "$fixture/client.qml" -- Beta &
# Wait for both windows to appear before loading the placement fixture.
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \
    "$fixture/move-beta.js" jadro-spike-move-beta
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
spike filter 0
spike snapshot
spike filter 1
spike snapshot
tools/screenshot-nested.sh "$session" out/t0.5/two-outputs.png
```

The filtered lists should contain Alpha and Beta respectively. The unfiltered
model should contain both windows, while `quickshellToplevels` should be zero.
Run the following one request at a time and allow KWin to update the model
before taking each snapshot.

```bash
spike request activate Alpha
spike snapshot
spike request minimize Alpha
spike snapshot
spike request activate Alpha
spike snapshot
spike request close Alpha
spike snapshot
spike request activate Alpha
spike request close Beta
spike snapshot
quickshell kill --path "$fixture/probe.qml"
```

Activation puts Alpha first. Minimizing it sets its minimized flag and clears
its active state. Activation restores it. Closing removes its row, and a
subsequent request for Alpha returns `window missing`. Closing Beta leaves the
model empty. The test addresses windows by their fixture titles. Production
requests should use a current model index.
