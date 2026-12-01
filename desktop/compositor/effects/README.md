# KWin effects

- [Minimize to Dock (T2.4)](#minimize-to-dock-t24)
- [Mission Control (T2.5)](#mission-control-t25)

## Minimize to Dock (T2.4)

A minimized window pours into its Dock icon in the Genie style, the reference's default, and a restored one comes back out of it.

| | |
|---|---|
| Normally | KWin's **Magic Lamp** effect, set to `motion.duration.window` (400 ms). It warps the window into the icon rectangle the Dock publishes. The owner chose it after trying it against a plain scale (T2.4 review). A script effect can't bend a window, and KDE maintains Magic Lamp, so it keeps working across KWin updates |
| No Dock icon | The shell's own windows, or no Dock running: Magic Lamp warps the window toward the mouse pointer |
| Reduce motion | The shell swaps in `org.jadroos.minimize`, which cross-fades in place for 150 ms (`motion.duration.fast`). The shell also sets KDE's animation speed to instant; the fade keeps its 150 ms there |
| KDE's animation speed | KWin runs a duration set in Magic Lamp's config as is, so the shell writes it scaled: 400 ms times the speed, 0 (off) at "instant". It rereads the speed when kdeglobals reports a change (`CompositorSettings.qml`) |

### `org.jadroos.minimize`

JadroOS's own effect (JS). The session runs it only while Reduce motion is on, where it cross-fades. Without Reduce motion it does the reference's **Scale** style instead: the window shrinks into its Dock icon. It's kept as a tested alternative to Magic Lamp.

| | |
|---|---|
| Duration | 400 ms (`motion.duration.window`) for Scale, 150 ms (`motion.duration.fast`) for the cross-fade |
| Curve | OutCubic both ways: it moves at once and settles softly. Script effects only take fixed curves, not springs |
| Into a Dock icon | No fade: the window shrinks to fit inside the icon and, since the Dock is drawn above windows, ends up behind it |
| One timeline | Everything a transition changes is one `animate()` call. A fade in a call of its own ran on its own timeline, ended before the move and showed the window again for the rest of the way (seen in the nested session) |
| Interrupted | Restoring during a minimize, or the other way round, plays the running animation backwards from where it is |
| No Dock icon | Shrinks toward the bottom center of the screen, fading out on the same timeline |
| Overview effects | Left alone while a full-screen effect (Overview, later Mission Control) is active |

How the pieces connect:

- **Icon positions:** the Dock (`desktop/shell/BottomBar.qml`, `DockData.publishIconGeometry`) tells KWin where each window's icon is through KDE's task model (`requestPublishDelegateGeometry`), for every window of the icon's app. KWin exposes it to the effect as `window.iconGeometry`. With a Dock on several screens, KWin uses the nearest one. The Dock republishes when icons move (magnification, apps added, at most every 100 ms) and when windows come and go.
- **Which effect:** the shell (`desktop/shell/CompositorSettings.qml`) writes the choice to `kwinrc`:
  - `[Plugins] magiclampEnabled` and `org.jadroos.minimizeEnabled`, so it holds when KWin restarts.
  - `[Effect-org.jadroos.minimize] ReduceMotion`.

  The session sets `[Effect-magiclamp] AnimationDuration` from the design
  token. The shell switches effects only in managed profiles. It uses
  `kwriteconfig6` for the preference and `dbus-send` to unload competing
  effects before reloading the chosen one. Over IPC, `appearance minimizeEffect` and `appearance compositorReduceMotion` report what KWin was last given.

| File | What it is |
|---|---|
| `org.jadroos.minimize/metadata.json` | KPackage `KWin/Effect`, exclusive category `minimize` (only one of Squash, Magic Lamp and this one runs at a time) |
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

The decoration's `dev/run-nested.sh` makes `org.jadroos.minimize` available from the repo and enables Magic Lamp in its `kwinrc`. The test checks:
- **Effects:** Magic Lamp is the minimize effect, set to the token's duration times KDE's animation speed. Reduce motion swaps in the cross-fade effect and sets the speed to instant; turning it off brings Magic Lamp back and restores the speed. At "instant" without Reduce motion, Magic Lamp is off.
- **Icons:** KWin's icon rectangle equals the Dock icon, for an unpinned app (test windows), a pinned app (System Settings) and two windows of one app.
- **Movement:** with Magic Lamp, mid-way frames show less of the window and closer to its icon, and it never reappears on its way in. Clicking the Dock icon brings it back to its exact place.
- **Interrupted minimize:** the window turns around without disappearing or jumping.
- **No Dock icon:** the shell's About window warps toward the pointer and hides.
- **Reduce motion:** the window fades in place.

The Scale style of `org.jadroos.minimize` is covered by the unit tests only.

It slows animations 20× by default so screenshots catch them mid-way. Set `JADRO_TEST_ANIMATION_FACTOR` for a shorter or longer capture run. That's KDE's animation speed, which the shell turns into Magic Lamp's duration setting. In the nested session KWin only paints, and so only advances animations, when a frame is asked for, which a hidden nested window rarely gets. So the test screenshots until it sees the state it's looking for instead of waiting on the clock. Real speed can only be judged in the real session.

Not covered: several monitors (KWin picks the nearest Dock), fractional scaling, the Dock auto-hiding (not built yet).

The [production session](../../../platform/session/README.md#minimize-to-dock-and-existing-profiles) supplies the defaults and migration:
- **Installs** the package as `kwin/effects/org.jadroos.minimize`.
- **Sets the defaults:** `[Plugins] magiclampEnabled=true`, `org.jadroos.minimizeEnabled=false`, `squashEnabled=false`, and `[Effect-magiclamp] AnimationDuration=400`. The shell keeps these in line with its Reduce motion setting.
- **Runs** the unit tests in CI.

## Mission Control (T2.5)

`org.jadroos.missioncontrol`, a KWin scene effect in QML. It shows every window of the current space side by side, below a spaces bar that previews every space. The Dock stays visible at the bottom.

| | |
|---|---|
| Open, close | `Ctrl+Up`, as on the reference, toggles it. A three-finger swipe up opens it and a swipe down closes it, and the windows follow the fingers while the swipe is under way. `Escape` and clicking an empty area also close it |
| Windows | Laid out without overlapping, roughly where they are (top ones stay on top, left ones on the left), and never larger than the window itself (`layout.js`). They move there from where they are, for `motion.duration.window` (400 ms), scaled by KDE's animation speed |
| Choose a window | Click it, or use the arrow keys and then `Enter` or `Space`. The selection has a focus ring and the window's name below it, as does hover |
| Spaces | Click a preview to switch to that space and close. `Ctrl+Left`/`Ctrl+Right` show the previous or next space and stay open. **+** adds a space. Hovering a preview shows **×**, which removes it (not the last one); KWin moves its windows to a remaining space |
| Move a window | Drag it onto a space's preview |
| Shows | What Alt+Tab would on this screen, minimized windows excepted (they're in the Dock) |
| Reduce motion | The windows cross-fade in place for 150 ms (`motion.duration.fast`) instead of moving (also at KDE's "instant" speed, which the shell's Reduce motion sets). The shell writes `kwinrc` `[Effect-org.jadroos.missioncontrol] ReduceMotion` and asks KWin to reload the effect (`CompositorSettings.qml`) |
| Dark | Follows the color scheme, as the edge-drag preview does |

| File | What it is |
|---|---|
| `metadata.json` | KPackage `KWin/Effect`, `declarativescript` |
| `contents/ui/main.qml` | The scene effect: shortcut, swipe gestures, the open/close animation |
| `contents/ui/ScreenView.qml` | One screen, connected to KWin: windows and spaces as plain lists, and the actions done in KWin |
| `contents/ui/MissionControlView.qml` | What you see and use. Plain Qt Quick, with KWin's window thumbnails and the wallpaper plugged in as components; unit-tested |
| `contents/ui/layout.js` | Window layout and arrow-key neighbors; unit-tested |
| `contents/config/main.xml` | Its setting (`ReduceMotion`) |
| `../missioncontrol-tests/` | Unit tests for the layout and the view |

`main.qml` and `ScreenView.qml` use `org.kde.kwin`, which only exists inside KWin, so qmllint can't check them; the nested test exercises them.

Two choices that differ from KWin's own effects:
- **Wallpaper and Dock:** the effect draws them as window thumbnails of the shell's own surfaces. KWin's `DesktopBackground` crashed KWin 6.8.3 when used here, and it would only show desktop-type windows anyway.
- **Dock clicks:** the Dock is a picture here, so the effect answers clicks itself from the icon rectangles the Dock publishes to KWin (`window.iconGeometry`, see Minimize to Dock). Clicking a running app's icon opens its top window, restoring it if minimized and switching space if needed, and closes Mission Control. Pinned apps that aren't running have no rectangle in KWin, so a click there closes Mission Control as on empty space. There's no hover magnification in Mission Control.

```sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import desktop/design-system/qml -input desktop/compositor/effects/missioncontrol-tests
desktop/compositor/effects/tests/nested/missioncontrol-test.sh [--dark] [output-dir]
```

The unit tests have their own folder because they need the design-system import path. CI's step for `effects/tests` runs without it; the CI step for this folder is requested in #35.

The nested test opens Mission Control with the real `Ctrl+Up` and finds three colored test windows in screenshots. It checks:
- **Layout:** the windows are apart, below the spaces bar and above the Dock, and they travel there from where they were.
- **Choosing windows:** arrows and `Enter`, clicking, `Escape`, and `Ctrl+Up` again.
- **Spaces:** adding one, dragging a window onto it, `Ctrl+Right`, clicking a preview, and removing a space.
- **Dock:** clicking an app's Dock icon opens its (minimized) window and closes Mission Control.
- **Reduce motion:** windows are never seen mid-way.

It slows KDE's animations 4× from the start (`JADRO_ANIMATION_FACTOR` in `run-nested.sh`), and asks KWin whether the effect is active. The test enables Ctrl+Up in the private nested session with `JADRO_NESTED_GLOBAL_SHORTCUTS=1`.

Not covered by tests:
- **The three-finger swipe:** KWin's fake input has no touchpad gestures. It needs a manual check on hardware with a touchpad.
- **Several monitors:** each screen gets its own view, but this is untested.
- **Fractional scaling.**
