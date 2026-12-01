# Edge-drag snapping preview

What KWin shows while a window is dragged to a screen edge or corner (T2.3): a rounded frame tinted with the accent color, over the area the window will take. With animations on, it grows from the window's current frame for `motion.normal` scaled by KDE's animation speed. It follows the color scheme for dark mode, and KDE's animation speed for reduce motion: at "instant" it appears at the target at once. The shell's Reduce motion sets that speed (KWin runs its own copy of the tokens).

KWin draws its quick-tile outline from a QML file it looks up in the data directories, set as `kwinrc` `[Outline] QmlPath=<data-relative path>`. JadroOS ships:

| File | What it is |
|---|---|
| `outline.qml` | The file KWin loads. It binds KWin's `outline` context property (`active`, `geometry`, `unifiedGeometry`, `visualParentGeometry`). These only exist inside KWin, so qmllint can't check this file |
| `OutlineView.qml` | The frame and its animation. Plain Qt Quick: linted and unit-tested |
| `tests/tst_outline.qml` | Qt Quick tests |

```sh
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import desktop/design-system/qml -input desktop/compositor/outline/tests
```

The decoration's `dev/run-nested.sh` installs both files as `kwin/outline/jadroos/` in a temporary data directory and sets `QmlPath=kwin/outline/jadroos/outline.qml`. `dev/snap-test.sh` checks the preview during a real edge drag. In the real session, Codex's session work installs them and sets `QmlPath`, along with `QML_IMPORT_PATH` for KWin (#22).
