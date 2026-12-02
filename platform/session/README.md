# JadroOS Wayland session

The JadroOS login entry starts KWin with Wayland and XWayland. After KWin
provides the client display environment, the launcher updates D-Bus and systemd
user activation, starts the KDE daemon, activity manager, PolicyKit agent and
XDG portals, then runs Quickshell. The launcher adds
`desktop/design-system/qml` to `QML_IMPORT_PATH` and uses the KDE portal defaults.
`plasma-workspace` provides the `org.kde.taskmanager` module used by the shell.
The launcher starts individual services so the stock Plasma shell stays out of
the JadroOS session.

## Session defaults

At startup, `install-defaults` creates missing files in
`${XDG_CONFIG_HOME:-$HOME/.config}/jadroos`. KWin and its children use that
directory as their configuration root. The launcher leaves the user service
manager's configuration root alone. The stock Plasma session continues to use
its normal configuration directory.

The profile starts with four workspaces in one row, click-to-focus, smart placement, and
KWin's Wayland compositor. Blur and wobbly windows are off. Window switching
uses most-recent order and includes individual windows from the same app.
The JadroOS switcher, edge-drag outline, Minimize-to-Dock and Mission Control load
inside KWin.

| Shortcut | Default |
|---|---|
| Alt+Tab / Alt+Shift+Tab | Switch to the next / previous window |
| Escape during switching | Cancel |
| Alt+F4 | Close the active window |
| Meta+Page Up / Meta+Page Down | Maximize / minimize the active window |
| Alt+F3 | Open the window operations menu |
| Ctrl+F1 through Ctrl+F4 | Switch to workspace 1 through 4 |
| Ctrl+Shift+F1 through Ctrl+Shift+F4 | Move the active window to workspace 1 through 4 |
| Ctrl+Up | Open or close Mission Control |
| Alt+F2 | Open KRunner |
| Alt+Space | Reserved for Spotlight in T3.3 |

To customize the defaults, log out of JadroOS and edit the files inside the
JadroOS directory. Repeat installs fill in missing files. Existing shortcut
files and window-management settings are preserved. The Minimize-to-Dock
migration below adds the effect defaults to eligible older profiles.
To opt an existing JadroOS profile into the four-workspace defaults, log out
of JadroOS, open the files in the directory printed by `install-defaults`,
and copy the desired `[Desktops]` values and workspace shortcut entries from
[kwinrc](defaults/kwinrc) and [kglobalshortcutsrc](defaults/kglobalshortcutsrc).
Keep any existing workspace names, IDs and custom bindings you want to retain.
The installer rejects a symlink at the profile directory or at either config
file. If a config error blocks login, use Plasma or a virtual console to move
the conflicting entry aside before retrying.

### Adopt the switcher and outline in an existing JadroOS profile

After updating the runtime files below, log out of JadroOS. The installer
leaves the existing switcher and outline selections alone. To opt into these visuals, back up
that profile's `kwinrc`, then update only the three affected keys:

```bash
profile=$(platform/session/install-defaults)
backup=$(mktemp -- "$profile/kwinrc.before-switcher.XXXXXXXX")
cp -- "$profile/kwinrc" "$backup"
kwriteconfig6 --file "$profile/kwinrc" --group TabBox --key LayoutName org.jadroos.switcher
kwriteconfig6 --file "$profile/kwinrc" --group TabBox --key HighlightWindows --type bool false
kwriteconfig6 --file "$profile/kwinrc" --group Outline --key QmlPath kwin/outline/jadroos/outline.qml
```

The launcher exposes both assets through a temporary, session-local
`XDG_DATA_DIRS` entry. KWin and Quickshell both inherit the design-token QML
import path. These paths are scoped to the JadroOS process tree.

### Minimize-to-Dock and existing profiles

The launcher exposes `desktop/compositor/effects/org.jadroos.minimize` as
`kwin/effects/org.jadroos.minimize` in its temporary data directory. It is
discovered by KWin as a KPackage. The directory is removed at session exit.
New profiles start with KWin's Magic Lamp at 400 ms at normal KDE speed. With Reduce Motion,
Quickshell switches KWin to the JadroOS 150 ms cross-fade. The Dock publishes
the target icon geometry to KWin for both pinned and running apps. Magic
Lamp uses the pointer when there is no Dock target. Squash, Magic Lamp and
the JadroOS effect share KWin's exclusive minimize category.

The installer migrates profiles with no minimize selection or the exact
three-key Scale preset shipped in PR #32, provided there is no custom
Magic Lamp duration or explicit management setting. These profiles get
`[JadroOS] ManageMinimizeEffect=true`. The old defaults contain no marker, so
an intentional choice identical to the old preset is indistinguishable.
To keep that choice, set `ManageMinimizeEffect=false` in the JadroOS profile
before its first upgraded login. Existing partial selections, custom timing
and explicit opt-outs remain user-managed. To customize a managed profile,
log out and set `ManageMinimizeEffect=false` before editing KWin's effect keys.

KWin and Quickshell share the JadroOS profile. In managed profiles the shell
writes its Reduce Motion choice with `kwriteconfig6`, then uses the
session's D-Bus connection to unload competing effects before loading the
selected one. It leaves the configured Magic Lamp duration alone. Arch's
`kconfig` supplies the read/write tools, `dbus` supplies `dbus-send`, and
`util-linux` supplies the profile install lock (`flock`). Stock Plasma
uses its own config and does not inherit the JadroOS package path.

### Mission Control and existing profiles

KWin discovers Mission Control in the session-local
`kwin/effects/org.jadroos.missioncontrol` directory and imports the design
tokens from the session's `QML_IMPORT_PATH`. Mission Control registers
Ctrl+Up and replaces KDE Overview in the default JadroOS profile.
Quickshell writes and reloads its Reduce Motion setting independently
of the minimize selection. Stock Plasma retains its own effects and shortcuts.

On the next login, the installer adopts Mission Control when both effect
settings are unset and Overview's shortcut is absent or matches the shipped
Meta+W binding. Explicit effect choices and customized Overview bindings
remain in place. The old Meta+W entry can remain in an updated profile's
shortcut file because the disabled Overview effect does not register it.
Existing shortcuts are left intact. If Ctrl+Up is already assigned, review
the assignment before binding Mission Control.

To opt in manually, log out of JadroOS and use the following commands
against its profile. Keep a copy of the config for rollback.

```bash
profile=$(platform/session/install-defaults)
backup=$(mktemp -- "$profile/kwinrc.before-mission-control.XXXXXXXX")
cp -- "$profile/kwinrc" "$backup"
kwriteconfig6 --file "$profile/kwinrc" --group Plugins --key overviewEnabled --type bool false
kwriteconfig6 --file "$profile/kwinrc" --group Plugins --key org.jadroos.missioncontrolEnabled --type bool true
```

## Manual installation in the dev VM

Log out of other graphical sessions for the same user before selecting JadroOS.
The launcher uses the same systemd user manager as Plasma. Keep the stock
Plasma session installed.

The owner runs these commands in the Arch dev VM, from the repository root.
Install the runtime dependencies with a full Arch upgrade.

```bash
sudo pacman -Syu --needed kwin qt6-wayland xorg-xwayland quickshell plasma-workspace \
    kded polkit-kde-agent xdg-desktop-portal xdg-desktop-portal-kde breeze kconfig dbus util-linux kirigami coreutils \
    gcc cmake ninja qt6-base kdecoration kcoreaddons extra-cmake-modules
```

Update from the repository root as the desktop user:

```bash
tools/deploy-session.sh deploy
```

This fetches `origin/main`, stages its tracked files, and builds and tests
the decoration when its source, generated header, or Arch toolchain changes.
It makes one privileged call to install the runtime and login entry, then
installs the user's decoration and verifies the deployment. Explicit refs
can be supplied for pre-merge testing. `prepare` builds and stages without
updating the live desktop. Log out and select JadroOS to load the result.

```bash
tools/deploy-session.sh prepare
tools/deploy-session.sh status
cat /usr/local/share/jadroos/REVISION
```

The root-owned revision and checksum manifest describe the installed
managed files. The launcher logs the revision at startup. The status
command also verifies the login link and the user's decoration checksum.
Manual installs without revision metadata can be upgraded with the same
deployment command. The installer assigns explicit permissions and repairs
older private-mode copies. Stock Plasma's login entry stays installed.

### Production colors and animation speed

The launcher exposes the generated JadroOS Light and Dark schemes under
`color-schemes/` in the session data directory. Quickshell applies them with
`plasma-apply-colorscheme` from `plasma-workspace`. It uses `dbus-monitor`
from `dbus` and `stdbuf` from `coreutils` to follow animation changes.
The session uses its own KDE configuration profile.

Managed Magic Lamp duration follows 400 ms multiplied by KDE's current
`AnimationDurationFactor`. Instant speed disables Magic Lamp. Reduce Motion
loads the JadroOS fade and sets KDE animation speed to zero. The shell saves
the previous factor in `[JadroOS] SavedAnimationDurationFactor` and restores
it when Reduce Motion is disabled if KDE's speed has not changed meanwhile.
A profile that manages its own minimize effect keeps its selection and
custom duration.

### System menu and logind

The production default exposes Log Out. For an owner-approved test of the
other actions, set `[JadroOS] SessionControl=logind` in the JadroOS
`kwinrc` and log in again. The launcher checks the inherited logind session,
logind itself and the active PolicyKit agent before enabling the adapter.
If any prerequisite fails, it logs the reason and keeps Log Out available.
Return the setting to `exit` for the production default.

The adapter queries `CanSuspend`, `CanReboot` and `CanPowerOff`; logind and
PolicyKit authorize actions. A denied or cancelled action returns a notice.
The display-manager logout, password unlock and interactive authorization
checks are owner acceptance. Automated tests exercise simulated failures
and nested logout without invoking power actions.

### Troubleshoot a login that returns to a dim greeter

Pick the actual display-manager unit and check the previous boot if you
rebooted after the failed login.

```bash
manager=$(systemctl show display-manager -p Id --value)
journalctl -b -u "$manager" --no-pager -n 80
cat "${XDG_STATE_HOME:-$HOME/.local/state}/jadroos/session-startup.log"
namei -l /usr/local/share/jadroos/desktop/shell/shell.qml
```

Plasma Login Manager uses `plasmalogin.service` and
`~/.local/share/plasmalogin/wayland-session.log`. A later login can
replace that session log. The launcher records phase transitions and
failures in the private startup log above. It bounds profile installation,
service startup and initial compositor/shell readiness. A previous
installation made with a private umask can leave root-owned runtime
directories at mode 0700. In that case authentication can succeed and
the session still exits before KWin starts. Re-run the system installer.

If the greeter is stuck, switch to a text console with Ctrl+Alt+F3 and
sign in. Use `loginctl list-sessions` and inspect the logs before
terminating anything. End only the failed JadroOS session if it still
exists. The Plasma session remains available from the session picker.

### Phase 1 display-manager acceptance

Capture the commit and the stock Plasma configuration checksums before
logging out. Repeat the checksum command after the fallback login.

```bash
git rev-parse HEAD
sha256sum -- "${XDG_CONFIG_HOME:-$HOME/.config}/"{kwinrc,kglobalshortcutsrc}
```

1. At the login screen choose **JadroOS**. Verify the wallpaper and clock.
   Launch a pinned app from the Dock, verify its running dot, then switch
   to another app and use the Dock to focus the first app. Check the menu
   bar's focused-app name and the About, Hide and Quit fallback menu.
2. In the JadroOS desktop, verify that the session is Wayland and the
   expected services are active. Check the green, amber and red buttons
   on a standard server-decorated window in light and dark KDE palettes.
   Use a supported Qt client and exercise maximize/restore, minimize and
   close. Capture screenshots for the checklist.
3. Use the keyboard focus commands below and verify visible focus while
   moving with the arrow keys. Toggle reduced motion. Check that minimize
   fades in place, the Dock avoids the launching pulse, and the wallpaper
   appearance changes without a fade. Restore the previous setting.
4. End JadroOS using the command below. Verify that the login screen
   returns, select **Plasma (Wayland)**, and verify Plasma starts with its
   settings intact.

```bash
loginctl show-session "$XDG_SESSION_ID" -p Type -p Desktop -p State
systemctl --user is-active plasma-kactivitymanagerd.service plasma-kded6.service \
    plasma-polkit-agent.service plasma-xdg-desktop-portal-kde.service xdg-desktop-portal.service
quickshell ipc --path /usr/local/share/jadroos/desktop/shell/shell.qml call menubar focus
quickshell ipc --path /usr/local/share/jadroos/desktop/shell/shell.qml call dock focus
quickshell ipc --path /usr/local/share/jadroos/desktop/shell/shell.qml call appearance reduceMotion true
```

To end JadroOS from a terminal or a second virtual console as the same user:

```bash
quickshell kill --any-display --path /usr/local/share/jadroos/desktop/shell/shell.qml
```

Quickshell's exit ends KWin's session and stops the session services. Check that
the login screen returns and that **Plasma (Wayland)** still starts.

To add quarter and third layouts and save or restore a snapped window group,
see the [JadroOS Snap installation](../../desktop/compositor/scripts/snap/README.md).
Install the KWin script per user before starting the session.

## Nested smoke check

The harness runs with its own runtime directory and D-Bus daemon. It waits
for the launcher to finish cleanup before removing its service command
stubs. Run these headless regression cases to exercise early abort and the
failure to find a stub.

```bash
bash platform/session/tests/nested-smoke.sh --test-cleanup
bash platform/session/tests/nested-smoke.sh --test-cleanup-missing-stub
```

Run from an existing Wayland desktop in the dev VM.

```bash
platform/session/tests/install-defaults.sh
mkdir -p out
platform/session/tests/nested-smoke.sh
JADRO_DECORATION_BUILD="$PWD/build/decoration" platform/session/tests/nested-smoke.sh \
    "$PWD/out/jadro-session-light.png" "$PWD/out/jadro-session-dark.png"
```

This runs the launcher with a windowed KWin backend, XWayland, a private
D-Bus bus, and the real shell. It checks the guard against launching over an
existing desktop, environment handoff, service start and stop requests,
KDE portal Settings, compositor exit, exclusive effect loading, and the
shell's reduced-motion writes to the shared profile, including when a custom minimize effect is selected. With a decoration build, it also checks the loaded
plugin, registered shortcuts, and the saved shell appearance. The harness records the systemd calls to avoid changing
services in the current login session. The nested check uses the same
[Spectacle capture helper](../../tools/README.md) as shell development.

See the [Phase 2 regression checklist](../../tests/acceptance.md#phase-2-window-management) for workspace and window behavior checks. Packaging the session is tracked in T5.1.

## Physical laptop verification (pending T5.7)

Use a full JadroOS login on the laptop. Record the commit, GPU and driver,
KWin rendering backend, refresh rate, output scale and global animation-speed
setting. With KDE animation speed at its default, capture repeated minimize
and restore cycles at the display's native refresh rate. Measure elapsed
time and frame pacing or dropped frames from a compositor trace or a
high-frame-rate recording. Compare with the 400 ms Magic Lamp and 150 ms
reduced-motion cross-fade targets. Magic Lamp uses its configured duration
directly. Repeat under normal desktop activity and
report sample count and supported GPU measurements.

Check reversal mid-animation, reduced motion, pinned and running app
targets, a window with no Dock icon, and multi-output/fractional-scale
placement. Verify that stock Plasma still logs in after JadroOS ends.
Nested screenshots exercise behavior in the dev VM, where frame delivery
depends on the host. Physical timing and GPU performance remain pending.

## Mission Control touchpad verification

In a full JadroOS login on a machine with a touchpad, verify that three
fingers up opens Mission Control and three fingers down closes it. Check that
a short interrupted swipe returns to the previous state. Record device,
session, output scale and result in the acceptance evidence. Nested fake
input can exercise the keyboard, pointer and window drag, and has no
touchpad gestures.
