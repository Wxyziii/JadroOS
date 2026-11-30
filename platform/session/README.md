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
The JadroOS switcher, edge-drag outline and Minimize-to-Dock effect load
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
| Meta+W | Open KWin Overview |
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
The JadroOS defaults enable the effect and disable KWin's Squash and Magic Lamp.
These three effects share KWin's exclusive minimize category.

Older JadroOS profiles adopt these three defaults on the next login if they
have no explicit JadroOS minimize selection and neither competing effect is
explicitly enabled. Explicit selections remain in place. To change your
selection, log out of JadroOS and edit only the relevant entries in the
JadroOS profile's `[Plugins]` group. Use one minimize effect at a time.
When upgrading an installed session, copy the effect package before logging
in with the updated launcher.

KWin and Quickshell share the JadroOS profile. The shell writes its saved
Reduce Motion preference to `[Effect-org.jadroos.minimize] ReduceMotion`
with `kwriteconfig6` and uses `dbus-send` on the session bus to request an
effect reload. Arch's `kconfig` supplies the read/write tools, `dbus`
supplies `dbus-send`, and `util-linux` supplies the profile install lock
(`flock`). The stock Plasma profile and its effect discovery remain separate.

## Manual installation in the dev VM

Log out of other graphical sessions for the same user before selecting JadroOS.
The launcher uses the same systemd user manager as Plasma. Keep the stock
Plasma session installed.

The owner runs these commands in the Arch dev VM, from the repository root.
Install the runtime dependencies with a full Arch upgrade.

```bash
sudo pacman -Syu --needed kwin qt6-wayland xorg-xwayland quickshell plasma-workspace \
    kded polkit-kde-agent xdg-desktop-portal xdg-desktop-portal-kde breeze kconfig dbus util-linux
```

Install a root-owned copy of the runtime files for the system-wide login entry.
Use the same checkout to update the launcher and QML together.

```bash
sudo install -d -m 0755 /usr/local/share/jadroos/desktop/compositor/{tabbox,outline,effects} \
    /usr/local/share/jadroos/platform/session/defaults /usr/local/bin
sudo cp -R --no-preserve=ownership,mode desktop/shell desktop/design-system /usr/local/share/jadroos/desktop/
sudo cp -R --no-preserve=ownership,mode desktop/compositor/tabbox/org.jadroos.switcher /usr/local/share/jadroos/desktop/compositor/tabbox/
sudo install -m 0644 desktop/compositor/outline/{outline.qml,OutlineView.qml} /usr/local/share/jadroos/desktop/compositor/outline/
sudo cp -R --no-preserve=ownership,mode desktop/compositor/effects/org.jadroos.minimize /usr/local/share/jadroos/desktop/compositor/effects/
sudo install -m 0755 platform/session/{jadro-session,install-defaults} /usr/local/share/jadroos/platform/session/
sudo install -m 0644 platform/session/defaults/{kwinrc,kglobalshortcutsrc} /usr/local/share/jadroos/platform/session/defaults/
sudo ln -sfn /usr/local/share/jadroos/platform/session/jadro-session /usr/local/bin/jadro-session
sudo install -Dm0644 platform/session/jadroos.desktop /usr/share/wayland-sessions/jadroos.desktop
```

As the desktop user, build and install the traffic-light decoration into the
JadroOS plugin directory. Install the build dependencies listed in the
[decoration README](../../desktop/compositor/decoration/README.md) first.

```bash
cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
cmake --build build/decoration
cmake --install build/decoration --prefix "${XDG_DATA_HOME:-$HOME/.local/share}/jadroos"
platform/session/install-defaults
```

The launcher adds that plugin directory to the JadroOS process environment.
KWin can use Breeze if the custom module is unavailable, for example before
the user installs it or after an incompatible KWin update. Rebuild the module
against the installed KDecoration3 version after ABI changes.

At the login screen, choose **JadroOS**. Check that the wallpaper and both
bars appear and a standard test window has the traffic-light decoration.
Use Alt+Tab with two windows to check window switching. The shell appearance
setting changes the wallpaper and bars. The decoration follows each client's
KDE palette. To end the dev session from a terminal or a second virtual console
as the same user, run:

```bash
quickshell kill --any-display --path /usr/local/share/jadroos/desktop/shell/shell.qml
```

Quickshell's exit ends KWin's session and stops the session services. Check that
the login screen returns and that **Plasma (Wayland)** still starts.

To add quarter and third layouts and save or restore a snapped window group,
see the [JadroOS Snap installation](../../desktop/compositor/scripts/snap/README.md).
Install the KWin script per user before starting the session.

## Nested smoke check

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
shell's reduced-motion writes to the shared profile. With a decoration build, it also checks the loaded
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
high-frame-rate recording. Compare with the 200 ms motion and 150 ms
reduced-motion cross-fade targets. Repeat under normal desktop activity and
report sample count and supported GPU measurements.

Check reversal mid-animation, animations disabled, pinned and running app
targets, a window with no Dock icon, and multi-output/fractional-scale
placement. Verify that stock Plasma still logs in after JadroOS ends.
Nested screenshots exercise behavior in the dev VM, where frame delivery
depends on the host. Physical timing and GPU performance remain pending.
