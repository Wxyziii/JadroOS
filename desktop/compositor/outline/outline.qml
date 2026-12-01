// KWin's quick-tile / edge-drag outline, JadroOS style (T2.3). KWin loads this file instead of
// its own when kwinrc has [Outline] QmlPath=<this file>. KWin sets the `outline` context
// property (active, geometry, unifiedGeometry, visualParentGeometry); org.kde.kwin and the
// context property only exist inside KWin, so qmllint can't check this file (OutlineView is).
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import JadroOS.DesignSystem

Window {
    id: window

    flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
    color: "transparent"
    x: outline.unifiedGeometry.x
    y: outline.unifiedGeometry.y
    width: outline.unifiedGeometry.width
    height: outline.unifiedGeometry.height
    visible: outline.active

    // KWin runs its own copy of the tokens: dark follows the color scheme, reduce motion follows
    // KDE's animation speed (Kirigami's durations are 0 when animations are off; the shell's
    // Reduce motion sets that speed to instant).
    SystemPalette {
        id: systemPalette
    }
    Binding {
        target: Tokens
        property: "dark"
        value: systemPalette.window.hslLightness < 0.5
    }
    Binding {
        target: Tokens
        property: "reduceMotion"
        value: Kirigami.Units.longDuration === 0
    }

    function local(r) {
        return Qt.rect(r.x - outline.unifiedGeometry.x, r.y - outline.unifiedGeometry.y, r.width, r.height)
    }

    onVisibleChanged: {
        if (visible)
            view.show(local(outline.geometry), local(outline.visualParentGeometry))
    }
    Connections {
        target: outline
        function onUnifiedGeometryChanged() {
            if (window.visible)
                view.jump(window.local(outline.geometry))
        }
        function onGeometryChanged() {
            if (window.visible)
                view.show(window.local(outline.geometry), Qt.rect(0, 0, 0, 0))
        }
    }

    OutlineView {
        id: view
        anchors.fill: parent
        animate: !Tokens.reduceMotion
        // KDE's animation speed scales the grow, like KWin's own animations (longDuration is
        // 200 ms at normal speed).
        duration: Math.round(Tokens.motion.normal * Kirigami.Units.longDuration / 200)
    }
}
