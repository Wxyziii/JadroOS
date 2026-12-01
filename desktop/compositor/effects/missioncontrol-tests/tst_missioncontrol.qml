// Unit tests for the Mission Control view (org.jadroos.missioncontrol/contents/ui/MissionControlView.qml)
// with stand-ins for KWin's window thumbnails.
//
//   QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import desktop/design-system/qml \
//       -input desktop/compositor/effects/missioncontrol-tests
import QtQuick
import QtTest
import JadroOS.DesignSystem
import "../org.jadroos.missioncontrol/contents/ui"

Item {
    id: root
    width: 1024
    height: 768

    readonly property var sampleWindows: [
        { key: "a", caption: "Notes", x: 100, y: 100, width: 500, height: 400 },
        { key: "b", caption: "Mail", x: 450, y: 250, width: 500, height: 400 },
        { key: "c", caption: "Terminal", x: 200, y: 400, width: 600, height: 300 }
    ]
    readonly property var sampleDesktops: [
        { key: "d1", name: "Desktop 1", windows: sampleWindows },
        { key: "d2", name: "Desktop 2", windows: [] },
        { key: "d3", name: "Desktop 3", windows: [{ key: "z", x: 0, y: 0, width: 1024, height: 768 }] }
    ]

    MissionControlView {
        id: view
        anchors.fill: parent
        focus: true
        windows: root.sampleWindows
        desktops: root.sampleDesktops
        currentDesktop: 0
        activation: 1
    }

    SignalSpy { id: activated; target: view; signalName: "windowActivated" }
    SignalSpy { id: desktopActivated; target: view; signalName: "desktopActivated" }
    SignalSpy { id: desktopShown; target: view; signalName: "desktopShown" }
    SignalSpy { id: moved; target: view; signalName: "windowMovedToDesktop" }
    SignalSpy { id: added; target: view; signalName: "desktopAdded" }
    SignalSpy { id: removed; target: view; signalName: "desktopRemoved" }
    SignalSpy { id: dismissed; target: view; signalName: "dismissed" }

    TestCase {
        name: "MissionControlView"
        when: windowShown

        function init() {
            view.windows = root.sampleWindows
            view.desktops = root.sampleDesktops
            view.currentDesktop = 0
            view.activation = 1
            view.reduceMotion = false
            view.selectedIndex = -1
            view.hoveredIndex = -1
            view.canAddDesktop = true
            view.dockTargets = []
            view.forceActiveFocus()
            for (const s of [activated, desktopActivated, desktopShown, moved, added, removed, dismissed])
                s.clear()
            mouseMove(root, 1000, 760)
            wait(20)
        }
        function cleanup() {
            Tokens.dark = false
        }

        function tile(i) {
            return findChild(view, "window" + i)
        }
        function centerOf(item) {
            return item.mapToItem(root, item.width / 2, item.height / 2)
        }
        function rectOf(item) {
            const p = item.mapToItem(root, 0, 0)
            return { x: p.x, y: p.y, width: item.width, height: item.height }
        }
        function overlaps(a, b) {
            return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height
        }

        function test_laidOutWindowsDontOverlapAndStayBelowTheBar() {
            const bar = findChild(view, "spacesBar")
            for (let i = 0; i < 3; i++) {
                const r = rectOf(tile(i))
                verify(r.y >= bar.y + bar.height, "window " + i + " below the spaces bar")
                verify(r.x >= 0 && r.x + r.width <= root.width && r.y + r.height <= root.height)
                for (let j = i + 1; j < 3; j++)
                    verify(!overlaps(r, rectOf(tile(j))), i + " and " + j + " apart")
            }
        }

        function test_activationMovesFromRealPlaces() {
            view.activation = 0
            compare(rectOf(tile(1)), { x: 450, y: 250, width: 500, height: 400 })
            compare(findChild(view, "spacesBar").opacity, 0)
            view.activation = 0.5
            const half = rectOf(tile(1))
            view.activation = 1
            const full = rectOf(tile(1))
            fuzzyCompare(half.x, (450 + full.x) / 2, 0.5)
            fuzzyCompare(half.width, (500 + full.width) / 2, 0.5)
            compare(findChild(view, "spacesBar").opacity, 1)
            fuzzyCompare(findChild(view, "dim").opacity, 0.25, 0.001)
        }

        function test_reduceMotionDoesntMoveWindows() {
            view.reduceMotion = true
            view.activation = 1
            const full = rectOf(tile(0))
            view.activation = 0.3
            compare(rectOf(tile(0)), full, "laid-out windows stay put")
            fuzzyCompare(tile(0).opacity, 0.3, 0.001)
            compare(findChild(view, "spacesBar").y, 0, "the bar doesn't slide in")
        }

        function test_clickOpensAWindow() {
            const c = centerOf(tile(2))
            mouseClick(root, c.x, c.y)
            compare(activated.count, 1)
            compare(activated.signalArguments[0][0], "c")
        }

        function test_clickOnEmptySpaceLeaves() {
            mouseClick(root, 5, root.height - 5)
            compare(dismissed.count, 1)
            compare(activated.count, 0)
        }

        function test_dockIconOpensItsWindow() {
            // Two icons in the Dock strip; the second app has two windows (top one listed first).
            view.bottomInset = 80
            view.dockTargets = [{ key: "a", x: 400, y: 700, width: 56, height: 56 },
                                { key: "c", x: 470, y: 700, width: 56, height: 56 },
                                { key: "b", x: 470, y: 700, width: 56, height: 56 }]
            mouseClick(root, 498, 728)
            compare(activated.count, 1)
            compare(activated.signalArguments[0][0], "c")
            compare(dismissed.count, 0)
            // Between icons (or on a pinned app that isn't running): leaves as before.
            mouseClick(root, 462, 728)
            compare(dismissed.count, 1)
            compare(activated.count, 1)
            view.bottomInset = 0
        }

        function test_hoverShowsHighlightAndCaption() {
            const c = centerOf(tile(1))
            mouseMove(root, c.x, c.y)
            tryCompare(view, "hoveredIndex", 1)
            verify(findChild(tile(1), "highlight").visible)
            const cap = findChild(view, "caption")
            verify(cap.visible)
            verify(cap.y > rectOf(tile(1)).y + tile(1).height - 1, "caption below the window")
        }

        function test_keyboardSelectsAndOpens() {
            keyClick(Qt.Key_Right)
            verify(view.selectedIndex >= 0)
            verify(findChild(tile(view.selectedIndex), "highlight").visible, "keyboard selection is visible")
            const first = view.selectedIndex
            // Move somewhere and back: arrows follow the layout.
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Up)
            keyClick(Qt.Key_Return)
            compare(activated.count, 1)
            verify(["a", "b", "c"].indexOf(activated.signalArguments[0][0]) >= 0)
            keyClick(Qt.Key_Escape)
            compare(dismissed.count, 1)
            verify(first >= 0)
        }

        function test_arrowsReachEveryWindow() {
            const seen = new Set()
            keyClick(Qt.Key_Right)
            for (const k of [Qt.Key_Right, Qt.Key_Right, Qt.Key_Down, Qt.Key_Left, Qt.Key_Left, Qt.Key_Up, Qt.Key_Right]) {
                seen.add(view.selectedIndex)
                keyClick(k)
            }
            seen.add(view.selectedIndex)
            compare(seen.size, 3)
        }

        function test_ctrlArrowsShowOtherSpaces() {
            keyClick(Qt.Key_Right, Qt.ControlModifier)
            compare(desktopShown.signalArguments[0][0], 1)
            view.currentDesktop = 2
            keyClick(Qt.Key_Right, Qt.ControlModifier)
            compare(desktopShown.count, 1, "no space after the last")
            keyClick(Qt.Key_Left, Qt.ControlModifier)
            compare(desktopShown.signalArguments[1][0], 1)
        }

        function test_spacesBarShowsEverySpace() {
            for (let i = 0; i < 3; i++)
                verify(findChild(view, "desktop" + i) !== null)
            compare(findChild(findChild(view, "desktop0"), "frame").border.width, 2, "the current space is marked")
            compare(findChild(findChild(view, "desktop1"), "frame").border.width, Tokens.size.hairline)
        }

        function test_clickingASpaceSwitchesToIt() {
            const c = centerOf(findChild(view, "desktop2"))
            mouseClick(root, c.x, c.y - 10)
            compare(desktopActivated.signalArguments[0][0], 2)
        }

        function test_dragAWindowOntoASpace() {
            const from = centerOf(tile(0))
            const to = centerOf(findChild(view, "desktop1"))
            mousePress(root, from.x, from.y)
            for (let i = 1; i <= 10; i++)
                mouseMove(root, from.x + (to.x - from.x) * i / 10, from.y + (to.y - 10 - from.y) * i / 10)
            verify(findChild(tile(0), "highlight").visible, "the dragged window is highlighted")
            // Shrunk on its way up, so the previews stay in view; the pointer stays on it.
            verify(tile(0).width < view.layout[0].width * 0.6, "shrinks near the spaces bar: " + tile(0).width)
            verify(!findChild(view, "caption").visible, "no name label while dragging")
            const r = rectOf(tile(0))
            verify(to.x >= r.x && to.x <= r.x + r.width && to.y - 10 >= r.y && to.y - 10 <= r.y + r.height)
            mouseRelease(root, to.x, to.y - 10)
            compare(moved.count, 1)
            compare([moved.signalArguments[0][0], moved.signalArguments[0][1]], ["a", 1])
            compare(activated.count, 0, "a drag doesn't open the window")
            // It goes back to its place until the host moves it.
            tryCompare(tile(0), "dragging", false)
            compare(rectOf(tile(0)).x, view.layout[0].x)
            compare(tile(0).width, view.layout[0].width)
        }

        function test_dropOutsideASpaceGoesBack() {
            const from = centerOf(tile(0))
            mousePress(root, from.x, from.y)
            for (let i = 1; i <= 5; i++)
                mouseMove(root, from.x + 20 * i, from.y + 10 * i)
            mouseRelease(root, from.x + 100, from.y + 50)
            compare(moved.count, 0)
            compare(rectOf(tile(0)).x, view.layout[0].x)
        }

        function test_dropOnTheCurrentSpaceDoesNothing() {
            const from = centerOf(tile(0))
            const to = centerOf(findChild(view, "desktop0"))
            mousePress(root, from.x, from.y)
            for (let i = 1; i <= 10; i++)
                mouseMove(root, from.x + (to.x - from.x) * i / 10, from.y + (to.y - 10 - from.y) * i / 10)
            mouseRelease(root, to.x, to.y - 10)
            compare(moved.count, 0)
        }

        function test_addAndRemoveSpaces() {
            const add = findChild(view, "addDesktop")
            verify(add.visible)
            const a = centerOf(add)
            mouseClick(root, a.x, a.y)
            compare(added.count, 1)
            // The remove button shows on hover, but never for the last space.
            const d1 = findChild(view, "desktop1")
            const c = centerOf(d1)
            mouseMove(root, c.x, c.y - 10)
            const remove = findChild(d1, "removeDesktop")
            tryCompare(remove, "visible", true)
            const r = centerOf(remove)
            mouseMove(root, r.x, r.y)
            mouseClick(root, r.x, r.y)
            compare(removed.signalArguments[0][0], 1)
            view.desktops = [root.sampleDesktops[0]]
            const only = findChild(view, "desktop0")
            const oc = centerOf(only)
            mouseMove(root, oc.x, oc.y - 10)
            wait(20)
            verify(!findChild(only, "removeDesktop").visible)
            view.canAddDesktop = false
            verify(!findChild(view, "addDesktop").visible)
        }

        function test_windowsStayAboveTheDock() {
            view.bottomInset = 100
            for (let i = 0; i < 3; i++) {
                const r = rectOf(tile(i))
                verify(r.y + r.height <= root.height - 100, "window " + i + " above the Dock")
            }
            view.bottomInset = 0
        }

        function test_noWindows() {
            view.windows = []
            keyClick(Qt.Key_Right)
            keyClick(Qt.Key_Return)
            compare(activated.count, 0)
            verify(!findChild(view, "caption").visible)
        }

        function test_selectionSurvivesFewerWindows() {
            view.selectedIndex = 2
            view.windows = root.sampleWindows.slice(0, 2)
            compare(view.selectedIndex, 1)
        }

        function test_accessibleNames() {
            compare(tile(0).Accessible.name, "Notes")
            compare(findChild(view, "desktop1").Accessible.name, "Desktop 2")
            compare(findChild(view, "addDesktop").Accessible.name, "Add desktop")
        }

        function test_darkCaption() {
            Tokens.dark = true
            const c = centerOf(tile(0))
            mouseMove(root, c.x, c.y)
            tryCompare(view, "hoveredIndex", 0)
            compare(findChild(view, "caption").color, Tokens.material.popover)
        }
    }
}
