import QtQuick

Window {
    id: window
    readonly property bool drawsHeader: Qt.application.arguments.includes("embedded")
    flags: drawsHeader ? Qt.Window | Qt.FramelessWindowHint : Qt.Window
    title: drawsHeader ? "Embedded title row" : "Native window"
    width: 440
    height: 240
    visible: true

    Rectangle {
        width: parent.width
        height: 38
        visible: window.drawsHeader
        color: "#354969"
        Text {
            anchors.centerIn: parent
            color: "white"
            text: "Application-drawn title row"
        }
    }
    Text {
        anchors.centerIn: parent
        text: "Synthetic window fixture"
    }
}
