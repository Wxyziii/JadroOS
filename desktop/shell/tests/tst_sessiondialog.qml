import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 400
    height: 400

    Component {
        id: dialogComponent
        SessionDialog {
            focus: true
            armDelay: 200
            title: "Are you sure you want to restart your computer now?"
            message: "Open apps will be asked to quit first."
            confirmText: "Restart"
            cancelText: "Cancel"
        }
    }
    Component {
        id: spyComponent
        SignalSpy {}
    }

    TestCase {
        name: "SessionDialog"
        when: windowShown

        property SessionDialog dialog
        property SignalSpy confirmed
        property SignalSpy cancelled

        function init() {
            dialog = createTemporaryObject(dialogComponent, parent)
            confirmed = createTemporaryObject(spyComponent, parent, { target: dialog, signalName: "confirmed" })
            cancelled = createTemporaryObject(spyComponent, parent, { target: dialog, signalName: "cancelled" })
        }
        function cleanup() {
            Tokens.dark = false
            Tokens.reduceMotion = false
        }

        function test_content() {
            compare(findChild(dialog, "title").text, dialog.title)
            compare(findChild(dialog, "message").text, dialog.message)
            compare(findChild(dialog, "confirmButton").Accessible.name, "Restart")
            compare(findChild(dialog, "cancelButton").Accessible.name, "Cancel")
            verify(findChild(dialog, "mark").visible)
            compare(dialog.Accessible.role, Accessible.AlertMessage)
            const confirm = findChild(dialog, "confirmButton")
            const cancel = findChild(dialog, "cancelButton")
            verify(confirm.x > cancel.x, "the main button is on the trailing side")
            fuzzyCompare(confirm.width, cancel.width, 1)
        }

        function test_notArmedRightAway() {
            verify(!dialog.armed)
            verify(findChild(dialog, "confirmButton").activeFocus, "the main button has focus")
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Escape)
            mouseClick(findChild(dialog, "confirmButton"))
            compare(confirmed.count, 0, "a key held from the menu can't confirm")
            compare(cancelled.count, 0)
            tryVerify(() => dialog.armed, 1000)
            keyClick(Qt.Key_Return)
            compare(confirmed.count, 1)
        }

        function test_keyboard() {
            tryVerify(() => dialog.armed, 1000)
            const confirm = findChild(dialog, "confirmButton")
            const cancel = findChild(dialog, "cancelButton")
            verify(findChild(confirm, "focusRing").visible, "focus is visible")
            keyClick(Qt.Key_Tab)
            verify(cancel.activeFocus, "Tab moves to Cancel")
            verify(findChild(cancel, "focusRing").visible)
            keyClick(Qt.Key_Space)
            compare(cancelled.count, 1, "Space presses the focused button")
            compare(confirmed.count, 0)
            keyClick(Qt.Key_Right)
            verify(confirm.activeFocus, "Right moves to the main button")
            keyClick(Qt.Key_Left)
            verify(cancel.activeFocus)
            keyClick(Qt.Key_Escape)
            compare(cancelled.count, 2, "Escape cancels")
            compare(confirmed.count, 0)
        }

        function test_rearmsWhenContentChanges() {
            tryVerify(() => dialog.armed, 1000)
            dialog.title = "Couldn't restart"
            dialog.cancelText = ""
            verify(!dialog.armed, "a new notice isn't dismissed by a repeating key")
            verify(!findChild(dialog, "cancelButton").visible)
            fuzzyCompare(findChild(dialog, "confirmButton").width, findChild(dialog, "message").width, 1)
            tryVerify(() => dialog.armed, 1000)
            keyClick(Qt.Key_Escape)
            compare(confirmed.count, 1, "Escape dismisses a notice")
            compare(cancelled.count, 0)
        }

        function test_mouse() {
            tryVerify(() => dialog.armed, 1000)
            mouseClick(findChild(dialog, "cancelButton"))
            compare(cancelled.count, 1)
            mouseClick(findChild(dialog, "confirmButton"))
            compare(confirmed.count, 1)
        }

        function test_darkAndReducedMotion() {
            const light = String(findChild(dialog, "title").color)
            Tokens.dark = true
            verify(String(findChild(dialog, "title").color) !== light, "follows dark mode")
            compare(findChild(dialog, "title").color, Tokens.color.label)
            Tokens.reduceMotion = true
            const instant = createTemporaryObject(dialogComponent, parent)
            compare(instant.opacity, 1, "no fade with reduced motion")
        }
    }
}
