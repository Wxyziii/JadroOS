// Edge-drag snapping preview (T2.3): a rounded, accent-tinted frame where the dragged window
// will land. Plain Qt Quick so it's unit-tested; outline.qml feeds it KWin's geometry.
import QtQuick
import JadroOS.DesignSystem

Item {
    id: view

    // Animate moves between targets (off for reduce motion), taking `duration` ms.
    property bool animate: true
    property int duration: Tokens.motion.normal
    readonly property alias frame: frameRect

    // Show the frame at `target`; if `origin` is a real rectangle (the window's current frame)
    // and animation is on, grow it from there. Both in this item's coordinates.
    function show(target: rect, origin: rect) {
        frameRect.moving = false
        if (animate && origin.width > 0 && origin.height > 0)
            setFrame(origin)
        else
            setFrame(target)
        frameRect.moving = animate
        setFrame(target)
    }
    // Jump to `target` without animating (the window moved under us).
    function jump(target: rect) {
        frameRect.moving = false
        setFrame(target)
        frameRect.moving = animate
    }
    function setFrame(r: rect) {
        frameRect.x = r.x
        frameRect.y = r.y
        frameRect.width = r.width
        frameRect.height = r.height
    }

    Rectangle {
        id: frameRect
        objectName: "frame"
        property bool moving: false
        // A small inset so the preview reads as a window, not a screen edge.
        radius: Tokens.radius.large
        color: Qt.rgba(Tokens.color.accent.r, Tokens.color.accent.g, Tokens.color.accent.b, 0.18)
        border.width: 2
        border.color: Qt.rgba(Tokens.color.accent.r, Tokens.color.accent.g, Tokens.color.accent.b, 0.65)

        Behavior on x { enabled: frameRect.moving; NumberAnimation { duration: view.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.motion.decelerate } }
        Behavior on y { enabled: frameRect.moving; NumberAnimation { duration: view.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.motion.decelerate } }
        Behavior on width { enabled: frameRect.moving; NumberAnimation { duration: view.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.motion.decelerate } }
        Behavior on height { enabled: frameRect.moving; NumberAnimation { duration: view.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Tokens.motion.decelerate } }
    }
}
