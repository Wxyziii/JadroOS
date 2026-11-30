// A plain test window for checking the decoration in the nested session.
// run-nested.sh prints the full command. Arguments after "--": "Title" [WIDTHxHEIGHT] [fixed]
// "fixed" makes the window non-resizable, so it can't be maximized (zoom button disabled).
import QtQuick
import QtQuick.Window

Window {
    id: testWindow
    readonly property list<string> args: {
        const all = Qt.application.arguments
        const i = all.indexOf("--")
        return i >= 0 ? all.slice(i + 1) : []
    }
    readonly property list<int> requestedSize: {
        const m = args.length > 1 ? /^(\d+)x(\d+)$/.exec(args[1]) : null
        return m ? [parseInt(m[1]), parseInt(m[2])] : [440, 300]
    }

    readonly property bool fixedSize: args.indexOf("fixed") >= 0

    width: requestedSize[0]
    height: requestedSize[1]
    minimumWidth: fixedSize ? requestedSize[0] : 0
    maximumWidth: fixedSize ? requestedSize[0] : 16777215
    minimumHeight: fixedSize ? requestedSize[1] : 0
    maximumHeight: fixedSize ? requestedSize[1] : 16777215
    visible: true
    title: args.length > 0 ? args[0] : "Test window"
    color: palette.window

    Text {
        anchors.centerIn: parent
        text: "Window content"
        color: palette.windowText
        font.pixelSize: 15
    }
}
