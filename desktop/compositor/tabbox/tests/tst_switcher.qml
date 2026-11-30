// Qt Quick Test for the window switcher's view (KWin's own parts are checked in the nested session).
// Run: QT_QPA_PLATFORM=offscreen qmltestrunner -import desktop/design-system/qml -input desktop/compositor/tabbox/tests
import QtQuick
import QtTest
import JadroOS.DesignSystem
import "../org.jadroos.switcher/contents/ui"

Item {
    id: root
    width: 1280
    height: 800

    ListModel {
        id: windows
    }

    // Stand-in for KWin's WindowThumbnail: shows which window it previews.
    Component {
        id: fakeThumbnail
        Rectangle {
            objectName: "fakeThumbnail"
            function host(): var {
                return parent ? parent.parent : null
            }
            readonly property var windowId: host()?.windowId ?? ""
            color: "steelblue"
        }
    }

    // Stand-in for Kirigami.Icon: shows which icon it got.
    Component {
        id: fakeIcon
        Rectangle {
            objectName: "fakeIcon"
            function host(): var {
                return parent ? parent.parent : null
            }
            readonly property var icon: host()?.icon ?? ""
            color: "orange"
        }
    }

    SwitcherView {
        id: view
        appIcon: fakeIcon
        anchors.centerIn: parent
        width: implicitWidth
        height: implicitHeight
        model: windows
        thumbnail: fakeThumbnail
        available: Qt.size(root.width, root.height)
        onSelected: index => currentIndex = index
    }

    SignalSpy { id: activated; target: view; signalName: "activated" }
    SignalSpy { id: selected; target: view; signalName: "selected" }

    TestCase {
        name: "Switcher"
        when: windowShown

        function fill(n, minimizedAt) {
            windows.clear()
            for (let i = 0; i < n; i++)
                windows.append({ caption: "Window " + i, icon: "icon-" + i, minimized: i === minimizedAt, closeable: true, windowId: "id-" + i })
        }

        function init() {
            fill(3, -1)
            view.currentIndex = 1 // KWin starts on the previous window
            activated.clear()
            selected.clear()
            view.forceActiveFocus()
            wait(20)
        }
        function cleanup() {
            Tokens.dark = false
        }

        function cell(i) {
            return findChild(view, "cell" + i)
        }

        function test_oneCellPerWindowInModelOrder() {
            compare(view.count, 3)
            for (let i = 0; i < 3; i++)
                compare(cell(i).caption, "Window " + i)
            verify(cell(0).x < cell(1).x && cell(1).x < cell(2).x, "most recent first, left to right")
        }

        function test_previewsGetTheirWindow() {
            const thumbs = []
            const walk = item => { for (const c of item.children) { if (c.objectName === "fakeThumbnail") thumbs.push(c); walk(c) } }
            walk(view)
            compare(thumbs.length, 3)
            compare(thumbs.map(t => t.windowId).sort(), ["id-0", "id-1", "id-2"])
        }

        function test_iconsGetTheirIcon() {
            const icons = []
            const walk = item => { for (const c of item.children) { if (c.objectName === "fakeIcon") icons.push(c); walk(c) } }
            walk(view)
            compare(icons.map(i => i.icon).sort(), ["icon-0", "icon-1", "icon-2"])
            const icon = icons[0]
            fuzzyCompare(icon.width, view.iconSize, 0.5)
        }

        function test_selectionAndCaption() {
            verify(findChild(cell(1), "selection").visible)
            verify(!findChild(cell(0), "selection").visible)
            compare(findChild(view, "title").text, "Window 1")
            view.currentIndex = 2 // KWin moved it (Tab)
            verify(findChild(cell(2), "selection").visible)
            verify(!findChild(cell(1), "selection").visible)
            compare(findChild(view, "title").text, "Window 2")
            compare(cell(2).Accessible.selected, true)
        }

        function test_arrowKeysRequestSelectionAndWrap() {
            keyClick(Qt.Key_Right)
            compare(selected.signalArguments[0][0], 2)
            keyClick(Qt.Key_Right)
            compare(view.currentIndex, 0, "wraps around")
            keyClick(Qt.Key_Left)
            compare(view.currentIndex, 2)
        }

        function test_clickActivates() {
            mouseClick(cell(2))
            compare(activated.count, 1)
            compare(activated.signalArguments[0][0], 2)
        }

        function test_hoverSelects() {
            mouseMove(cell(0))
            compare(view.currentIndex, 0)
        }

        function test_minimizedWindowsAreMarked() {
            fill(3, 2)
            wait(10)
            verify(findChild(cell(2), "minimizedBadge").visible)
            verify(!findChild(cell(1), "minimizedBadge").visible)
            verify(findChild(cell(2), "preview").opacity < 1, "minimized preview is dimmed")
            compare(cell(2).Accessible.name, "Window 2, minimized")
            view.currentIndex = 2
            compare(findChild(view, "subtitle").text, "Minimized")
        }

        function test_manyWindowsWrapAndFitTheScreen() {
            fill(30, -1)
            wait(10)
            verify(view.rows > 1, "wraps into rows")
            verify(view.columns <= 8)
            verify(view.implicitWidth <= root.width * 0.9 + 1, "fits 90% of the screen width: " + view.implicitWidth)
            verify(view.previewWidth >= view.minPreviewWidth)
        }

        function test_fewWindowsUseLargePreviews() {
            fill(2, -1)
            wait(10)
            compare(view.previewWidth, view.maxPreviewWidth)
            compare(view.columns, 2)
            fuzzyCompare(view.previewHeight, view.previewWidth / (root.width / root.height), 1)
        }

        function test_noWindows() {
            windows.clear()
            tryCompare(view, "count", 0)
            verify(findChild(view, "empty").visible)
            verify(!findChild(view, "grid").visible)
            // Ignore selection signals from pointer or layout events while the model emptied.
            selected.clear()
            view.select(1) // must not throw or emit
            compare(selected.count, 0)
        }

        function test_opaqueMaterial() {
            const panel = findChild(view, "panel")
            verify(panel.color.a < 1, "translucent material by default")
            view.opaqueMaterial = true
            compare(panel.color.a, 1)
            verify(Qt.colorEqual(Qt.rgba(panel.color.r, panel.color.g, panel.color.b, 1),
                                 Qt.rgba(Tokens.material.popover.r, Tokens.material.popover.g, Tokens.material.popover.b, 1)),
                   "same tint as the material")
            view.opaqueMaterial = false
        }

        function test_tokensAndDark() {
            const panel = findChild(view, "panel")
            compare(panel.radius, Tokens.radius.xlarge)
            const light = String(panel.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(panel.color, light))
        }
    }
}
