// What the bottom bar draws: a rounded material panel.
// Kept free of Quickshell types so Qt Quick Test can load it.
import QtQuick
import JadroOS.DesignSystem

Rectangle {
    id: surface
    // Room for one row of Dock icons. While the bar is empty its width holds four icon slots.
    readonly property int placeholderSlots: 4

    implicitHeight: Tokens.size.dockIcon + 2 * Tokens.spacing.xs
    implicitWidth: placeholderSlots * Tokens.size.dockIcon + (placeholderSlots + 1) * Tokens.spacing.xs
    radius: Tokens.radius.xlarge
    color: Tokens.material.dock
    border.width: Tokens.size.hairline
    border.color: Tokens.color.separator

    Accessible.role: Accessible.ToolBar
    Accessible.name: qsTr("Dock")
}
