pragma ComponentBehavior: Bound
// The confirmation and notice dialog for session actions (Restart, Shut Down, Log Out, failures).
// Plain Qt Quick (no Quickshell types) so it can be unit-tested; shell.qml shows it in an
// overlay window.
//
// The main button has focus and Return presses it; Escape cancels (or dismisses a notice);
// Tab, Left and Right move between the buttons. Nothing can be pressed for armDelay ms after the
// dialog appears or its content changes, so a key still held (or a double click) from the menu
// can't confirm it by accident.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: dialog

    property string title
    property string message
    property string confirmText: qsTr("OK")
    // Empty: no Cancel button (a notice).
    property string cancelText: ""
    property int armDelay: 500
    readonly property bool armed: !armTimer.running

    signal confirmed()
    signal cancelled()

    implicitWidth: 300
    implicitHeight: column.implicitHeight + 2 * Tokens.spacing.l

    Accessible.role: Accessible.AlertMessage
    Accessible.name: title
    Accessible.description: message

    // Restart the arming delay and focus the main button.
    function arm() {
        armTimer.restart()
        confirmButton.forceActiveFocus()
    }
    function button(name: string): Item {
        return name === "confirmButton" ? confirmButton : name === "cancelButton" ? cancelButton : null
    }
    function pressConfirm() {
        if (armed)
            confirmed()
    }
    function pressCancel() {
        if (!armed)
            return
        if (cancelText.length > 0)
            cancelled()
        else
            confirmed()
    }

    onTitleChanged: arm()
    onMessageChanged: arm()

    Timer {
        id: armTimer
        interval: dialog.armDelay
    }

    Keys.onEscapePressed: event => {
        if (!event.isAutoRepeat)
            pressCancel()
    }

    opacity: 0
    Component.onCompleted: {
        opacity = 1
        arm()
    }
    Behavior on opacity {
        NumberAnimation {
            duration: Tokens.motion.fast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.motion.decelerate
        }
    }

    GlassSurface {
        anchors.fill: parent
        radius: Tokens.radius.large
        color: Tokens.material.popover
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width - 2 * Tokens.spacing.l
        spacing: Tokens.spacing.xs

        JadroMark {
            objectName: "mark"
            anchors.horizontalCenter: parent.horizontalCenter
            width: 48
            height: 48
            color: Tokens.color.label
        }
        Item {
            width: 1
            height: Tokens.spacing.xxs
        }
        Text {
            objectName: "title"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: dialog.title
            color: Tokens.color.label
            font: Tokens.text.headline.font
        }
        Text {
            objectName: "message"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: text.length > 0
            text: dialog.message
            // Gray text is too faint when something dark or busy is behind the glass.
            color: Tokens.blurBehind ? Tokens.color.label : Tokens.color.secondaryLabel
            font: Tokens.text.callout.font
            lineHeight: Tokens.text.callout.lineHeight
            lineHeightMode: Text.FixedHeight
        }
        Item {
            width: 1
            height: Tokens.spacing.xs
        }
        Row {
            id: buttons
            width: parent.width
            spacing: Tokens.spacing.xs
            readonly property real buttonWidth: dialog.cancelText.length > 0 ? (width - spacing) / 2 : width

            DialogButton {
                id: cancelButton
                objectName: "cancelButton"
                visible: dialog.cancelText.length > 0
                width: buttons.buttonWidth
                text: dialog.cancelText
                onPressed: dialog.pressCancel()
                KeyNavigation.right: confirmButton
                KeyNavigation.tab: confirmButton
                KeyNavigation.backtab: confirmButton
            }
            DialogButton {
                id: confirmButton
                objectName: "confirmButton"
                width: buttons.buttonWidth
                text: dialog.confirmText
                isDefault: true
                onPressed: dialog.pressConfirm()
                KeyNavigation.left: cancelButton.visible ? cancelButton : null
                KeyNavigation.tab: cancelButton.visible ? cancelButton : null
                KeyNavigation.backtab: cancelButton.visible ? cancelButton : null
            }
        }
    }
}
