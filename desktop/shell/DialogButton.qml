// A push button for shell dialogs. The default button is filled with the accent color.
// Return, Enter and Space press the focused button; the focus ring shows keyboard focus.
import QtQuick
import JadroOS.DesignSystem

Rectangle {
    id: button

    property string text
    property bool isDefault: false
    // Pressing does nothing (and the button looks dimmed).
    property bool enabledForInput: true

    signal pressed()

    implicitWidth: Math.max(80, label.implicitWidth + 2 * Tokens.spacing.m)
    implicitHeight: Tokens.size.targetMinimum + Tokens.spacing.xxs
    radius: Tokens.radius.small
    activeFocusOnTab: true
    opacity: enabledForInput ? 1 : 0.5
    color: isDefault ? (mouse.pressed ? Qt.darker(Tokens.color.accent, 1.15) : Tokens.color.accent)
         : mouse.pressed ? Tokens.color.controlFillPressed
         : mouse.containsMouse ? Tokens.color.controlFillHover
         : Tokens.color.controlFill
    border.width: isDefault ? 0 : Tokens.size.hairline
    border.color: Tokens.color.separator

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: activate()

    function activate() {
        if (enabledForInput)
            pressed()
    }

    // A held key repeats: only a fresh press counts.
    function keyActivate(event: KeyEvent) {
        if (!event.isAutoRepeat)
            activate()
    }
    Keys.onReturnPressed: event => keyActivate(event)
    Keys.onEnterPressed: event => keyActivate(event)
    Keys.onSpacePressed: event => keyActivate(event)

    Rectangle {
        objectName: "focusRing"
        anchors.fill: parent
        anchors.margins: -Tokens.size.focusRingWidth
        radius: parent.radius + Tokens.size.focusRingWidth
        color: "transparent"
        border.width: Tokens.size.focusRingWidth
        border.color: Tokens.color.focusRing
        visible: button.activeFocus
    }

    Text {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width - 2 * Tokens.spacing.xs)
        text: button.text
        elide: Text.ElideRight
        color: button.isDefault ? Tokens.color.accentForeground : Tokens.color.label
        font: button.isDefault ? Tokens.text.headline.font : Tokens.text.body.font
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.activate()
    }
}
