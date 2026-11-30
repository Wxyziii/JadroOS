# Window decoration

The JadroOS KWin window decoration, a C++ KDecoration3 plugin with the id `org.jadroos.decoration`. Owner: Claude. Ticket T1.4.

- **Buttons:** traffic lights on the left, always in the order close, minimize, zoom (maximize). The user's KDE button-layout setting is ignored on purpose.
- **Glyphs:** hovering over the lights shows the glyphs (×, −, +) on all three.
- **Inactive windows:** the lights turn gray and the title dims; hovering brings the colors back.
- **Disabled actions:** an action the window can't do (for example zoom on a fixed-size window) shows a gray dot with no glyph.
- **Title:** centered on the whole window. When it's too wide it moves right of the buttons, then gets elided. It never overlaps the lights.
- **Shape:** rounded corners (`Tokens.radius.large`) and a hairline outline. KWin rounds the content's bottom corners from the decoration's border radius. Maximized windows have square corners and no outline.
- **Shadow:** soft, from `Tokens.shadow.window` for the active window and the smaller `shadow.popover` for inactive windows. The shadow color is `color.shadow`.
- **Light/dark:** follows the window's color scheme (KWin gives each decoration its window's palette). The shell's appearance switch (T1.1) and the system color scheme are tied together later (T1.6/T4.7).
- **Tokens:** every color and size comes from `desktop/design-system/cpp/jadro/tokens.h`, generated from `tokens.json` like `Tokens.qml`.

## Build and test

Needs `qt6-base`, `kdecoration`, `kcoreaddons`, `extra-cmake-modules`, `cmake` and `ninja` (all already in the dev VM).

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

The wrapper runs `tools/dev-nested.sh` with the plugin loaded straight from `build/decoration/plugins` (via `QT_PLUGIN_PATH`). It selects the decoration through a dev-only `kwinrc` layered in with `XDG_CONFIG_DIRS`. Nothing gets installed, and the host session isn't touched. It prints the command for opening test windows (`dev/TestWindow.qml`, arguments `"Title" [WIDTHxHEIGHT] [fixed]`).

## Files

| Path | What it is |
|---|---|
| `src/style.*` | Colors, metrics, title layout, traffic-light painting, shadow image. No KDecoration types, so it's unit-tested |
| `src/decoration.*`, `src/button.*` | The KDecoration3 `Decoration` and `DecorationButton` subclasses |
| `src/plugin.cpp`, `metadata.json` | Plugin factory and metadata |
| `tests/test_style.cpp` | Qt Test unit tests |
| `dev/` | Nested-session wrapper, dev `kwinrc`, dev color scheme writer, test window |

## Not yet

- Making it the default in the real JadroOS session is T1.6 (Codex: `kwinrc` defaults). Installing system-wide comes with packaging (Phase 5).
- The snap-layout popup on hovering the green button is T2.3.
- There's no settings module (KCM). The look is fixed by the tokens.
