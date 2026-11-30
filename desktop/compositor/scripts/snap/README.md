# JadroOS Snap

This KWin script adds keyboard layouts and group restoration. It uses KWin's
work area, so keyboard-snapped windows leave room for the shell's panels.
KWin still handles Meta+Arrow quick tiling and edge dragging, including
the drag preview. T2.3 adds the green-button layout popup.

| Shortcut | Layout or action ID |
|---|---|
| Meta+Alt+1 | Top-left quarter (`jadro-snap-top-left`) |
| Meta+Alt+2 | Top-right quarter (`jadro-snap-top-right`) |
| Meta+Alt+3 | Bottom-left quarter (`jadro-snap-bottom-left`) |
| Meta+Alt+4 | Bottom-right quarter (`jadro-snap-bottom-right`) |
| Meta+Alt+5 | Left third (`jadro-snap-left-third`) |
| Meta+Alt+6 | Center third (`jadro-snap-center-third`) |
| Meta+Alt+7 | Right third (`jadro-snap-right-third`) |
| Meta+Alt+S | Save a group (`jadro-snap-save`) |
| Meta+Alt+R | Restore the saved group (`jadro-snap-restore`) |

The action IDs are registered under KWin in KGlobalAccel. The layout actions
operate on the active window. Shortcuts can be changed in the JadroOS
KGlobalAccel profile.

Saving records the last group of snapped windows on the active output and
workspace. This includes windows snapped with KWin's native tiles and the
quarter/third actions above. Restore on that output and workspace places the
surviving windows back in their saved positions, unminimizes them, and returns
focus to the previously focused group member if it remains. Positions adapt
to a change in the work area. Closed windows and windows moved to another
output or workspace are skipped. The group lasts for the current KWin session.

## Dev VM installation

From the repository root, run as the desktop user:

```bash
kpackagetool6 --type KWin/Script --install desktop/compositor/scripts/snap
```

Use `--upgrade` in place of `--install` for an existing package. A fresh
JadroOS config has the script enabled. If your JadroOS config already exists,
log out of JadroOS before enabling the script in that profile:

```bash
profile=$(platform/session/install-defaults)
kwriteconfig6 --file "$profile/kwinrc" --group Plugins --key org.jadroos.snapEnabled true
```

Then log into JadroOS. The package is available to the user, and its
metadata keeps it disabled by default for stock Plasma.

## Nested test

From a Wayland session in the Arch dev VM, build the decoration and its
pointer driver, then run the script on a private nested session:

```bash
cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
cmake --build build/decoration
mkdir -p out
desktop/compositor/scripts/snap/tests/nested-smoke.sh "$PWD/out/snap-group.png"
```

The test installs the package in a temporary data directory, runs the registered
shortcuts via KGlobalAccel, drags a window to the edge with the dev pointer
driver, and verifies group restoration and closed-window handling.
