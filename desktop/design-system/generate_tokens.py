#!/usr/bin/env python3
"""Generate the Tokens.qml singleton, the C++ tokens header and the KDE color schemes from tokens.json.

    python3 desktop/design-system/generate_tokens.py           # write every output
    python3 desktop/design-system/generate_tokens.py --check   # fail if any is stale

The C++ header (for KWin plugins such as the window decoration) has no dependencies. The KDE
color schemes (kde/JadroOSLight.colors, kde/JadroOSDark.colors) give apps, window decorations
and KWin's own QML the token colors; the shell applies one when its appearance is set to light
or dark. They cover the palette only; Qt/GTK styling is the theme generator's (T4.7).

Only the standard library is used, so this runs anywhere (CI, dev VM) without setup.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_SOURCE = HERE / "tokens.json"
DEFAULT_OUTPUT = HERE / "qml" / "JadroOS" / "DesignSystem" / "Tokens.qml"
DEFAULT_CPP_OUTPUT = HERE / "cpp" / "jadro" / "tokens.h"
DEFAULT_SCHEME_DIR = HERE / "kde"
SCHEMES = (("JadroOSLight", "JadroOS Light", False), ("JadroOSDark", "JadroOS Dark", True))

VARIANTS = ("light", "dark", "lightHighContrast", "darkHighContrast")
# Materials drawn over windows (menus, labels, captions): opaque unless the compositor blurs.
MATERIAL_VARIANTS = ("light", "dark", "lightGlass", "darkGlass")
FLOATING_MATERIALS = ("popover",)
HEX_RE = re.compile(r"^#(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$")
NAME_RE = re.compile(r"^[a-z][A-Za-z0-9]*$")
# Names that would clash with QtObject/QML members or keywords in the generated file.
RESERVED = {"objectName", "parent", "data", "children", "color", "font", "property",
            "signal", "function", "readonly", "default", "required", "component",
            "on", "as", "import", "pragma", "enum", "id", "family", "size", "weight",
            "lineHeight", "letterSpacing", "offsetY", "blur"}

# Inter's dynamic metrics (https://rsms.me/inter/dynmetrics/): tracking in em = a + b * e^(c * size).
INTER_A, INTER_B, INTER_C = -0.0223, 0.185, -0.1745


class TokenError(ValueError):
    pass


def inter_letter_spacing(size: float) -> float:
    """Letter spacing in logical pixels for a given font size, from Inter's formula."""
    return round(size * (INTER_A + INTER_B * math.exp(INTER_C * size)), 2)


def qml_color(css_hex: str, opaque: bool = False) -> str:
    """#RRGGBB[AA] (CSS order) -> #AARRGGBB (Qt order), lower case."""
    h = css_hex[1:].lower()
    rgb, alpha = h[:6], (h[6:] if len(h) == 8 else "ff")
    return f'"#{"ff" if opaque else alpha}{rgb}"'


def _require(cond: bool, msg: str) -> None:
    if not cond:
        raise TokenError(msg)


def _check_name(name: str, where: str) -> None:
    _require(isinstance(name, str) and NAME_RE.match(name) is not None,
             f"{where}: '{name}' must be lowerCamelCase letters/digits")
    _require(name not in RESERVED, f"{where}: '{name}' is a reserved name")
    _require(re.match(r"^on[A-Z]", name) is None,
             f"{where}: '{name}' would read as a QML signal handler; don't start names with 'on'")


def _check_hex(value, where: str) -> None:
    _require(isinstance(value, str) and HEX_RE.match(value) is not None,
             f"{where}: '{value}' is not #RRGGBB or #RRGGBBAA")


def _check_number_map(data: dict, group: str, *, allow_zero: bool = False, names: bool = True) -> None:
    _require(isinstance(data, dict) and data, f"{group}: must be a non-empty object")
    for name, value in data.items():
        if names:
            _check_name(name, group)
        _require(isinstance(value, int) and not isinstance(value, bool), f"{group}.{name}: must be a whole number")
        _require(value > 0 or (allow_zero and value == 0), f"{group}.{name}: must be positive")


def _named_items(data: dict, group: str):
    """Items of a token group, skipping its free-text 'about' note."""
    _require(isinstance(data, dict), f"{group}: must be an object")
    return [(k, v) for k, v in data.items() if k != "about"]


def validate(tokens: dict) -> None:
    """Raise TokenError with a precise message if tokens.json is malformed."""
    _require(isinstance(tokens, dict), "top level must be an object")
    _require(tokens.get("version") == 1, "version: expected 1")
    for key in ("color", "material", "radius", "spacing", "size", "typography", "shadow", "motion"):
        _require(key in tokens, f"missing top-level group '{key}'")

    for group in ("color", "material"):
        items = _named_items(tokens[group], group)
        _require(items, f"{group}: must not be empty")
        for name, variants in items:
            _check_name(name, group)
            where = f"{group}.{name}"
            _require(isinstance(variants, dict), f"{where}: must be an object")
            for required in ("light", "dark"):
                _require(required in variants, f"{where}: missing '{required}'")
            allowed = VARIANTS if group == "color" else MATERIAL_VARIANTS
            for variant, value in variants.items():
                _require(variant in allowed, f"{where}: unknown variant '{variant}'")
                _check_hex(value, f"{where}.{variant}")

    _check_number_map(tokens["radius"], "radius")
    _check_number_map(tokens["spacing"], "spacing")
    _check_number_map(tokens["size"], "size")

    typo = tokens["typography"]
    for key in ("family", "monoFamily"):
        _require(isinstance(typo.get(key), str) and typo[key], f"typography.{key}: must be a font name")
    for key in ("fallbacks", "monoFallbacks"):
        _require(isinstance(typo.get(key), list) and all(isinstance(f, str) for f in typo[key]),
                 f"typography.{key}: must be a list of font names")
    styles = typo.get("styles")
    _require(isinstance(styles, dict) and styles, "typography.styles: must be a non-empty object")
    for name, style in styles.items():
        _check_name(name, "typography.styles")
        where = f"typography.styles.{name}"
        _require(isinstance(style, dict) and set(style) == {"size", "weight", "lineHeight"},
                 f"{where}: needs exactly size, weight, lineHeight")
        _check_number_map(style, where, names=False)
        _require(style["weight"] % 100 == 0 and 100 <= style["weight"] <= 900,
                 f"{where}.weight: must be 100..900 in steps of 100")
        _require(style["lineHeight"] >= style["size"], f"{where}.lineHeight: must be >= size")

    for name, shadow in _named_items(tokens["shadow"], "shadow"):
        _check_name(name, "shadow")
        _require(isinstance(shadow, dict) and set(shadow) == {"offsetY", "blur"},
                 f"shadow.{name}: needs exactly offsetY, blur")
        _check_number_map(shadow, f"shadow.{name}", allow_zero=True, names=False)

    motion = tokens["motion"]
    _check_number_map(motion.get("duration"), "motion.duration")
    easing = motion.get("easing")
    _require(isinstance(easing, dict) and easing, "motion.easing: must be a non-empty object")
    all_motion = list(motion["duration"]) + list(easing)
    _require(len(all_motion) == len(set(all_motion)), "motion: duration and easing names must differ")
    for name, curve in easing.items():
        _check_name(name, "motion.easing")
        _require(isinstance(curve, list) and len(curve) == 4
                 and all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in curve),
                 f"motion.easing.{name}: must be [x1, y1, x2, y2]")
        _require(0 <= curve[0] <= 1 and 0 <= curve[2] <= 1,
                 f"motion.easing.{name}: x1 and x2 must be within 0..1")


def resolve_color(variants: dict, dark: bool, high_contrast: bool) -> str:
    """The CSS hex for one appearance; high contrast falls back to the base light/dark value."""
    base = "dark" if dark else "light"
    if high_contrast:
        return variants.get(base + "HighContrast", variants[base])
    return variants[base]


def _num(v) -> str:
    return repr(float(v)).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)


def generate(tokens: dict) -> str:
    validate(tokens)
    colors = _named_items(tokens["color"], "color")
    materials = _named_items(tokens["material"], "material")
    typo = tokens["typography"]
    shadows = _named_items(tokens["shadow"], "shadow")
    durations = tokens["motion"]["duration"]
    easings = tokens["motion"]["easing"]

    out: list[str] = []
    w = out.append
    w("// GENERATED FILE. Do not edit by hand.")
    w("// Source: desktop/design-system/tokens.json")
    w("// Regenerate: python3 desktop/design-system/generate_tokens.py")
    w("pragma Singleton")
    w("import QtQuick")
    w("")
    w("QtObject {")
    w("    id: root")
    w("")
    w("    // Appearance switches. The shell sets these from user settings.")
    w("    property bool dark: false")
    w("    property bool highContrast: false")
    w("    property bool reduceMotion: false")
    w("    property bool reduceTransparency: false")
    w("    // Whether the compositor blurs what is behind translucent surfaces. The shell")
    w("    // sets it once KWin's blur runs; without blur, floating materials are opaque.")
    w("    property bool blurBehind: false")
    w("")
    w("    // Fonts")
    w(f'    readonly property string fontFamily: "{typo["family"]}"')
    w(f'    readonly property list<string> fontFallbacks: {json.dumps(typo["fallbacks"])}')
    w(f'    readonly property string monoFontFamily: "{typo["monoFamily"]}"')
    w(f'    readonly property list<string> monoFontFallbacks: {json.dumps(typo["monoFallbacks"])}')
    w("")

    # Inline component types: give every group a typed shape so qmllint can check member access.
    w("    component ColorSet: QtObject {")
    for name, _ in colors:
        w(f"        required property color {name}")
    w("    }")
    w("    component MaterialSet: QtObject {")
    for name, _ in materials:
        w(f"        required property color {name}")
    w("    }")
    for comp, group in (("RadiusSet", "radius"), ("SpacingSet", "spacing"), ("SizeSet", "size")):
        w(f"    component {comp}: QtObject {{")
        for name in tokens[group]:
            w(f"        readonly property int {name}: {tokens[group][name]}")
        w("    }")
    w("    component TextStyle: QtObject {")
    w("        required property string family")
    w("        required property int size")
    w("        required property int weight")
    w("        required property int lineHeight")
    w("        required property real letterSpacing")
    w("        readonly property font font: Qt.font({ family: family, pixelSize: size, weight: weight, letterSpacing: letterSpacing })")
    w("    }")
    w("    component TextStyleSet: QtObject {")
    for name in typo["styles"]:
        w(f"        required property TextStyle {name}")
    w("    }")
    w("    component Shadow: QtObject {")
    w("        required property int offsetY")
    w("        required property int blur")
    w("    }")
    w("    component ShadowSet: QtObject {")
    for name, _ in shadows:
        w(f"        required property Shadow {name}")
    w("    }")
    w("    component MotionSet: QtObject {")
    w("        // Durations in ms (0 when reduceMotion is on)")
    for name in durations:
        w(f"        required property int {name}")
    w("        // Cubic bezier curves for easing.type: Easing.BezierSpline")
    for name in easings:
        w(f"        required property list<real> {name}")
    w("    }")
    w("")

    # Public API
    w("    readonly property ColorSet color: root.highContrast")
    w("        ? (root.dark ? root._darkHighContrastColors : root._lightHighContrastColors)")
    w("        : (root.dark ? root._darkColors : root._lightColors)")
    w("    readonly property MaterialSet material: root.dark ? root._darkMaterials : root._lightMaterials")
    w("    readonly property RadiusSet radius: RadiusSet {}")
    w("    readonly property SpacingSet spacing: SpacingSet {}")
    w("    readonly property SizeSet size: SizeSet {}")
    w("    readonly property TextStyleSet text: TextStyleSet {")
    for name, style in typo["styles"].items():
        ls = inter_letter_spacing(style["size"])
        w(f"        {name}: TextStyle {{ family: root.fontFamily; size: {style['size']}; "
          f"weight: {style['weight']}; lineHeight: {style['lineHeight']}; letterSpacing: {_num(ls)} }}")
    w("    }")
    w("    readonly property ShadowSet shadow: ShadowSet {")
    for name, s in shadows:
        w(f"        {name}: Shadow {{ offsetY: {s['offsetY']}; blur: {s['blur']} }}")
    w("    }")
    w("    readonly property MotionSet motion: MotionSet {")
    for name, ms in durations.items():
        w(f"        {name}: root.reduceMotion ? 0 : {ms}")
    for name, c in easings.items():
        curve = ", ".join(_num(v) for v in list(c) + [1, 1])
        w(f"        {name}: [{curve}]")
    w("    }")
    w("")

    # Concrete appearance sets
    for label, dark, hc in (("_lightColors", False, False), ("_darkColors", True, False),
                            ("_lightHighContrastColors", False, True),
                            ("_darkHighContrastColors", True, True)):
        w(f"    readonly property ColorSet {label}: ColorSet {{")
        for name, variants in colors:
            w(f"        {name}: {qml_color(resolve_color(variants, dark, hc))}")
        w("    }")
    w("    // Materials turn opaque with reduceTransparency or highContrast; floating ones (over")
    w("    // windows) also without blurBehind, so windows never show through. Layout never changes.")
    for label, base in (("_lightMaterials", "light"), ("_darkMaterials", "dark")):
        w(f"    readonly property MaterialSet {label}: MaterialSet {{")
        for name, variants in materials:
            cond = "root.reduceTransparency || root.highContrast"
            if name in FLOATING_MATERIALS:
                cond += " || !root.blurBehind"
            clear = qml_color(variants[base])
            glass = variants.get(base + "Glass")
            if glass:
                clear = f"root.blurBehind ? {qml_color(glass)} : {clear}"
            w(f"        {name}: ({cond}) ? {qml_color(variants[base], opaque=True)} : {clear}")
        w("    }")
    w("}")
    return "\n".join(out) + "\n"


def _cpp_rgba(css_hex: str) -> str:
    h = css_hex[1:]
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    a = int(h[6:8], 16) if len(h) == 8 else 255
    return f"{{{r}, {g}, {b}, {a}}}"


def generate_cpp(tokens: dict) -> str:
    """A dependency-free C++17 header with the same values as Tokens.qml."""
    validate(tokens)
    colors = _named_items(tokens["color"], "color")
    materials = _named_items(tokens["material"], "material")
    typo = tokens["typography"]

    out: list[str] = []
    w = out.append
    w("// GENERATED FILE. Do not edit by hand.")
    w("// Source: desktop/design-system/tokens.json")
    w("// Regenerate: python3 desktop/design-system/generate_tokens.py")
    w("#pragma once")
    w("")
    w("#include <cstdint>")
    w("")
    w("namespace Jadro::Tokens")
    w("{")
    w("")
    w("// 8-bit RGBA, straight (not premultiplied) alpha.")
    w("struct Rgba {")
    w("    std::uint8_t r, g, b, a;")
    w("};")
    w("")
    w("struct ColorSet {")
    for name, _ in colors:
        w(f"    Rgba {name};")
    w("};")
    w("")
    for label, dark, hc in (("light", False, False), ("dark", True, False),
                            ("lightHighContrast", False, True), ("darkHighContrast", True, True)):
        w(f"inline constexpr ColorSet {label}Colors{{")
        for name, variants in colors:
            w(f"    {_cpp_rgba(resolve_color(variants, dark, hc))}, // {name}")
        w("};")
    w("")
    w("// Colors for one appearance; high contrast falls back to the normal value where none is set.")
    w("constexpr const ColorSet &colors(bool dark, bool highContrast = false)")
    w("{")
    w("    if (highContrast) {")
    w("        return dark ? darkHighContrastColors : lightHighContrastColors;")
    w("    }")
    w("    return dark ? darkColors : lightColors;")
    w("}")
    w("")
    w("// Translucent material tints; make them opaque (a = 255) for reduce transparency.")
    w("struct MaterialSet {")
    for name, _ in materials:
        w(f"    Rgba {name};")
    w("};")
    for base in ("light", "dark"):
        w(f"inline constexpr MaterialSet {base}Materials{{")
        for name, variants in materials:
            w(f"    {_cpp_rgba(variants[base])}, // {name}")
        w("};")
    w("")
    for ns, group in (("Radius", "radius"), ("Spacing", "spacing"), ("Size", "size")):
        w(f"namespace {ns}")
        w("{")
        for name, value in tokens[group].items():
            w(f"inline constexpr int {name} = {value};")
        w("}")
        w("")
    w("struct Shadow {")
    w("    int offsetY;")
    w("    int blur;")
    w("};")
    w("namespace Shadows")
    w("{")
    for name, s in _named_items(tokens["shadow"], "shadow"):
        w(f"inline constexpr Shadow {name}{{{s['offsetY']}, {s['blur']}}};")
    w("}")
    w("")
    w("namespace Motion")
    w("{")
    w("// Durations in ms; use 0 when reduce motion is on.")
    for name, ms in tokens["motion"]["duration"].items():
        w(f"inline constexpr int {name} = {ms};")
    w("}")
    w("")
    w("struct TextStyle {")
    w("    int size; // logical px")
    w("    int weight; // 100..900")
    w("    int lineHeight; // logical px")
    w("    double letterSpacing; // logical px")
    w("};")
    w(f'inline constexpr const char *fontFamily = "{typo["family"]}";')
    w(f'inline constexpr const char *monoFontFamily = "{typo["monoFamily"]}";')
    w("namespace Text")
    w("{")
    for name, st in typo["styles"].items():
        ls = _num(inter_letter_spacing(st["size"]))
        if "." not in ls:
            ls += ".0"
        w(f"inline constexpr TextStyle {name}{{{st['size']}, {st['weight']}, {st['lineHeight']}, {ls}}};")
    w("}")
    w("")
    w("} // namespace Jadro::Tokens")
    return "\n".join(out) + "\n"


def _kde_rgb(css_hex: str, over: str) -> str:
    """"r,g,b" for a KDE scheme; a translucent color is blended over the `over` color."""
    h, b = css_hex[1:], over[1:]
    alpha = int(h[6:8], 16) / 255 if len(h) == 8 else 1.0
    return ",".join(str(round(int(h[i:i + 2], 16) * alpha + int(b[i:i + 2], 16) * (1 - alpha)))
                    for i in (0, 2, 4))


def generate_color_scheme(tokens: dict, scheme_id: str, name: str, dark: bool) -> str:
    """A KDE color scheme (.colors) from the token colors for one appearance."""
    colors = dict(_named_items(tokens["color"], "color"))
    window = resolve_color(colors["windowBackground"], dark, False)
    c = {key: _kde_rgb(resolve_color(variants, dark, False), window) for key, variants in colors.items()}
    groups = {  # KDE color group: (background, alternate background, foreground)
        "Window": ("windowBackground", "windowBackground", "label"),
        "View": ("contentBackground", "underPageBackground", "label"),
        "Button": ("controlFill", "controlFillHover", "label"),
        "Header": ("windowBackground", "windowBackground", "label"),
        "Tooltip": ("contentBackground", "contentBackground", "label"),
        "Selection": ("selection", "selection", "accentForeground"),
        "Complementary": ("windowBackground", "windowBackground", "label"),
    }
    out = [f"# Generated from desktop/design-system/tokens.json by generate_tokens.py; do not edit.",
           "[General]", f"ColorScheme={scheme_id}", f"Name={name}", ""]
    for group, (bg, alt, fg) in groups.items():
        out += [f"[Colors:{group}]",
                f"BackgroundNormal={c[bg]}", f"BackgroundAlternate={c[alt]}",
                f"ForegroundNormal={c[fg]}",
                f"ForegroundInactive={c['secondaryLabel']}",
                f"ForegroundActive={c['accent']}", f"ForegroundLink={c['accent']}",
                f"ForegroundVisited={c['accent']}", f"ForegroundNegative={c['destructive']}",
                f"ForegroundNeutral={c['warning']}", f"ForegroundPositive={c['success']}",
                f"DecorationFocus={c['focusRing']}", f"DecorationHover={c['accent']}", ""]
    out += ["[WM]",
            f"activeBackground={c['windowBackground']}", f"activeForeground={c['label']}",
            f"activeBlend={c['windowBackground']}",
            f"inactiveBackground={c['windowBackground']}", f"inactiveForeground={c['tertiaryLabel']}",
            f"inactiveBlend={c['windowBackground']}"]
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="Tokens.qml path")
    parser.add_argument("--cpp-output", type=Path, default=DEFAULT_CPP_OUTPUT, help="C++ header path")
    parser.add_argument("--scheme-dir", type=Path, default=DEFAULT_SCHEME_DIR, help="KDE color scheme directory")
    parser.add_argument("--check", action="store_true", help="exit 1 if an output is out of date")
    args = parser.parse_args(argv)

    try:
        tokens = json.loads(args.source.read_text(encoding="utf-8"))
        outputs = [(args.output, generate(tokens)), (args.cpp_output, generate_cpp(tokens))]
        outputs += [(args.scheme_dir / f"{scheme_id}.colors", generate_color_scheme(tokens, scheme_id, name, dark))
                    for scheme_id, name, dark in SCHEMES]
    except (OSError, json.JSONDecodeError, TokenError) as exc:
        print(f"tokens: {exc}", file=sys.stderr)
        return 2

    if args.check:
        stale = [path for path, text in outputs
                 if not path.exists() or path.read_text(encoding="utf-8") != text]
        for path in stale:
            print(f"tokens: {path} is out of date; run generate_tokens.py", file=sys.stderr)
        if stale:
            return 1
        print("tokens: Tokens.qml, tokens.h and the KDE color schemes are up to date")
        return 0

    for path, text in outputs:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        print(f"tokens: wrote {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
