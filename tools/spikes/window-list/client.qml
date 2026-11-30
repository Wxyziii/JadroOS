import QtQuick

Window {
    id: window
    title: Qt.application.arguments[Qt.application.arguments.length - 1]
    width: 400
    height: 300
    visible: true

    Text {
        anchors.centerIn: parent
        text: window.title
        font.pixelSize: 36
    }
}
