// Contents of the fallback "About <App>" window. Plain Qt Quick so it can be unit-tested.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: about

    property string name
    property string appId
    property bool isSystem: false

    signal closeRequested()

    implicitWidth: 320
    implicitHeight: column.implicitHeight + 2 * Tokens.spacing.l

    Keys.onEscapePressed: closeRequested()

    Rectangle {
        anchors.fill: parent
        color: Tokens.color.windowBackground
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width - 2 * Tokens.spacing.l
        spacing: Tokens.spacing.xs

        Text {
            objectName: "name"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: about.name
            color: Tokens.color.label
            font: Tokens.text.title2.font
            elide: Text.ElideRight
        }
        Text {
            objectName: "detail"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: about.isSystem ? qsTr("Desktop preview") : (about.appId.length > 0 ? about.appId : qsTr("No app id"))
            color: Tokens.color.secondaryLabel
            font: Tokens.text.callout.font
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: about.isSystem ? qsTr("JadroOS is in early development.")
                                 : qsTr("This app doesn't provide its own About window.")
            color: Tokens.color.secondaryLabel
            font: Tokens.text.footnote.font
        }
        Item {
            width: 1
            height: Tokens.spacing.xs
        }
        Rectangle {
            id: okButton
            objectName: "okButton"
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(80, okLabel.implicitWidth + 2 * Tokens.spacing.m)
            height: Tokens.size.targetMinimum
            radius: Tokens.radius.small
            color: Tokens.color.accent
            focus: true
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: okLabel.text
            Accessible.onPressAction: about.closeRequested()
            Keys.onReturnPressed: about.closeRequested()
            Keys.onEnterPressed: about.closeRequested()
            Keys.onSpacePressed: about.closeRequested()

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: parent.radius + 3
                color: "transparent"
                border.width: 2
                border.color: Tokens.color.focusRing
                visible: okButton.activeFocus
            }
            Text {
                id: okLabel
                anchors.centerIn: parent
                text: qsTr("OK")
                color: Tokens.color.accentForeground
                font: Tokens.text.body.font
            }
            MouseArea {
                anchors.fill: parent
                onClicked: about.closeRequested()
            }
        }
    }
}
