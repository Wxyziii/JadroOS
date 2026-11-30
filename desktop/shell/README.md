# Shell

The JadroOS desktop shell, written in QML and run by **Quickshell** on KWin ([ADR-0005](../../docs/decisions/0005-quickshell-shell.md)). Owner: Claude.

Run it during development with `tools/dev-nested.sh` (KWin in a window) and check it with `tools/screenshot-nested.sh`.

## Running it

```sh
tools/dev-nested.sh
tools/screenshot-nested.sh <session-dir> out/shell.png   # the launcher prints the session dir
```

## Light and dark

The appearance mode is `light`, `dark` or `auto` (follow the system color scheme; the default). It is saved as `{"mode": "..."}` in `appearance.json` under Quickshell's state directory for this shell (`~/.local/state/quickshell/by-shell/<id>/`) and survives restarts. Switch it over Quickshell IPC; the Settings app (Phase 6) will use the same calls:

```sh
qs ipc --path desktop/shell/shell.qml call appearance get      # e.g. "auto (light)"
qs ipc --path desktop/shell/shell.qml call appearance set dark # light | dark | auto
qs ipc --path desktop/shell/shell.qml call appearance toggle
```

For the nested session, prefix these with `WAYLAND_DISPLAY=<session-dir>/wayland`. Editing the file by hand takes effect immediately. An unknown mode or a broken file means `auto` (a broken file logs one warning). Unknown modes passed over IPC are refused with an error. The wallpaper cross-fades on a change (instantly with reduce motion); the bars switch at once.

The shell imports the design tokens as `JadroOS.DesignSystem`, so `desktop/design-system/qml` must be on `QML_IMPORT_PATH`. `tools/dev-nested.sh` sets it; the JadroOS session script (T1.5) must set it too. Quickshell's own directory imports don't see the module's `singleton` declaration.

Tests and lint (from the repo root):

```sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import desktop/design-system/qml -input desktop/shell/tests
bash scripts/lint_shell.sh   # what CI runs
```

## Menu bar (T1.2)

The focused app comes from KDE's task model (`org.kde.taskmanager`, from `plasma-workspace`; see ADR-0005). Its menu is the fallback app menu:

- **About:** opens a small window with the app's name and id.
- **Hide:** minimizes all of the app's windows.
- **Quit:** asks all of the app's windows to close.

With nothing focused, the bar shows **JadroOS**. While the shell's own About window is focused, it keeps showing the app the user came from.

Keyboard: `qs ipc --path desktop/shell/shell.qml call menubar focus` puts the bar in keyboard mode. A global shortcut for this comes with the session defaults (T1.6, Codex). In keyboard mode:

- **Left/Right** move between entries.
- **Down, Enter or Space** open a menu.
- **Up/Down** move inside a menu (separators and disabled items are skipped).
- **Enter** activates the highlighted item.
- **Escape** closes the menu, and a second **Escape** leaves the bar.

Focus rings are shown only for keyboard focus. While the bar holds the keyboard, KWin deactivates the app's window; the shell re-activates it when the menu closes (not after Hide or Quit). Other IPC calls are `menubar open`, `menubar close` and `menubar state` (JSON, used by the tests).

Reduce motion is saved with the appearance: `qs ipc … call appearance reduceMotion true`. It makes the menu's fade and the wallpaper's cross-fade instant.

Nested end-to-end test: `desktop/shell/tests/nested/menubar-test.sh [output-dir]`. It needs `build/decoration` (for the decoration and the `jadro-fake-input` pointer/keyboard driver) and a Wayland desktop session. It checks:

- the app name, mouse and keyboard menus, and focus restore;
- About, Hide and Quit;
- dark mode and reduce motion.

## Layout

| File | What it is |
|---|---|
| `shell.qml` | Entry point: saved appearance + IPC, and per screen a `Wallpaper`, `TopBar` and `BottomBar` |
| `Appearance.qml` | Light/dark/auto decision (plain Qt Quick, unit-tested); drives `Tokens.dark` |
| `Wallpaper.qml` | Layer-shell window on the background layer (namespace `jadro-wallpaper`), covers the whole screen including the bars' reserved space |
| `WallpaperSurface.qml` | The built-in original wallpaper, drawn live from `wallpaper*` color tokens (no image files) |
| `TopBar.qml` | The menu bar: layer-shell window along the top edge (namespace `jadro-topbar`), reserves its height; shows the app menu in a popup and takes the keyboard only while the user works the menu bar |
| `MenuBarSurface.qml`, `MenuBarButton.qml` | Menu bar contents: app menu entry (bold app name), status icons, clock; Left/Right/Enter/Down/Escape keyboard navigation |
| `MenuPanel.qml` | Dropdown menu (popover material): Up/Down skip separators and disabled items, Enter activates, Escape closes; fades in (instant with reduce motion) |
| `AppMenuModel.qml` | The displayed app name (AppName, else app id, else window title; "JadroOS" with nothing focused) and the fallback menu: About, Hide, Quit |
| `FocusedApp.qml` | KDE task model wrapper (ADR-0005): focused app, Hide (minimize all its windows), Quit (close all its windows); gives focus back to the app after the menu closes |
| `AboutContent.qml` | Fallback About window contents (shown in a normal window, so it gets the JadroOS decoration) |
| `StatusIcons.qml` | Placeholder network, battery and Control Center icons (not interactive yet) |
| `BottomBar.qml` | Layer-shell window at the bottom (namespace `jadro-bottombar`), reserves its height; only the visible panel takes input |
| `TopBarSurface.qml`, `BottomBarSurface.qml` | What the bars draw. Plain Qt Quick (no Quickshell types) so Qt Quick Test can load them |
| `tests/` | Qt Quick tests (surfaces, appearance, wallpaper, menu bar, menus, About); `tests/nested/` end-to-end tests in the nested KWin session |

## Planned contents and when
| Part | Ticket | Phase |
|---|---|---|
| Skeleton (entry point, empty top/bottom bars using tokens) | T0.8 | 0 |
| Wallpaper layer, light/dark switch | T1.1 | 1 |
| Menu bar v1 (focused app, fallback app menu, clock, placeholder status icons, keyboard) | T1.2 | 1 |
| Dock v1 (pinned, running, launch/focus, magnification) | T1.3 | 1 |
| Spotlight overlay (General + AI tabs) | T3.3, T3.5, T3.6 | 3 |
| Control Center | T4.1 | 4 |
| Notifications and Notification Center | T4.2 | 4 |
| Global menu in the menu bar | T4.5 | 4 |
| Remote session indicator with Disconnect | T6.8 | 6 |

## Rules
- All colors, sizes, radii and timings come from `Tokens.qml` (design system), never hard-coded.
- Every interactive item has an accessible name and visible keyboard focus; reduced motion and transparency respected.
- How the shell gets the window list from KWin is decided by spike T0.5 (see ADR-0005).
- The shell never reads lock-screen or other secure surfaces and never injects input.
