import QtQuick
import QtTest
import ".."

Item {
    width: 400
    height: 300

    AboutContent {
        id: about
        anchors.fill: parent
        name: "Notes"
        appId: "org.example.notes"
    }

    SignalSpy { id: closed; target: about; signalName: "closeRequested" }

    TestCase {
        name: "About"
        when: windowShown

        function init() {
            closed.clear()
            about.isSystem = false
            about.appId = "org.example.notes"
            findChild(about, "okButton").forceActiveFocus()
        }

        function test_systemDetails() {
            about.details = [{ label: "Processor", value: "Test CPU (4 cores)" }, { label: "Memory", value: "8 GB" }]
            verify(!findChild(about, "mark").visible, "no mark for an app")
            verify(!findChild(about, "detailRow0"), "no details for an app")
            about.isSystem = true
            verify(findChild(about, "mark").visible, "About JadroOS shows the mark")
            const row = findChild(about, "detailRow1")
            verify(row)
            compare(row.Accessible.name, "Memory: 8 GB")
            about.details = []
            about.isSystem = false
        }

        function test_appText() {
            compare(findChild(about, "name").text, "Notes")
            compare(findChild(about, "detail").text, "org.example.notes")
        }

        function test_systemText() {
            about.isSystem = true
            compare(findChild(about, "detail").text, "Desktop preview")
        }

        function test_missingAppId() {
            about.appId = ""
            compare(findChild(about, "detail").text, "No app id")
        }

        function test_keyboardCloses() {
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Space)
            keyClick(Qt.Key_Escape)
            compare(closed.count, 3)
        }

        function test_clickCloses() {
            mouseClick(findChild(about, "okButton"))
            compare(closed.count, 1)
        }

        function test_okButtonIsAccessible() {
            const ok = findChild(about, "okButton")
            compare(ok.Accessible.role, Accessible.Button)
            compare(ok.Accessible.name, "OK")
            verify(ok.activeFocus, "OK has focus so Enter closes")
        }
    }
}
