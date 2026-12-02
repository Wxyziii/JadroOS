import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 1024
    height: Tokens.size.menuBarHeight

    MenuBarSurface {
        id: bar
        anchors.fill: parent
        menus: [{ text: "Notes", bold: true }, { text: "File" }, { text: "Edit" }]
        now: new Date(2026, 10, 30, 9, 5)
        locale: Qt.locale("en_GB")
    }

    SignalSpy { id: requested; target: bar; signalName: "menuRequested" }
    SignalSpy { id: released; target: bar; signalName: "released" }

    TestCase {
        name: "MenuBar"
        when: windowShown

        function init() {
            requested.clear()
            released.clear()
            bar.keyboardMode = false
            bar.openMenu = -1
        }

        function test_entries() {
            const first = findChild(bar, "menuEntry0")
            verify(first)
            compare(first.text, "Notes")
            verify(first.bold, "app name is bold")
            compare(first.Accessible.name, "Notes")
            verify(!findChild(bar, "menuEntry1").bold)
            verify(first.x < bar.width / 4, "entries sit on the left")
        }

        function test_markEntry() {
            bar.menus = [{ text: "JadroOS", mark: true }, { text: "Notes", bold: true }]
            const system = findChild(bar, "menuEntry0")
            verify(findChild(system, "mark").visible, "the system menu shows the mark")
            compare(system.Accessible.name, "JadroOS", "named for screen readers")
            const app = findChild(bar, "menuEntry1")
            verify(!findChild(app, "mark").visible)
            tryVerify(() => app.x >= system.x + system.width, 1000, "app menu follows the mark")
            mouseClick(system)
            compare(requested.signalArguments[0][0], 0)
            bar.menus = [{ text: "Notes", bold: true }, { text: "File" }, { text: "Edit" }]
        }

        function test_clock() {
            compare(bar.clockText, "Mon 30 Nov  09:05")
            const clock = findChild(bar, "clock")
            verify(clock.mapToItem(bar, 0, 0).x > bar.width / 2, "clock sits on the right")
            verify(clock.Accessible.name.indexOf("2026") >= 0, "accessible name has the full date")
            bar.locale = Qt.locale("en_US")
            verify(bar.clockText.indexOf("AM") >= 0, "12-hour locales get AM/PM: " + bar.clockText)
            bar.locale = Qt.locale("en_GB")
        }

        function test_statusIconsHaveNames() {
            for (const name of ["networkIcon", "batteryIcon", "controlCenterIcon"]) {
                const icon = findChild(bar, name)
                verify(icon, name)
                verify(icon.Accessible.name.length > 0, name)
            }
        }

        function test_clickOpensMenu() {
            const first = findChild(bar, "menuEntry0")
            mouseClick(first)
            compare(requested.count, 1)
            compare(requested.signalArguments[0][0], 0)
            compare(requested.signalArguments[0][1], first)
        }

        function test_keyboardNavigation() {
            bar.focusEntry(0)
            verify(findChild(bar, "menuEntry0").activeFocus)
            verify(findChild(bar, "menuEntry0").children.find(c => c.objectName === "focusRing").visible,
                   "keyboard focus shows a focus ring")
            keyClick(Qt.Key_Right)
            compare(bar.focusedIndex(), 1)
            keyClick(Qt.Key_Right)
            keyClick(Qt.Key_Right)
            compare(bar.focusedIndex(), 0, "Right wraps around")
            keyClick(Qt.Key_Left)
            compare(bar.focusedIndex(), 2, "Left wraps around")
            keyClick(Qt.Key_Down)
            compare(requested.count, 1)
            compare(requested.signalArguments[0][0], 2)
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Space)
            compare(requested.count, 3, "Enter and Space open too")
            keyClick(Qt.Key_Escape)
            compare(released.count, 1)
            verify(!bar.keyboardMode)
        }

        function test_noFocusRingForMouse() {
            const first = findChild(bar, "menuEntry0")
            first.forceActiveFocus()
            verify(!first.children.find(c => c.objectName === "focusRing").visible)
        }

        function test_openEntryIsHighlighted() {
            const first = findChild(bar, "menuEntry0")
            const highlight = first.children.find(c => c.objectName === "highlight")
            verify(Qt.colorEqual(highlight.color, "transparent"))
            bar.openMenu = 0
            verify(Qt.colorEqual(highlight.color, Tokens.color.controlFillPressed))
        }

        function test_emptyMenusIsSafe() {
            const saved = bar.menus
            bar.menus = []
            bar.focusEntry(0)
            compare(bar.focusedIndex(), -1)
            bar.menus = saved
        }

        function test_darkMode() {
            const clock = findChild(bar, "clock")
            const light = String(clock.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(clock.color, light))
            verify(Qt.colorEqual(clock.color, Tokens.color.label))
            Tokens.dark = false
        }
    }
}
