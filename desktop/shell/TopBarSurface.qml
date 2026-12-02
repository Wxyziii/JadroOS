// What the top bar draws: a material strip with a hairline underneath.
// Kept free of Quickshell types so Qt Quick Test can load it.
import QtQuick
import JadroOS.DesignSystem

GlassSurface {
    id: surface
    edges: false
    implicitHeight: Tokens.size.menuBarHeight
    color: Tokens.material.bar

    Accessible.role: Accessible.MenuBar
    Accessible.name: qsTr("Menu bar")

    Rectangle {
        id: hairline
        objectName: "hairline"
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Tokens.size.hairline
        color: Tokens.color.separator
    }
}
