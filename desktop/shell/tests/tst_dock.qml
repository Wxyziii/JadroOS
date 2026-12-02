import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 900
    height: 300

    DockSurface {
        id: dock
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        // The test window's scene is this Item, which the Dock is centered in.
        centerSceneX: parent.width / 2
    }

    readonly property var sampleItems: [
        { key: "files", name: "Files", running: true, launching: false },
        { key: "settings", name: "Settings", running: false, launching: false },
        { key: "qml", name: "qml", running: true, launching: false }
    ]

    SignalSpy { id: activated; target: dock; signalName: "activated" }
    SignalSpy { id: released; target: dock; signalName: "released" }
    SignalSpy { id: iconsMoved; target: dock; signalName: "iconsMoved" }

    TestCase {
        name: "Dock"
        when: windowShown

        function init() {
            dock.items = sampleItems
            dock.separatorIndex = 2
            activated.clear()
            released.clear()
            dock.keyboardMode = false
            dock.magnification = true
            mouseMove(dock.parent, 5, 5) // away from the dock
            Tokens.reduceMotion = true // sizes settle without animation
            wait(30) // let the layout settle (polish) before tests read positions
        }
        function cleanup() {
            Tokens.reduceMotion = false
            Tokens.dark = false
        }

        function slot(i) {
            return findChild(dock, "dockItem" + i)
        }

        function test_restingLayout() {
            tryCompare(slot(1), "size", Tokens.size.dockIcon, 1000)
            wait(50)
            const panel = findChild(dock, "panel")
            compare(panel.height, Tokens.size.dockIcon + 2 * Tokens.spacing.xs)
            compare(panel.radius, Tokens.radius.xlarge)
            for (let i = 0; i < 3; i++)
                compare(slot(i).size, Tokens.size.dockIcon)
            fuzzyCompare(panel.width, dock.restingWidth, 0.5)
        }

        // The host republishes icon rectangles to KWin (minimize animation) on iconsMoved.
        function test_iconsMovedWhenIconsMove() {
            iconsMoved.clear()
            dock.items = sampleItems.concat([{ key: "new", name: "New", running: true, launching: false }])
            tryVerify(() => iconsMoved.count > 0, 1000, "adding an app moves the icons")
            iconsMoved.clear()
            Tokens.reduceMotion = false
            const target = slot(1)
            const p = target.mapToItem(dock.parent, target.width / 2, target.height / 2)
            mouseMove(dock.parent, p.x, p.y)
            tryVerify(() => iconsMoved.count > 0, 1000, "magnifying moves the icons")
            iconsMoved.clear()
            mouseMove(dock.parent, 5, 5)
            tryCompare(slot(1), "size", Tokens.size.dockIcon, 2000)
            verify(iconsMoved.count > 0, "settling back moves the icons")
        }

        function test_runningDots() {
            verify(findChild(slot(0), "runningDot").visible)
            verify(!findChild(slot(1), "runningDot").visible)
            verify(findChild(slot(2), "runningDot").visible)
        }

        function test_separatorBeforeUnpinned() {
            const seps = []
            const walk = item => { for (const c of item.children) { if (c.objectName === "separator" && c.visible) seps.push(c); walk(c) } }
            walk(dock)
            compare(seps.length, 1)
            verify(seps[0].mapToItem(dock, 0, 0).x > slot(1).mapToItem(dock, 0, 0).x)
            verify(seps[0].mapToItem(dock, 0, 0).x < slot(2).mapToItem(dock, 0, 0).x)
        }

        function test_magnificationOnHover() {
            const target = slot(1)
            const p = target.mapToItem(dock.parent, target.width / 2, target.height / 2)
            mouseMove(dock.parent, p.x, p.y)
            tryVerify(() => slot(1).size > Tokens.size.dockIcon + 20, 1000, "hovered icon grows: " + slot(1).size)
            verify(slot(1).size >= slot(0).size && slot(1).size >= slot(2).size, "neighbours grow less")
            const panel = findChild(dock, "panel")
            compare(panel.height, Tokens.size.dockIcon + 2 * Tokens.spacing.xs, "panel height stays; icons grow upward")
            const label = findChild(dock, "nameLabel")
            verify(label.visible)
            compare(findChild(label, "nameText").text, "Settings")
            verify(label.y + label.height <= slot(1).mapToItem(dock, 0, 0).y, "name label sits above the icon")
            mouseMove(dock.parent, 5, 5)
            tryCompare(slot(1), "size", Tokens.size.dockIcon, 1000)
            verify(!label.visible)
        }

        function test_magnifiedIconsNeverOverlap() {
            const target = slot(1)
            const p = target.mapToItem(dock.parent, target.width / 2, target.height / 2)
            mouseMove(dock.parent, p.x, p.y)
            tryVerify(() => slot(1).size > Tokens.size.dockIcon + 20, 1000)
            wait(50)
            for (let i = 0; i + 1 < 3; i++) {
                const a = slot(i).mapToItem(dock, 0, 0).x + slot(i).width
                const b = slot(i + 1).mapToItem(dock, 0, 0).x
                verify(a <= b + 0.5, `icon ${i} ends at ${a}, icon ${i + 1} starts at ${b}`)
            }
            for (let i = 0; i < 3; i++) {
                const bottom = slot(i).mapToItem(dock, 0, 0).y + slot(i).height
                fuzzyCompare(bottom, slot(0).mapToItem(dock, 0, 0).y + slot(0).height, 0.5, `icon ${i} shares the baseline`)
            }
            const panel = findChild(dock, "panel")
            verify(slot(0).mapToItem(dock, 0, 0).x >= panel.x, "first icon inside the panel")
            verify(slot(2).mapToItem(dock, 0, 0).x + slot(2).width <= panel.x + panel.width, "last icon inside the panel")
        }

        function test_magnificationOff() {
            dock.magnification = false
            const target = slot(1)
            const p = target.mapToItem(dock.parent, target.width / 2, target.height / 2)
            mouseMove(dock.parent, p.x, p.y)
            wait(50)
            compare(slot(1).size, Tokens.size.dockIcon)
        }

        function test_clickActivates() {
            mouseClick(slot(2))
            compare(activated.count, 1)
            compare(activated.signalArguments[0][0], 2)
        }

        function test_keyboard() {
            dock.focusItem(0)
            verify(dock.activeFocus)
            compare(dock.currentIndex, 0)
            verify(findChild(slot(0), "focusRing").visible)
            verify(!findChild(slot(1), "focusRing").visible)
            keyClick(Qt.Key_Right)
            compare(dock.currentIndex, 1)
            verify(findChild(slot(1), "focusRing").visible)
            keyClick(Qt.Key_Left)
            keyClick(Qt.Key_Left)
            compare(dock.currentIndex, 2, "wraps around")
            keyClick(Qt.Key_Return)
            compare(activated.signalArguments[0][0], 2)
            keyClick(Qt.Key_Space)
            compare(activated.count, 2)
            verify(findChild(dock, "nameLabel").visible, "keyboard focus shows the name")
            keyClick(Qt.Key_Escape)
            compare(released.count, 1)
            verify(!dock.keyboardMode)
        }

        function test_keysReachDockWhenFocusIsOnTheScope() {
            // Regression (nested session): focus restored to the Dock scope, not an icon.
            dock.focusItem(1)
            dock.forceActiveFocus()
            keyClick(Qt.Key_Right)
            compare(dock.currentIndex, 2)
            keyClick(Qt.Key_Escape)
            compare(released.count, 1)
        }

        function test_accessibleNames() {
            compare(slot(0).Accessible.name, "Files, running")
            compare(slot(1).Accessible.name, "Settings")
            compare(dock.Accessible.name, "Dock")
        }

        function test_fallbackIconWithoutSource() {
            const fallback = findChild(slot(1), "fallbackIcon")
            verify(fallback.visible)
            compare(fallback.children[0].text, "S")
        }

        function test_launchingPulseRespectsReduceMotion() {
            dock.items = [{ key: "a", name: "App", running: false, launching: true }]
            const dot = findChild(slot(0), "runningDot")
            verify(dot.visible, "launching shows the dot")
            Tokens.reduceMotion = true
            wait(100)
            compare(dot.opacity, 0.85, "no pulse with reduce motion")
        }

        function test_emptyDock() {
            dock.items = []
            dock.separatorIndex = -1
            dock.focusItem(0)
            compare(dock.currentIndex, -1)
            verify(findChild(dock, "panel").width >= 2 * Tokens.spacing.xs)
        }

        function test_darkMaterial() {
            const panel = findChild(dock, "panel")
            const light = String(panel.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(panel.color, light))
        }
    }
}
