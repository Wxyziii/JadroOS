# KWin effects

## Minimize to Dock (T2.4): `org.jadroos.minimize`

A minimized window shrinks into its Dock icon and a restored one grows back out of it. This matches the reference's **Scale** minimize effect, not Genie: KWin's script effects can scale, move and fade a window but not bend it. Genie would need a C++ effect built against the exact KWin version.

Motion follows Apple's guidance (brief, interruptible, optional):

| | |
|---|---|
| Duration | 200 ms (`motion.duration.normal`), scaled by KDE's global animation speed |
| Curve | OutCubic both ways: moves at once and settles softly, close to a critically damped spring. Script effects only take fixed curves, not springs |
| Into a Dock icon | No fade: the window shrinks to fit inside the icon and, since the Dock is drawn above windows, ends up behind it |
| One timeline | Everything a transition changes is one `animate()` call. A fade in a call of its own ran on its own timeline, ended before the move and showed the window again for the rest of the way (seen in the nested session; the nested test now checks the window never reappears) |
| Interrupted | Restoring during a minimize, or the other way round, plays the running animation backwards from where it is |
| No Dock icon | The shell's own windows, or no Dock running: shrinks toward the bottom center of the screen, fading out on the same timeline |
| Reduce motion | A 150 ms cross-fade in place (`motion.duration.fast`) |
| Animations off | KDE's animation speed at "instant": no animation |
| Overview effects | Left alone while a full-screen effect (Overview, later Mission Control) is active |

How the pieces connect:

- **Icon positions:** the Dock (`desktop/shell/BottomBar.qml`, `DockData.publishIconGeometry`) tells KWin where each window's icon is through KDE's task model (`requestPublishDelegateGeometry`), for every window of the icon's app. KWin exposes it to the effect as `window.iconGeometry`. With a Dock on several screens, KWin uses the nearest one. The Dock republishes when icons move (magnification, apps added, at most every 100 ms) and when windows come and go.
- **Reduce motion:** the shell (`desktop/shell/CompositorSettings.qml`) writes it to `kwinrc` `[Effect-org.jadroos.minimize] ReduceMotion` with `kwriteconfig6`, then asks KWin to reload the effect (`org.kde.kwin.Effects.reconfigureEffect`) with `dbus-send`. `quickshell ipc ... call appearance compositorReduceMotion` reports the value KWin was last given.

| File | What it is |
|---|---|
| `org.jadroos.minimize/metadata.json` | KPackage `KWin/Effect`, exclusive category `minimize` (replaces KWin's Squash and Magic Lamp) |
| `org.jadroos.minimize/contents/code/main.js` | The effect |
| `org.jadroos.minimize/contents/config/main.xml` | Its setting (`ReduceMotion`) |
| `tests/tst_minimize.qml` | Unit tests: runs `main.js` against stand-ins for KWin's effect API |
| `tests/nested/minimize-test.sh` | Test in the nested KWin session (below) |
| `tests/nested/find-color.py` | Finds a window in a screenshot (by its fill color, or by difference from another screenshot) |

```sh
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input desktop/compositor/effects/tests
```

`QML_XHR_ALLOW_FILE_READ` lets the test read `main.js` and `tokens.json` from disk.

### Nested session test

```sh
cmake -S desktop/compositor/decoration -B build/decoration -G Ninja && cmake --build build/decoration
desktop/compositor/effects/tests/nested/minimize-test.sh [--dark] [output-dir]
```

The decoration's `dev/run-nested.sh` loads the effect from the repo. The test checks:
- **Icons:** KWin's icon rectangle equals the Dock icon, for an unpinned app (test windows), a pinned app (System Settings) and two windows of one app.
- **Movement:** mid-way frames show the window smaller and closer to its icon, it never reappears on its way in, and the restore grows back out of it.
- **Interrupted minimize:** the window turns around without disappearing or jumping.
- **No Dock icon:** the shell's About window shrinks toward the bottom center.
- **Reduce motion:** the window fades in place.

It slows animations 20× (KDE's animation speed in the session's own config) so screenshots catch them mid-way. In the nested session KWin only paints, and so only advances animations, when a frame is asked for, which a hidden nested window rarely gets. So the test screenshots until it sees the state it's looking for instead of waiting on the clock. Real speed can only be judged in the real session.

Not covered: several monitors (KWin picks the nearest Dock), fractional scaling, the Dock auto-hiding (not built yet).

In the real session, Codex's session work (#30) installs the package as `kwin/effects/org.jadroos.minimize`, enables it (`[Plugins] org.jadroos.minimizeEnabled=true`, `squashEnabled=false`, `magiclampEnabled=false`) and runs the unit tests in CI.
