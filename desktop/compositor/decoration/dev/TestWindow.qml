// A plain test window for checking the decoration in the nested session.
// run-nested.sh prints the full command. Arguments after "--": "Title" [WIDTHxHEIGHT] [fixed] [frameless]
// "fixed" makes the window non-resizable, so it can't be maximized (zoom button disabled).
// "frameless" asks for client-side decoration, so KWin uses the shadow-only decoration.
// "#rrggbb" fills the window with that color (tests find the window in screenshots by it).
// "noclose" refuses to close (like an app waiting for the user to save), for session tests.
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
    readonly property bool frameless: args.indexOf("frameless") >= 0
    readonly property bool noClose: args.indexOf("noclose") >= 0
    readonly property string fill: args.find(a => /^#[0-9a-fA-F]{6}$/.test(a)) ?? ""

    width: requestedSize[0]
    height: requestedSize[1]
    minimumWidth: fixedSize ? requestedSize[0] : 0
    maximumWidth: fixedSize ? requestedSize[0] : 16777215
    minimumHeight: fixedSize ? requestedSize[1] : 0
    maximumHeight: fixedSize ? requestedSize[1] : 16777215
    visible: true
    flags: frameless ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window
    title: args.length > 0 ? args[0] : "Test window"
    color: fill.length > 0 ? fill : palette.window

    onClosing: close => {
        if (noClose) {
            close.accepted = false
            console.log("JADRO-REFUSED-CLOSE " + title)
        }
    }

    // Report keys the window receives (tests check for key-grab leaks after switching).
    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => console.log("JADRO-KEY " + testWindow.title + " " + event.key)
    }

    Text {
        anchors.centerIn: parent
        text: "Window content"
        color: palette.windowText
        font.pixelSize: 15
    }
}
