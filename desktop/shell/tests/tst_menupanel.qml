import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 400
    height: 300

    Component {
        id: panelComponent
        MenuPanel {
            items: [
                { action: "about", text: "About Notes", enabled: true, separatorBefore: false },
                { action: "hide", text: "Hide Notes", enabled: true, separatorBefore: true },
                { action: "disabled", text: "Not now", enabled: false, separatorBefore: false, detail: "Not available yet" },
                { action: "quit", text: "Quit Notes", enabled: true, separatorBefore: true }
            ]
        }
    }

    TestCase {
        name: "MenuPanel"
        when: windowShown

        property MenuPanel panel
        property SignalSpy triggered
        property SignalSpy dismissed
        property SignalSpy moved

        function init() {
            panel = createTemporaryObject(panelComponent, parent)
            triggered = createTemporaryObject(spyComponent, parent, { target: panel, signalName: "triggered" })
            dismissed = createTemporaryObject(spyComponent, parent, { target: panel, signalName: "dismissed" })
            moved = createTemporaryObject(spyComponent, parent, { target: panel, signalName: "moveRequested" })
        }
        function cleanup() {
            Tokens.reduceMotion = false
            Tokens.dark = false
        }

        Component {
            id: spyComponent
            SignalSpy {}
        }

        function test_keyboardSkipsDisabled() {
            panel.openWithKeyboard()
            compare(panel.currentIndex, 0)
            keyClick(Qt.Key_Down)
            compare(panel.currentIndex, 1)
            keyClick(Qt.Key_Down)
            compare(panel.currentIndex, 3, "disabled item is skipped")
            keyClick(Qt.Key_Down)
            compare(panel.currentIndex, 0, "wraps around")
            keyClick(Qt.Key_Up)
            compare(panel.currentIndex, 3)
        }

        function test_enterTriggers() {
            panel.openWithKeyboard()
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            compare(triggered.count, 1)
            compare(triggered.signalArguments[0][1], "hide")
        }

        function test_disabledNeverTriggers() {
            panel.activate(2)
            compare(triggered.count, 0)
            const disabled = findChild(panel, "menuItem2")
            mouseClick(disabled)
            compare(triggered.count, 0)
            mouseMove(disabled, 10, 5)
            mouseMove(disabled, 20, 6)
            verify(panel.currentIndex !== 2, "hovering a disabled item doesn't highlight it")
        }

        function test_escapeAndArrows() {
            panel.openWithKeyboard()
            keyClick(Qt.Key_Escape)
            compare(dismissed.count, 1)
            keyClick(Qt.Key_Right)
            keyClick(Qt.Key_Left)
            compare(moved.count, 2)
            compare(moved.signalArguments[0][0], 1)
            compare(moved.signalArguments[1][0], -1)
        }

        function test_mouse() {
            const quit = findChild(panel, "menuItem3")
            mouseMove(quit, 10, 5)
            compare(panel.currentIndex, -1, "the first pointer position after opening is only recorded")
            mouseMove(quit, 20, 6)
            compare(panel.currentIndex, 3, "real motion highlights")
            verify(Qt.colorEqual(quit.color, Tokens.color.selection), "hover highlights with the selection color")
            mouseClick(quit)
            compare(triggered.count, 1)
            compare(triggered.signalArguments[0][1], "quit")
        }

        function test_syntheticHoverDoesNotPreselect() {
            // A popup that appears under the pointer gets one hover event without real motion.
            panel.resetPointer()
            mouseMove(findChild(panel, "menuItem0"), 10, 5)
            compare(panel.currentIndex, -1)
            panel.resetPointer()
            mouseMove(findChild(panel, "menuItem0"), 10, 5)
            compare(panel.currentIndex, -1, "reopening re-arms the guard")
        }

        function test_restingPointerKeepsKeyboardHighlight() {
            // Opened from the keyboard under a resting pointer: Wayland reports a wrong position,
            // then the real one. Neither is motion, so the keyboard's highlight stays.
            panel.openWithKeyboard()
            compare(panel.currentIndex, 0)
            mouseMove(findChild(panel, "menuItem3"), 2, 2)
            mouseMove(findChild(panel, "menuItem1"), 10, 5)
            compare(panel.currentIndex, 0, "settling positions don't move the highlight")
            wait(panel.settleTime + 50)
            mouseMove(findChild(panel, "menuItem1"), 30, 5)
            compare(panel.currentIndex, 1, "real motion afterwards highlights")
        }

        function test_separators() {
            const separators = []
            const walk = item => {
                for (const c of item.children) {
                    if (c.objectName === "separator" && c.parent.visible)
                        separators.push(c)
                    walk(c)
                }
            }
            walk(panel)
            compare(separators.length, 2)
        }

        function test_detailSaysWhy() {
            const item = findChild(panel, "menuItem2")
            const detail = findChild(item, "detail")
            verify(detail.visible)
            compare(detail.text, "Not available yet")
            compare(detail.color, Tokens.color.tertiaryLabel)
            compare(item.Accessible.description, "Not available yet")
            verify(detail.x + detail.width <= item.width, "detail fits inside the item")
            verify(!findChild(findChild(panel, "menuItem0"), "detail").visible, "no detail, nothing shown")
            verify(panel.implicitWidth >= panel.contentWidth, "the panel makes room for the detail")
        }

        function test_fitsWidestItem() {
            panel.items = [{ action: "x", text: "A very long menu item that needs room", enabled: true }]
            const metrics = Qt.createQmlObject('import QtQuick; TextMetrics {}', panel)
            metrics.font = Tokens.text.body.font
            metrics.text = "A very long menu item that needs room"
            verify(panel.implicitWidth > metrics.advanceWidth, "panel is wider than its longest label")
        }

        function test_fadeRespectsReduceMotion() {
            const fade = findChild(panel, "fade")
            compare(fade.duration, Tokens.motion.fast)
            Tokens.reduceMotion = true
            compare(fade.duration, 0)
        }

        function test_accessibleItems() {
            compare(findChild(panel, "menuItem0").Accessible.name, "About Notes")
            compare(panel.Accessible.role, Accessible.PopupMenu)
        }

        function test_darkMaterial() {
            const light = String(panel.children[0].color)
            Tokens.dark = true
            verify(!Qt.colorEqual(panel.children[0].color, light))
        }
    }
}
