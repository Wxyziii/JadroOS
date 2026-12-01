#!/usr/bin/env python3
"""Write a dev session's kdeglobals from the generated JadroOS color scheme.

Apps, the decoration's window palette and KWin's own QML read it, so a nested session can be
shown in light or dark. The schemes are generated from tokens.json
(desktop/design-system/kde/, by generate_tokens.py); run-nested.sh also installs them so the
shell can switch between them.

    write-kdeglobals.py light|dark OUTPUT
"""
import sys
from pathlib import Path

SCHEMES = Path(__file__).resolve().parents[3] / "design-system" / "kde"


def main() -> int:
    if len(sys.argv) != 3 or sys.argv[1] not in ("light", "dark"):
        print(__doc__.strip().splitlines()[-1].strip(), file=sys.stderr)
        return 2
    mode, out = sys.argv[1], Path(sys.argv[2])
    out.write_text((SCHEMES / f"JadroOS{mode.title()}.colors").read_text())
    return 0


if __name__ == "__main__":
    sys.exit(main())
