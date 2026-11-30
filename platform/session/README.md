# JadroOS Wayland session

The JadroOS login entry starts KWin with Wayland and XWayland. After KWin
provides the client display environment, the launcher updates D-Bus and systemd
user activation, starts the KDE daemon, activity manager, PolicyKit agent and
XDG portals, then runs Quickshell. The launcher adds
`desktop/design-system/qml` to `QML_IMPORT_PATH` and uses the KDE portal defaults.
`plasma-workspace` provides the `org.kde.taskmanager` module used by the shell.
The launcher starts individual services so the stock Plasma shell stays out of
the JadroOS session.

## Manual installation in the dev VM

Log out of other graphical sessions for the same user before selecting JadroOS.
The launcher uses the same systemd user manager as Plasma. Keep the stock
Plasma session installed.

The owner runs these commands in the Arch dev VM, from the repository root.
Install the runtime dependencies with a full Arch upgrade.

```bash
sudo pacman -Syu --needed kwin qt6-wayland xorg-xwayland quickshell plasma-workspace \
    kded polkit-kde-agent xdg-desktop-portal xdg-desktop-portal-kde
```

Install a root-owned copy of the runtime files for the system-wide login entry.
Use the same checkout to update the launcher and QML together.

```bash
sudo install -d -m 0755 /usr/local/share/jadroos/desktop \
    /usr/local/share/jadroos/platform/session /usr/local/bin
sudo cp -R --no-preserve=ownership,mode desktop/shell desktop/design-system /usr/local/share/jadroos/desktop/
sudo install -m 0755 platform/session/jadro-session /usr/local/share/jadroos/platform/session/jadro-session
sudo ln -sfn /usr/local/share/jadroos/platform/session/jadro-session /usr/local/bin/jadro-session
sudo install -Dm0644 platform/session/jadroos.desktop /usr/share/wayland-sessions/jadroos.desktop
```

At the login screen, choose **JadroOS**. Check that the wallpaper and both
bars appear. To end the dev session from a terminal or a second virtual console
as the same user, run:

```bash
quickshell kill --any-display --path /usr/local/share/jadroos/desktop/shell/shell.qml
```

Quickshell's exit ends KWin's session and stops the session services. Check that
the login screen returns and that **Plasma (Wayland)** still starts.

## Nested smoke check

Run from an existing Wayland desktop in the dev VM.

```bash
mkdir -p out
platform/session/tests/nested-smoke.sh "$PWD/out/jadro-session.png"
```

This runs the launcher with a windowed KWin backend, XWayland, a private
D-Bus bus, and the real shell. It checks the guard against launching over an
existing desktop, environment handoff, service start and stop requests,
KDE portal Settings, and compositor exit. The harness records the systemd calls to avoid changing
services in the current login session. The nested check uses the same
[Spectacle capture helper](../../tools/README.md) as shell development.

Session defaults for shortcuts, decorations and workspaces are tracked in
T1.6 and T2.6. Packaging the session is tracked in T5.1.
