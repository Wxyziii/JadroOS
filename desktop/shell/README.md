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

## Layout

| File | What it is |
|---|---|
| `shell.qml` | Entry point: saved appearance + IPC, and per screen a `Wallpaper`, `TopBar` and `BottomBar` |
| `Appearance.qml` | Light/dark/auto decision (plain Qt Quick, unit-tested); drives `Tokens.dark` |
| `Wallpaper.qml` | Layer-shell window on the background layer (namespace `jadro-wallpaper`), covers the whole screen including the bars' reserved space |
| `WallpaperSurface.qml` | The built-in original wallpaper, drawn live from `wallpaper*` color tokens (no image files) |
| `TopBar.qml` | Layer-shell window along the top edge (namespace `jadro-topbar`), reserves its height |
| `BottomBar.qml` | Layer-shell window at the bottom (namespace `jadro-bottombar`), reserves its height; only the visible panel takes input |
| `TopBarSurface.qml`, `BottomBarSurface.qml` | What the bars draw. Plain Qt Quick (no Quickshell types) so Qt Quick Test can load them |
| `tests/` | Qt Quick tests for the surfaces, appearance logic and wallpaper |

## Planned contents and when
| Part | Ticket | Phase |
|---|---|---|
| Skeleton (entry point, empty top/bottom bars using tokens) | T0.8 | 0 |
| Wallpaper layer, light/dark switch | T1.1 | 1 |
| Menu bar v1 (focused app, fallback app menu, clock, status) | T1.2 | 1 |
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
