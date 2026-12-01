"""Tests for tokens.json and generate_tokens.py. Run: python3 -m unittest discover -s desktop/design-system/tests"""
import copy
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

DS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DS))
import generate_tokens as gt  # noqa: E402

TOKENS = json.loads((DS / "tokens.json").read_text(encoding="utf-8"))


def _linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _rgba(css_hex: str):
    h = css_hex[1:]
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    a = int(h[6:8], 16) / 255 if len(h) == 8 else 1.0
    return r, g, b, a


def _over(fg: str, bg: str) -> str:
    """Composite a possibly translucent fg over an opaque bg; returns #RRGGBB."""
    fr, fg_, fb, fa = _rgba(fg)
    br, bg_, bb, _ = _rgba(bg)
    mix = [f * fa + b * (1 - fa) for f, b in ((fr, br), (fg_, bg_), (fb, bb))]
    return "#" + "".join(f"{round(c * 255):02x}" for c in mix)


def contrast(fg: str, bg: str) -> float:
    def lum(hexstr):
        r, g, b, _ = _rgba(hexstr)
        return 0.2126 * _linear(r) + 0.7152 * _linear(g) + 0.0722 * _linear(b)
    l1, l2 = sorted((lum(_over(fg, bg)), lum(bg)), reverse=True)
    return (l1 + 0.05) / (l2 + 0.05)


APPEARANCES = [(d, hc) for d in (False, True) for hc in (False, True)]


def color(name, dark, hc):
    return gt.resolve_color(TOKENS["color"][name], dark, hc)


class ContrastTests(unittest.TestCase):
    """WCAG targets from docs/design/desktop.md: 4.5:1 for normal text, 3:1 for UI parts."""

    def test_text_on_backgrounds(self):
        for dark, hc in APPEARANCES:
            target = 7.0 if hc else 4.5
            for text in ("label", "secondaryLabel"):
                for bg in ("windowBackground", "contentBackground", "underPageBackground"):
                    with self.subTest(text=text, bg=bg, dark=dark, hc=hc):
                        ratio = contrast(color(text, dark, hc), color(bg, dark, hc))
                        self.assertGreaterEqual(ratio, target, f"{ratio:.2f}")

    def test_text_on_opaque_materials(self):
        for dark in (False, True):
            base = "dark" if dark else "light"
            for name, variants in gt._named_items(TOKENS["material"], "material"):
                bg = variants[base][:7]  # reduceTransparency form; translucent form is checked on hardware
                with self.subTest(material=name, dark=dark):
                    self.assertGreaterEqual(contrast(color("label", dark, False), bg), 4.5)

    def test_accent_foreground_and_selection(self):
        for dark, hc in APPEARANCES:
            with self.subTest(dark=dark, hc=hc):
                self.assertGreaterEqual(
                    contrast(color("accentForeground", dark, hc), color("accent", dark, hc)), 4.5)
                if not hc:
                    self.assertGreaterEqual(
                        contrast(color("accentForeground", dark, hc), color("selection", dark, hc)), 4.5)

    def test_focus_ring_visible(self):
        for dark, hc in APPEARANCES:
            for bg in ("windowBackground", "contentBackground"):
                with self.subTest(dark=dark, hc=hc, bg=bg):
                    self.assertGreaterEqual(contrast(color("focusRing", dark, hc), color(bg, dark, hc)), 3.0)

    def test_status_colors_as_ui(self):
        for dark, hc in APPEARANCES:
            for name in ("accent", "destructive", "warning", "success"):
                with self.subTest(name=name, dark=dark, hc=hc):
                    self.assertGreaterEqual(contrast(color(name, dark, hc), color("contentBackground", dark, hc)), 3.0)


class ValidationTests(unittest.TestCase):
    def assertRejects(self, mutate, fragment):
        bad = copy.deepcopy(TOKENS)
        mutate(bad)
        with self.assertRaises(gt.TokenError) as ctx:
            gt.validate(bad)
        self.assertIn(fragment, str(ctx.exception))

    def test_real_tokens_are_valid(self):
        gt.validate(TOKENS)

    def test_missing_dark_value(self):
        self.assertRejects(lambda t: t["color"]["label"].pop("dark"), "color.label: missing 'dark'")

    def test_bad_hex(self):
        self.assertRejects(lambda t: t["color"]["label"].__setitem__("light", "#12345"), "not #RRGGBB")
        self.assertRejects(lambda t: t["color"]["label"].__setitem__("light", "red"), "not #RRGGBB")

    def test_unknown_variant(self):
        self.assertRejects(lambda t: t["color"]["label"].__setitem__("sepia", "#000000"), "unknown variant")

    def test_material_has_no_high_contrast_variant(self):
        self.assertRejects(lambda t: t["material"]["bar"].__setitem__("lightHighContrast", "#000000"),
                           "unknown variant")

    def test_bad_names(self):
        self.assertRejects(lambda t: t["spacing"].__setitem__("Big", 40), "lowerCamelCase")
        self.assertRejects(lambda t: t["spacing"].__setitem__("objectName", 40), "reserved")
        self.assertRejects(lambda t: t["color"].__setitem__("onSurface", {"light": "#000000", "dark": "#000000"}),
                           "signal handler")

    def test_bad_numbers(self):
        self.assertRejects(lambda t: t["radius"].__setitem__("small", -1), "must be positive")
        self.assertRejects(lambda t: t["spacing"].__setitem__("xs", 8.5), "whole number")
        self.assertRejects(lambda t: t["size"].__setitem__("hairline", True), "whole number")

    def test_bad_typography(self):
        self.assertRejects(lambda t: t["typography"]["styles"]["body"].__setitem__("weight", 450), "steps of 100")
        self.assertRejects(lambda t: t["typography"]["styles"]["body"].__setitem__("lineHeight", 10), ">= size")
        self.assertRejects(lambda t: t["typography"]["styles"]["body"].pop("lineHeight"), "exactly size")

    def test_bad_easing(self):
        self.assertRejects(lambda t: t["motion"]["easing"].__setitem__("standard", [0, 0, 1]), "[x1, y1, x2, y2]")
        self.assertRejects(lambda t: t["motion"]["easing"].__setitem__("standard", [1.5, 0, 1, 1]), "within 0..1")

    def test_missing_group(self):
        self.assertRejects(lambda t: t.pop("motion"), "missing top-level group 'motion'")


class GeneratorTests(unittest.TestCase):
    def test_color_order_conversion(self):
        self.assertEqual(gt.qml_color("#11223344"), '"#44112233"')
        self.assertEqual(gt.qml_color("#112233"), '"#ff112233"')
        self.assertEqual(gt.qml_color("#11223344", opaque=True), '"#ff112233"')

    def test_high_contrast_falls_back(self):
        variants = {"light": "#111111", "dark": "#222222", "darkHighContrast": "#333333"}
        self.assertEqual(gt.resolve_color(variants, False, True), "#111111")
        self.assertEqual(gt.resolve_color(variants, True, True), "#333333")

    def test_inter_tracking(self):
        self.assertLess(gt.inter_letter_spacing(26), 0)
        self.assertGreater(gt.inter_letter_spacing(10), 0)

    def test_output_is_deterministic(self):
        self.assertEqual(gt.generate(TOKENS), gt.generate(copy.deepcopy(TOKENS)))

    def test_committed_qml_is_up_to_date(self):
        self.assertEqual(gt.main(["--check"]), 0)

    def test_check_detects_stale_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            out, hdr = Path(tmp) / "Tokens.qml", Path(tmp) / "tokens.h"
            args = ["--output", str(out), "--cpp-output", str(hdr), "--scheme-dir", tmp]
            self.assertEqual(gt.main(args + ["--check"]), 1)  # missing
            self.assertEqual(gt.main(args), 0)
            self.assertEqual(gt.main(args + ["--check"]), 0)
            out.write_text(out.read_text() + "// edited\n")
            self.assertEqual(gt.main(args + ["--check"]), 1)
            self.assertEqual(gt.main(args), 0)
            hdr.write_text(hdr.read_text() + "// edited\n")
            self.assertEqual(gt.main(args + ["--check"]), 1, "a stale C++ header is detected too")

    def test_cpp_header_matches_tokens(self):
        hdr = gt.generate_cpp(TOKENS)
        self.assertIn("namespace Jadro::Tokens", hdr)
        self.assertIn(f"inline constexpr int large = {TOKENS['radius']['large']};", hdr)
        self.assertIn(f"{gt._cpp_rgba(TOKENS['color']['label']['dark'])}, // label", hdr)
        # Every color appears once per appearance set
        for name, _ in gt._named_items(TOKENS["color"], "color"):
            self.assertEqual(hdr.count(f"// {name}\n"), 4, name)

    def test_kde_color_schemes(self):
        for scheme_id, _, dark in gt.SCHEMES:
            with self.subTest(scheme=scheme_id):
                text = gt.generate_color_scheme(TOKENS, scheme_id, scheme_id, dark)
                self.assertIn(f"ColorScheme={scheme_id}\n", text)
                base = "dark" if dark else "light"
                window = gt._kde_rgb(TOKENS["color"]["windowBackground"][base], "#000000")
                label = gt._kde_rgb(TOKENS["color"]["label"][base], "#000000")
                self.assertIn(f"[Colors:Window]\nBackgroundNormal={window}\n", text)
                self.assertIn(f"ForegroundNormal={label}\n", text)
                self.assertIn(f"activeBackground={window}\n", text, "title bars match the window")
        # Translucent fills are blended over the window background, not made opaque as is.
        self.assertEqual(gt._kde_rgb("#00000080", "#FFFFFF"), "127,127,127")

    def test_cpp_rgba(self):
        self.assertEqual(gt._cpp_rgba("#FF000080"), "{255, 0, 0, 128}")
        self.assertEqual(gt._cpp_rgba("#00FF00"), "{0, 255, 0, 255}")

    def test_invalid_source_exits_2(self):
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "tokens.json"
            src.write_text("{ not json")
            result = subprocess.run([sys.executable, str(DS / "generate_tokens.py"), "--source", str(src),
                                     "--output", str(Path(tmp) / "T.qml"), "--cpp-output", str(Path(tmp) / "t.h")],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 2)
            self.assertIn("tokens:", result.stderr)


if __name__ == "__main__":
    unittest.main()
