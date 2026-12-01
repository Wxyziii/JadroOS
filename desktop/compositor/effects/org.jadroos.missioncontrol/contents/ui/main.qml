// JadroOS Mission Control (T2.5): a KWin scene effect. Ctrl+Up (the reference's shortcut) or
// a three-finger swipe up opens it, the same again or a three-finger swipe down closes it.
// While a swipe is under way the windows follow the fingers. Each screen gets a ScreenView.
//
// Runs inside KWin: org.kde.kwin only exists there, so this file and ScreenView.qml are
// checked in the nested session; MissionControlView.qml and layout.js are unit-tested.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents
import JadroOS.DesignSystem

KWinComponents.SceneEffect {
    id: effect

    // 0: windows where they are, 1: Mission Control. Shared by every screen.
    property real activation: 0
    // Where activation is heading (an animation or a finished gesture).
    property bool open: false
    readonly property bool reduceMotion: effect.configuration.ReduceMotion === true
    // KWin's copy of the tokens never has reduceMotion set (that's the shell's); the effect's
    // own ReduceMotion setting stands for it here. KDE's animation speed scales the move
    // (Kirigami's longDuration is 200 ms at normal speed, 0 at "instant"); the Reduce motion
    // cross-fade keeps its own duration at "instant", since the shell sets that speed with it.
    readonly property real speed: Kirigami.Units.longDuration / 200
    readonly property int duration: reduceMotion
        ? (Math.round(Tokens.motion.fast * speed) || Tokens.motion.fast)
        : Math.round(Tokens.motion.window * speed)

    delegate: ScreenView {}

    // KWin runs its own copy of the tokens: dark follows the color scheme (as the edge-drag
    // preview does).
    SystemPalette {
        id: systemPalette
    }
    Binding {
        target: Tokens
        property: "dark"
        value: systemPalette.window.hslLightness < 0.5
    }

    NumberAnimation {
        id: animation
        target: effect
        property: "activation"
        duration: effect.duration
        easing.type: Easing.OutCubic
        onFinished: {
            if (!effect.open)
                effect.visible = false
        }
    }
    function animateTo(value: real) {
        animation.stop()
        animation.from = activation
        animation.to = value
        // Partway (after a swipe) the rest takes its share of the time.
        animation.duration = Math.round(effect.duration * Math.abs(value - activation))
        animation.start()
    }

    function show() {
        open = true
        visible = true
        animateTo(1)
    }
    function hide() {
        if (!visible)
            return
        open = false
        animateTo(0)
    }
    function toggle() {
        if (open)
            hide()
        else
            show()
    }

    KWinComponents.ShortcutHandler {
        name: "JadroOS Mission Control"
        text: "Mission Control"
        sequence: "Ctrl+Up"
        onActivated: effect.toggle()
    }

    // Three fingers up: the windows follow the swipe; letting go past the point opens, before
    // it goes back. Down does the reverse while it's open.
    KWinComponents.SwipeGestureHandler {
        id: swipeUp
        direction: KWinComponents.SwipeGestureHandler.Direction.Up
        fingerCount: 3
        onProgressChanged: {
            if (effect.open || progress <= 0)
                return
            animation.stop()
            effect.visible = true
            effect.activation = progress
        }
        onActivated: effect.show()
        onCancelled: {
            if (!effect.open)
                effect.hide()
        }
    }
    KWinComponents.SwipeGestureHandler {
        id: swipeDown
        direction: KWinComponents.SwipeGestureHandler.Direction.Down
        fingerCount: 3
        onProgressChanged: {
            if (!effect.open || progress <= 0)
                return
            animation.stop()
            effect.activation = 1 - progress
        }
        onActivated: effect.hide()
        onCancelled: {
            if (effect.open)
                effect.show()
        }
    }
}
