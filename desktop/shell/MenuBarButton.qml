// One top-level entry in the menu bar: the JadroOS mark (system menu) or a text entry
// (the app menu; global menus join in T4.5).
import QtQuick
import JadroOS.DesignSystem

Item {
    id: button

    property string text
    property bool bold: false
    // Draw the JadroOS mark instead of the text (the text stays the accessible name).
    property bool mark: false
    // Its menu is open.
    property bool open: false
    // Focus came from the keyboard: show the focus ring.
    property bool keyboardFocus: false

    signal activated()

    implicitWidth: (mark ? logo.width + Tokens.spacing.xxs : label.implicitWidth) + 2 * Tokens.spacing.xs
    implicitHeight: Tokens.size.menuBarHeight
    activeFocusOnTab: true

    Accessible.role: Accessible.MenuItem
    Accessible.name: text
    Accessible.onPressAction: activated()

    Rectangle {
        id: highlight
        objectName: "highlight"
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        radius: Tokens.radius.small
        color: button.open ? Tokens.color.controlFillPressed
             : mouse.containsMouse ? Tokens.color.controlFillHover
             : "transparent"
    }

    Rectangle {
        id: focusRing
        objectName: "focusRing"
        anchors.fill: highlight
        anchors.margins: -1
        radius: Tokens.radius.small + 1
        color: "transparent"
        border.width: 2
        border.color: Tokens.color.focusRing
        visible: button.activeFocus && button.keyboardFocus
    }

    JadroMark {
        id: logo
        objectName: "mark"
        anchors.centerIn: parent
        width: 15
        height: 15
        visible: button.mark
        color: Tokens.color.label
    }

    Text {
        id: label
        anchors.centerIn: parent
        visible: !button.mark
        text: button.text
        color: Tokens.color.label
        font: button.bold ? Tokens.text.headline.font : Tokens.text.body.font
        elide: Text.ElideRight
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.activated()
    }
}
