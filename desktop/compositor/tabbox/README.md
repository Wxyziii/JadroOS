# Window switcher (Alt+Tab)

The JadroOS window switcher, a KWin task switcher theme in QML (KPackage `KWin/WindowSwitcher`, id `org.jadroos.switcher`). Owner: Claude. Ticket T2.1, acceptance UX-02.

KWin does the switching. With the session's settings (`[TabBox] ApplicationsMode=0`, `SwitchingMode=0`) it lists **every window, including several of the same app, most recent first**. It also handles the keys: Alt+Tab moves forward, Shift reverses, Escape cancels and keeps the original focus, and releasing Alt switches. The theme only draws:

- **Cells:** a centered panel with one cell per window. Each cell has a live preview, the app icon overlapping the preview's bottom edge, and a focus-ring highlight on the selected one.
- **Caption:** the selected window's title underneath.
- **Minimized windows:** their preview is dimmed and labeled "Minimized", so switching to them isn't a surprise. Switching to one restores it.
- **Many windows:** previews shrink and wrap into up to 8 columns within 90% of the screen width.
- **Pointer and arrow keys:** hovering or the arrow keys move the selection, and clicking a cell switches to it.
- **Light/dark** follows the color scheme's palette. KWin runs its own copy of the tokens, like the window decoration does.
- **Opaque panel:** the panel uses the opaque form of the popover material, because the session turns KWin's blur off.

| Path | What it is |
|---|---|
| `org.jadroos.switcher/metadata.json` | Package metadata |
| `org.jadroos.switcher/contents/ui/main.qml` | KWin glue: `KWin.TabBoxSwitcher`, the switcher window, `KWin.WindowThumbnail` previews, `Kirigami.Icon` icons. `org.kde.kwin` only exists inside KWin, so qmllint can't check this file |
| `org.jadroos.switcher/contents/ui/SwitcherView.qml` | Everything visible. Plain Qt Quick with pluggable preview and icon components, so it's linted and unit-tested |
| `tests/tst_switcher.qml` | Qt Quick tests for `SwitcherView` |
| `tests/nested/switcher-test.sh` | End-to-end test in the nested KWin session |

## Tests

```sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import desktop/design-system/qml -input desktop/compositor/tabbox/tests
/usr/lib/qt6/bin/qmllint --max-warnings 0 -I desktop/design-system/qml desktop/compositor/tabbox/org.jadroos.switcher/contents/ui/SwitcherView.qml

cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
desktop/compositor/tabbox/tests/nested/switcher-test.sh [--dark] [output-dir]
```

The nested test presses real Alt+Tab through KWin fake input (`jadro-fake-input`). It checks:

1. Alt+Tab goes to the previous window, and the switcher shows while Alt is held.
2. Tab walks most recent first.
3. Shift+Tab goes back one, and Alt+Shift+Tab goes to the least recent window.
4. Escape cancels and keeps the original focus.
5. Afterwards, keys reach the focused window, and no Tab or Escape leaks to other windows. Alt and Shift themselves reach the focused app before Tab completes the shortcut, as on any desktop.
6. Switching to a minimized window restores it.
7. The panel is opaque.

Alt+Tab needs KWin's global shortcuts, which `tools/dev-nested.sh` turns off. Until it has an option for them, the test runs a temporary copy of it without `--no-global-shortcuts` (`JADRO_DEV_NESTED` in the decoration's `dev/run-nested.sh`). The option is requested in #22.

## Using it

The decoration's `dev/run-nested.sh` already loads it, from the repo through `XDG_DATA_DIRS`, with the dev `kwinrc`. The real session needs, from Codex's session work:

- the theme installed where KWin finds it (`kwin/tabbox/org.jadroos.switcher` under a data directory);
- `[TabBox] LayoutName=org.jadroos.switcher` and `HighlightWindows=false`, so KWin doesn't raise the selected window over the switcher and dim the rest;
- `desktop/design-system/qml` on KWin's `QML_IMPORT_PATH`. Today `jadro-session` sets it only for Quickshell. These are requested in #22.
