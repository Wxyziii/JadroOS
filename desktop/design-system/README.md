# Design system

The single source of truth for how JadroOS looks. Owner: Claude.

| Part | Ticket | Phase |
|---|---|---|
| `tokens.json`: colors (light/dark, high contrast), materials, radii, spacing, sizes, typography, shadows, motion | T0.7 | 0 |
| Generated `Tokens.qml` singleton used by shell, KWin QML and apps | T0.7 | 0 |
| Theme generator: tokens to Kvantum (Qt apps), GTK3 theme, GTK4 color CSS | T4.7 (Codex) | 4 |
| Original icons, cursor, sounds | T4.8 | 4 |
| Shared app components (sidebar, toolbar, lists, forms, sheets) | T6.1 | 6 |

Real macOS is the visual reference ([references](../../docs/design/references.md), [desktop design](../../docs/design/desktop.md)). Only original or properly licensed assets; no Apple fonts, icons or wallpapers; no third-party macOS-lookalike KDE themes as sources.

## Files

| Path | What it is |
|---|---|
| `tokens.json` | The tokens. **Edit this**, never `Tokens.qml` |
| `generate_tokens.py` | Validates `tokens.json` and writes `Tokens.qml`, `cpp/jadro/tokens.h` and the KDE color schemes (Python stdlib only) |
| `qml/JadroOS/DesignSystem/` | QML module `JadroOS.DesignSystem` with the generated `Tokens` singleton (committed, so the shell runs without a build step) |
| `kde/JadroOSLight.colors`, `kde/JadroOSDark.colors` | KDE color schemes with the token colors (translucent fills blended over the window background). The shell applies one when its appearance is set to light or dark, so apps and window decorations match. Palette only: Qt/GTK styling is T4.7. Generated and committed; the session installs them in `color-schemes/` |
| `cpp/jadro/tokens.h` | The same tokens as a dependency-free C++ header (`Jadro::Tokens`), for KWin plugins such as the window decoration. Generated and committed like `Tokens.qml` |
| `tests/` | Python tests (validation, WCAG contrast, generator) and a Qt Quick test of the singleton |
| `preview/TokenSheet.qml` | Swatch sheet for eyeballing the tokens |

## Changing a token

```sh
$EDITOR desktop/design-system/tokens.json
python3 desktop/design-system/generate_tokens.py          # regenerate Tokens.qml, tokens.h and the color schemes
python3 -m unittest discover -s desktop/design-system/tests
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner \
    -import desktop/design-system/qml -input desktop/design-system/tests/tst_tokens.qml
```

`python3 desktop/design-system/generate_tokens.py --check` exits 1 if `Tokens.qml`, `tokens.h` or a color scheme is stale (for CI). The contrast tests fail if a color change drops text below 4.5:1 (7:1 in high contrast) or UI parts and the focus ring below 3:1.

## Using the tokens in QML

Add `desktop/design-system/qml` to the import path (`-I`, `QML_IMPORT_PATH`, or the shell's import setup), then:

```qml
import JadroOS.DesignSystem

Rectangle {
    color: Tokens.material.bar
    radius: Tokens.radius.medium
    Text {
        color: Tokens.color.label
        font: Tokens.text.body.font
    }
    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.motion.normal
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.motion.standard
        }
    }
}
```

| Group | Access | Notes |
|---|---|---|
| Appearance switches | `Tokens.dark`, `.highContrast`, `.reduceMotion`, `.reduceTransparency`, `.blurBehind` | Writable; the shell sets them from settings. Everything else follows. `blurBehind` stays false in the JadroOS session (KWin's blur is off) |
| Colors | `Tokens.color.<name>` | Semantic names (`label`, `windowBackground`, `accent`…), never "blue" or "gray3". High contrast falls back to the normal value where no override exists |
| Materials | `Tokens.material.bar/dock/popover/sidebar` | Translucent tints for blurred surfaces; opaque with reduceTransparency or highContrast. `popover` (over windows) is also opaque without `blurBehind` |
| Radius, spacing, size | `Tokens.radius.medium`, `Tokens.spacing.m`, `Tokens.size.menuBarHeight` | Logical pixels |
| Type | `Tokens.text.<style>.font`, `.lineHeight` | macOS text-style ramp (`largeTitle` … `caption`) |
| Shadows | `Tokens.shadow.<name>.offsetY/.blur`, color `Tokens.color.shadow` | |
| Motion | `Tokens.motion.fast/normal/slow` (ms), `.standard/.decelerate/.accelerate` (bezier) | Durations are 0 with reduceMotion; moving things should cross-fade instead |

Token names are lowerCamelCase and may not start with `on` (QML would read them as signal handlers); the generator rejects bad names.

## Font

**Inter** (by Rasmus Andersson), SIL Open Font License 1.1: free to use, bundle and redistribute, including in an OS image; the font may not be sold on its own and modified versions can't use the reserved name. Source: <https://github.com/rsms/inter>. Arch package: `inter-font`. Chosen over Noto Sans because its UI-oriented metrics, tabular figures and size-dependent tracking are closest to the reference's system UI look. Letter spacing comes from Inter's published dynamic-metrics formula, computed by the generator.

Fallbacks: Noto Sans, then the fontconfig `sans-serif`. Monospace: JetBrains Mono (OFL 1.1, `ttf-jetbrains-mono`), then Noto Sans Mono. Fonts are not committed to the repo; they come from packages (the session/ISO package list adds them in Phase 1/5).
