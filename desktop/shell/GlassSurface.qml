// A glass panel: the material's tint, and, while the compositor blurs what is behind it, a light
// sheen at the top and a bright rim inside a thin dark outline. Without blur (or with reduced
// transparency or high contrast) it is the plain material with a hairline border.
// Plain Qt Quick, so it can be unit-tested. The host window asks the compositor for the blur.
import QtQuick
import JadroOS.DesignSystem

Rectangle {
    id: glass

    // Off: no rim and no outline (the menu bar, which touches the screen edges).
    property bool edges: true
    readonly property bool clear: Tokens.blurBehind && !Tokens.reduceTransparency && !Tokens.highContrast

    border.width: edges ? Tokens.size.hairline : 0
    border.color: clear ? Tokens.color.glassOutline : Tokens.color.separator

    Rectangle {
        objectName: "sheen"
        anchors.fill: parent
        anchors.margins: glass.border.width
        radius: Math.max(0, glass.radius - glass.border.width)
        visible: glass.clear
        gradient: Gradient {
            GradientStop { position: 0; color: Tokens.color.glassSheen }
            GradientStop { position: 0.5; color: "transparent" }
            GradientStop { position: 1; color: glass.edges ? Qt.alpha(Tokens.color.glassSheen, Tokens.color.glassSheen.a / 2) : "transparent" }
        }
        border.width: glass.edges ? Tokens.size.hairline : 0
        border.color: Tokens.color.glassRim
    }
}
