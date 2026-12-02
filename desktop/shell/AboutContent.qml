pragma ComponentBehavior: Bound
// Contents of the "About JadroOS" window (system menu) and the fallback "About <App>" window.
// Plain Qt Quick so it can be unit-tested.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: about

    property string name
    property string appId
    property bool isSystem: false
    // About JadroOS: facts about this computer, [{ label, value }] (SystemInfo.qml).
    property var details: []

    signal closeRequested()

    implicitWidth: isSystem ? 360 : 320
    implicitHeight: column.implicitHeight + 2 * Tokens.spacing.l

    Keys.onEscapePressed: closeRequested()

    Rectangle {
        objectName: "background"
        anchors.fill: parent
        color: Tokens.blurBehind ? Tokens.material.popover : Tokens.color.windowBackground
    }

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width - 2 * Tokens.spacing.l
        spacing: Tokens.spacing.xs

        JadroMark {
            objectName: "mark"
            anchors.horizontalCenter: parent.horizontalCenter
            visible: about.isSystem
            width: 64
            height: 64
        }
        Item {
            visible: about.isSystem
            width: 1
            height: Tokens.spacing.xxs
        }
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
        Item {
            visible: detailRows.count > 0
            width: 1
            height: Tokens.spacing.xxs
        }
        // Label on the right of a centre line, value on the left of it, as on the reference.
        Repeater {
            id: detailRows
            model: about.isSystem ? about.details : []
            delegate: Item {
                id: detailRow
                required property var modelData
                required property int index
                objectName: "detailRow" + index
                width: column.width
                height: Math.max(rowLabel.implicitHeight, rowValue.implicitHeight)
                Accessible.role: Accessible.StaticText
                Accessible.name: modelData.label + ": " + modelData.value
                Text {
                    id: rowLabel
                    anchors.right: parent.horizontalCenter
                    anchors.rightMargin: Tokens.spacing.xxs
                    width: Math.min(implicitWidth, parent.width * 0.4)
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: detailRow.modelData.label
                    color: Tokens.color.label
                    font: Tokens.text.callout.font
                }
                Text {
                    id: rowValue
                    anchors.left: parent.horizontalCenter
                    anchors.leftMargin: Tokens.spacing.xxs
                    width: parent.width / 2 - Tokens.spacing.xxs
                    wrapMode: Text.Wrap
                    text: detailRow.modelData.value
                    color: Tokens.color.secondaryLabel
                    font: Tokens.text.callout.font
                }
            }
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
