#!/usr/bin/env python3
"""Write a minimal kdeglobals color scheme from tokens.json (dev testing only).

Apps and the decoration's window palette read it, so a nested session can be shown in
light or dark. The real theme generator (tokens to Kvantum/GTK/KDE schemes) is T4.7.

    write-kdeglobals.py light|dark OUTPUT
"""
import json
import sys
from pathlib import Path

TOKENS = Path(__file__).resolve().parents[3] / "design-system" / "tokens.json"


def rgb(css_hex: str) -> str:
    h = css_hex[1:7]
    return ",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def main() -> int:
    if len(sys.argv) != 3 or sys.argv[1] not in ("light", "dark"):
        print(__doc__.strip().splitlines()[-1].strip(), file=sys.stderr)
        return 2
    mode, out = sys.argv[1], Path(sys.argv[2])
    c = {k: v[mode] for k, v in json.loads(TOKENS.read_text())["color"].items()}
    groups = {
        "Window": ("windowBackground", "label"),
        "View": ("contentBackground", "label"),
        "Button": ("windowBackground", "label"),
        "Header": ("windowBackground", "label"),
        "Tooltip": ("contentBackground", "label"),
        "Selection": ("selection", "accentForeground"),
    }
    lines = ["[General]", f"ColorScheme=JadroOS{mode.title()}Dev", ""]
    for group, (bg, fg) in groups.items():
        lines += [f"[Colors:{group}]",
                  f"BackgroundNormal={rgb(c[bg])}", f"BackgroundAlternate={rgb(c[bg])}",
                  f"ForegroundNormal={rgb(c[fg])}", f"ForegroundInactive={rgb(c['secondaryLabel'])}",
                  f"DecorationFocus={rgb(c['accent'])}", f"DecorationHover={rgb(c['accent'])}", ""]
    lines += ["[WM]", f"activeBackground={rgb(c['windowBackground'])}", f"activeForeground={rgb(c['label'])}",
              f"inactiveBackground={rgb(c['windowBackground'])}", f"inactiveForeground={rgb(c['tertiaryLabel'])}", ""]
    out.write_text("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
