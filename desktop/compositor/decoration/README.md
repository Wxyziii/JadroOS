# Window decoration

The JadroOS KWin window decoration, a C++ KDecoration3 plugin with the id `org.jadroos.decoration`. Owner: Claude. Ticket T1.4.

- **Buttons:** traffic lights on the left, always in the order close, minimize, zoom (maximize). The user's KDE button-layout setting is ignored on purpose.
- **Glyphs:** hovering over the lights shows the glyphs (×, −, +) on all three.
- **Inactive windows:** the lights turn gray and the title dims; hovering brings the colors back.
- **Disabled actions:** an action the window can't do (for example zoom on a fixed-size window) shows a gray dot with no glyph.
- **Title:** centered on the whole window. When it's too wide it moves right of the buttons, then gets elided. It never overlaps the lights.
- **Shape:** rounded corners (`Tokens.radius.large`) and a hairline outline. KWin rounds the content's bottom corners from the decoration's border radius. Maximized windows have square corners and no outline.
- **Shadow:** soft, from `Tokens.shadow.window` for the active window and the smaller `shadow.popover` for inactive windows. The shadow color is `color.shadow`.
- **Snap layouts on the green button (T2.3):**
  - Resting the pointer on the active window's green light for half a second opens a menu: Fill, Left/Right Half, the four quarters and the three thirds, each with a small layout diagram.
  - The menu is styled from the tokens and works with the arrow keys, Enter and Escape.
  - Each choice runs the matching KWin shortcut action over D-Bus, asynchronously, because KGlobalAccel lives inside KWin. That's `Window Quick Tile Left/Right` for the halves, and the JadroOS Snap script's `jadro-snap-*` (T2.2) for quarters and thirds. Fill toggles maximize.
  - The menu is offered on the active window only, because those actions act on the active window and a decoration can't activate its window. A plain click on the green light still zooms any window.
  - A unit test fails if the snap script renames one of the actions.
 KWin can ask for this around windows that draw their own frame (client-side decorations). Then there's no title bar, no buttons, no outline and no corner clipping, only the shadow.
- **Light/dark:** follows the window's color scheme (KWin gives each decoration its window's palette). The shell's appearance switch applies the JadroOS color scheme for an explicit light or dark choice, so the decoration follows it (Phase 2 audit, finding 1).
- **Tokens:** every color and size comes from `desktop/design-system/cpp/jadro/tokens.h`, generated from `tokens.json` like `Tokens.qml`.

## Build and test

Needs `qt6-base`, `kdecoration`, `kcoreaddons`, `extra-cmake-modules`, `cmake` and `ninja` (all already in the dev VM). `wayland` (client library plus `wayland-scanner`) is optional and only used for the dev `jadro-fake-input` tool.

```sh
cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
cmake --build build/decoration
ctest --test-dir build/decoration --output-on-failure    # style tests: colors, title layout, lights, shadow
```

This is a standalone CMake project, not part of the root build, so its KDE dependencies don't leak into the rest of the tree. CI coverage is a separate job (Codex).

## See it in the nested session

```sh
desktop/compositor/decoration/dev/run-nested.sh          # light
desktop/compositor/decoration/dev/run-nested.sh --dark   # dark color scheme (from tokens.json)
```

The wrapper runs `tools/dev-nested.sh` with the plugin loaded straight from `build/decoration/plugins` (via `QT_PLUGIN_PATH`). It selects the decoration through a dev-only `kwinrc` layered in with `XDG_CONFIG_DIRS`. Nothing gets installed, and the host session isn't touched. It prints the command for opening test windows (`dev/TestWindow.qml`, arguments `"Title" [WIDTHxHEIGHT] [fixed] [frameless]`). `dev/csd-window.py` opens a GTK3 header-bar window (client-side decorations).

## Automated interaction test

```sh
desktop/compositor/decoration/dev/interaction-test.sh [--dark] [output-dir]
```

This drives the pointer in the nested session with `jadro-fake-input` (a dev-only client of KWin's fake-input protocol, built with the plugin, never installed). It arranges and reads windows with KWin scripts on the session's private D-Bus, and checks screenshot pixels. It prints PASS/FAIL for each item:

1. Inactive lights are gray.
2. Hovering an inactive window shows colors and glyphs, without activating it.
3. Active lights are colored with no glyph.
4. Zoom maximizes, and zoom again restores.
5. Minimize minimizes.
6. Dragging the right edge resizes.
7. On a fixed-size window the zoom light is gray, and clicking it does nothing.
8. Close closes the window.

It exits 1 on any failure. It needs a Wayland desktop session (like `dev-nested.sh`), `qdbus6` and `ffmpeg`.

## Snap test (T2.3)

```sh
desktop/compositor/decoration/dev/snap-test.sh [--dark] [output-dir]
```

It checks that hovering the green light opens the popup and that Escape closes it without changes. Each of the 10 layouts is picked with the keyboard and must give its exact geometry in KWin's work area. It also checks that Fill twice restores, that a plain click still maximizes, that there's no popup on an inactive window, and that the edge-drag preview (`desktop/compositor/outline/`) shows during a drag, with the window snapping to the left half on release.

### Manual checks (owner)

- **Fractional scaling (125%, 150%):** the nested windowed KWin stays at scale 1 here (`kwin_wayland --scale` and `kscreen-doctor` have no effect on it), so check this in the dev VM's real session or on the laptop. Things to look at: sharp light edges, centered glyphs, the hairline outline, and the corner shadow.
- **The real JadroOS session** after T1.6 selects this decoration by default.

## Files

| Path | What it is |
|---|---|
| `src/style.*` | Colors, metrics, title layout, traffic-light painting, shadow image. No KDecoration types, so it's unit-tested |
| `src/decoration.*`, `src/button.*` | The KDecoration3 `Decoration` and `DecorationButton` subclasses |
| `src/plugin.cpp`, `metadata.json` | Plugin factory and metadata |
| `tests/test_style.cpp` | Qt Test unit tests |
| `dev/` | Nested-session wrapper, dev `kwinrc`, dev kdeglobals writer (from the generated JadroOS color schemes), test windows (Qt and GTK CSD), interaction test |
| `dev/fake-input/` | `jadro-fake-input`: dev-only pointer and keyboard driver for the nested session (KWin fake input). It refuses any `WAYLAND_DISPLAY` other than a nested session's `<session-dir>/wayland`, so it can't inject into the real desktop |

## Not yet

- Making it the default in the real JadroOS session is T1.6 (Codex: `kwinrc` defaults). Installing system-wide comes with packaging (Phase 5).
- The snap-layout popup on hovering the green button is T2.3.
- There's no settings module (KCM). The look is fixed by the tokens.
