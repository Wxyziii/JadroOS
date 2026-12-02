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

Light and dark are one switch for the whole system, as on the reference. Setting `light` or `dark` also applies the matching KDE color scheme (`SystemColorScheme.qml`, with `plasma-apply-colorscheme`), so apps, their title bars, Alt+Tab and Mission Control follow. The JadroOS schemes are generated from the tokens (`desktop/design-system/kde/`); Breeze Light or Dark is used where they aren't installed. `auto` applies nothing and follows the system scheme. `qs ipc … call appearance colorScheme` prints the scheme last applied.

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

Keyboard: `qs ipc --path desktop/shell/shell.qml call menubar focus` puts the bar in keyboard mode, on the system menu (see below). A global shortcut for this comes with the session defaults (T1.6, Codex). In keyboard mode:

- **Left/Right** move between entries.
- **Down, Enter or Space** open a menu.
- **Up/Down** move inside a menu (separators and disabled items are skipped).
- **Enter** activates the highlighted item.
- **Escape** closes the menu, and a second **Escape** leaves the bar.

Focus rings are shown only for keyboard focus. While the bar holds the keyboard, KWin deactivates the app's window; the shell re-activates it when the menu closes (not after Hide or Quit). Other IPC calls are `menubar open` (the app menu), `menubar openSystem`, `menubar close` and `menubar state` (JSON, used by the tests).

A menu opened from the keyboard keeps its keyboard highlight when the pointer rests where the menu appears. Hover positions reported in the first 250 ms are ignored, and only real pointer motion afterwards moves the highlight.

Reduce motion is saved with the appearance: `qs ipc … call appearance reduceMotion true`. It makes the menu's fade and the wallpaper's cross-fade instant. It also sets KDE's animation speed (kdeglobals `[KDE] AnimationDurationFactor`) to instant, which KWin's own animations follow (the Alt+Tab fade, the edge-drag preview, window open and close); the speed it replaced is restored when Reduce motion goes off, unless it was changed meanwhile.

Nested end-to-end test: `desktop/shell/tests/nested/menubar-test.sh [output-dir]`. It needs `build/decoration` (for the decoration and the `jadro-fake-input` pointer/keyboard driver) and a Wayland desktop session. It checks:

- the app name, mouse and keyboard menus, and focus restore;
- About, Hide and Quit;
- dark mode and reduce motion.

## System menu and session control

The JadroOS mark at the left of the menu bar opens the system menu (`SystemMenuModel.qml`). The mark is original artwork drawn with shapes (`JadroMark.qml`); no Apple assets.

| Item | What it does |
|---|---|
| About JadroOS | A window with the mark and this computer's name, processor, memory, display and Linux version (`SystemInfo.qml`, read from `/proc`). |
| System Settings… | Disabled with "Not available yet" (the Settings app comes later). |
| Sleep | Runs at once. |
| Restart… / Shut Down… | Ask for confirmation, then ask every app to quit, then send the request. |
| Lock Screen | Runs at once. |
| Log Out ‹user›… | Like Restart. In a real login it ends the session and the login screen comes back. |

An item the session can't do is disabled and says why at its trailing edge, e.g. "Not set up yet". Screen readers get the reason as the item's description.

**Keyboard.** `menubar focus` now puts focus on the mark. Right moves to the app menu. Inside an open menu, Left and Right switch between the two menus.

**Confirmation** (`SessionDialog.qml`) is a dialog centred above everything. It holds the keyboard while shown:
- **Return** presses the main button and **Escape** cancels.
- **Tab, Left and Right** move between the buttons, with a visible focus ring.
- For 500 ms after it appears, or after its text changes, nothing can be pressed. A held key or a double click from the menu can't confirm by accident.

**Apps quit first.** Before Restart, Shut Down or Log Out (`SessionController.qml`):
- Every app window is asked to close, so apps can save or ask to.
- The dialog steps aside meanwhile.
- If an app is still open after 10 seconds, the action is cancelled and a notice names the app. The app that refused stays open.

**Repeated requests.** While an action is in progress, the session items are disabled. Further requests (menu, IPC) are refused. A double click on the main button counts once. After Sleep or Lock there's a short cooldown, so the click that wakes the computer can't put it back to sleep.

**Failures.** A refused request, or a PolicyKit denial, gets a notice: "Couldn't shut down", with the reason. Nothing privileged runs in the shell: no helpers, no `sudo`, and PolicyKit is never bypassed.

### Adapters

`JADRO_SESSION_CONTROL` picks the adapter.

| Value | Adapter | Behaviour |
|---|---|---|
| `mock` | `MockSessionAdapter.qml` | Default outside a JadroOS login: `tools/dev-nested.sh`, the nested tests. Everything is simulated. The menu's last line and every notice say so. Apps are still really asked to quit. |
| `exit` | `SystemSessionAdapter.qml` | Default inside a JadroOS login (`XDG_SESSION_DESKTOP=JadroOS`). Log Out quits the shell; the session launcher runs KWin with `--exit-with-session`, so the session ends. The other items say "Not set up yet". |
| `logind` | `SystemSessionAdapter.qml` | Also Sleep, Restart and Shut Down through systemd-logind on the system bus: `Suspend`/`Reboot`/`PowerOff` with interactive authentication, so PolicyKit decides. Lock Screen uses `loginctl lock-session $XDG_SESSION_ID`, which KWin's screen locker handles. Availability comes from logind's `CanSuspend`/`CanReboot`/`CanPowerOff`. |

The session launcher (Codex) switches to `logind` once it has validated these calls in a real login. See the [integration contract](../../docs/engineering/integration-contracts.md#session-control-system-menu).

### IPC

```sh
qs ipc --path desktop/shell/shell.qml call session state       # JSON: phase, action, message, adapter, availability, menu
qs ipc --path desktop/shell/shell.qml call session request restart   # confirming | started | busy | unavailable | unknown
qs ipc --path desktop/shell/shell.qml call session confirm      # or cancel
qs ipc --path desktop/shell/shell.qml call menubar openSystem
```

`session simulateFailure "shutdown,sleep"` makes the mock adapter fail those actions; it works only in mock mode. `JADRO_SESSION_MOCK_FAIL` does the same at start. `JADRO_SESSION_QUIT_TIMEOUT_MS` shortens the 10 s wait for apps, for tests.

### Nested test

`desktop/shell/tests/nested/session-test.sh [output-dir]` runs four nested sessions and never touches the computer's power or login:

1. **Mock:**
   - mouse and keyboard;
   - About JadroOS;
   - confirmation, cancellation, and a held key not confirming;
   - apps quitting first, and an app that refuses;
   - failure notices and repeated requests;
   - light, dark and reduce motion.
2. **Exit:** the unavailable items, and Log Out ending the nested session after the apps quit.
3. **1.25× scale.**
4. **1.5× scale.**

## Dock (T1.3)

**Hiding.** While a full screen or zoomed (green button) window is on a screen, its Dock slides away and gives up its space (`DockVisibility.qml`). Resting the pointer at the bottom edge, or `dock focus`, brings it back over the window. It looks at any such window on the current space, not only the focused one, so dialogs and menus don't make the window jump.

**Pinned apps** come from `defaults/dock.json` (desktop file ids, left to right). The user's own list overrides it:

- It lives in Quickshell's state directory as `dock.json`.
- `qs ipc … call dock pin <id.desktop>` and `dock unpin <id.desktop>` edit it.
- Hand edits apply live.
- A broken file falls back to the defaults.

Pinned apps that aren't installed are skipped and reported as `missingPins` in `dock state`.

**Running apps** come from the same KDE task model as the menu bar (ADR-0005):
- A pinned app that's running gets a dot.
- Running apps that aren't pinned follow after a separator, in the order they first appeared, so icons don't shuffle as focus moves.
- An app with several windows has one icon.
- The shell's own windows (About) aren't shown.

**Clicking an icon:**
- **App running:** activates its most recent window, un-minimizing it if needed.
- **App not running:** launches it from its desktop entry. The dot pulses until a window appears (up to 12 s), steady with reduce motion.

**Magnification:** icons near the pointer grow from `size.dockIcon` to `size.dockIconMagnified` with a smooth falloff. Icons grow upward and the panel widens, but the reserved space doesn't change. The hovered app's name shows above its icon. Turn it off with `"magnification": false` in the Dock config.

**Keyboard:** `qs ipc … call dock focus` puts the Dock in keyboard mode. A global shortcut comes with the session defaults. Then:
- Left/Right move between icons (with wrap-around) and show the name.
- Enter or Space activate the icon and leave keyboard mode.
- Escape leaves and gives focus back to the app.

**Nested test:** `desktop/shell/tests/nested/dock-test.sh [output-dir]` (needs `build/decoration`, like the menu bar test). It backs up and restores the user's Dock config. It checks:
- pinned and missing apps, the separator, hover and magnification;
- launching from the Dock, restoring a minimized app and focusing a running one;
- keyboard mode, pin and unpin, external edits and a broken config file;
- dark mode.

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
| `BottomBar.qml` | The Dock: layer-shell window at the bottom (namespace `jadro-dock`). Reserves only the resting panel height; magnified icons and the name label use transparent headroom that takes input only while the pointer is in the Dock |
| `DockSurface.qml`, `DockItem.qml` | Dock visuals: panel, icons with running dots and launching pulse, separator, magnification, name label, keyboard focus |
| `DockModel.qml`, `Magnifier.qml` | Dock logic (unit-tested): pinned + running apps with a separator; magnification falloff |
| `DockData.qml` | Dock data and actions: pinned config, KDE task model windows, launch from desktop entries, activate the most recent window; tells KWin where each window's icon is (for the minimize animation, T2.4) |
| `CompositorSettings.qml` | Loads JadroOS's window motion effect in KWin, passes Reduce motion to it and to Mission Control (`kwinrc` + D-Bus), and sets KDE's animation speed to instant with Reduce motion (and restores it after) |
| `defaults/dock.json` | Default pinned apps and magnification |
| `TopBarSurface.qml` | The menu bar's material strip. Plain Qt Quick (no Quickshell types) so Qt Quick Test can load it |
| `tests/` | Qt Quick tests (surfaces, appearance, wallpaper, menu bar, menus, About, Dock); `tests/nested/` end-to-end tests in the nested KWin session (menu bar, Dock) |

## Planned contents and when
| Part | Ticket | Phase |
|---|---|---|
| Skeleton (entry point, empty top/bottom bars using tokens) | T0.8 | 0 |
| Wallpaper layer, light/dark switch | T1.1 | 1 |
| Menu bar v1 (focused app, fallback app menu, clock, placeholder status icons, keyboard) | T1.2 | 1 |
| Dock v1 (pinned, running dots, launch/focus, separator, magnification, keyboard) | T1.3 | 1 |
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

## Glass

Menu bar, menus, Dock, Dock labels and session dialogs draw a `GlassSurface` and ask KWin to blur what is behind them (`BackgroundEffect.blurRegion`). The shell loads KWin's blur effect at start (`CompositorSettings.blurLoaded`) and sets `Tokens.blurBehind` only if KWin says it runs. Otherwise, or with Reduce transparency, surfaces are solid.

```sh
quickshell ipc --path desktop/shell/shell.qml call appearance reduceTransparency true
quickshell ipc --path desktop/shell/shell.qml call appearance glass   # on | off
```

Window title bars and the About window are glass too. Reduce transparency unloads KWin's blur and reconfigures KWin, and each title bar then asks KWin whether blur runs.

Not glass yet: the Alt+Tab switcher, the snap layout menu and Mission Control labels. There is no refraction (bending light at the edges); that needs an own KWin effect.
