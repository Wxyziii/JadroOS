// Qt Quick Test for the shell's bar surfaces (the Quickshell windows are checked in the nested session).
// Run: QT_QPA_PLATFORM=offscreen qmltestrunner -import desktop/design-system/qml -input desktop/shell/tests
import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    id: root
    width: 1024
    height: 768

    TopBarSurface {
        id: topBar
        width: parent.width
        height: implicitHeight
    }
    // The bottom bar is the Dock (T1.3); these checks cover its panel.
    DockSurface {
        id: dockSurface
        anchors.bottom: parent.bottom
        items: [{ key: "a", name: "A", running: false }, { key: "b", name: "B", running: true }]
    }
    readonly property Rectangle bottomBar: dockSurface.children.find(c => c.objectName === "panel") as Rectangle

    TestCase {
        name: "Bars"
        when: windowShown

        function cleanup() {
            Tokens.dark = false
            Tokens.highContrast = false
            Tokens.reduceTransparency = false
        }

        function test_topBarUsesTokens() {
            compare(topBar.height, Tokens.size.menuBarHeight)
            verify(Qt.colorEqual(topBar.color, Tokens.material.bar))
            const hairline = findChild(topBar, "hairline")
            verify(hairline !== null)
            compare(hairline.height, Tokens.size.hairline)
            compare(hairline.y + hairline.height, topBar.height, "hairline sits on the bottom edge")
        }

        function test_bottomBarUsesTokens() {
            compare(root.bottomBar.radius, Tokens.radius.xlarge)
            compare(root.bottomBar.height, Tokens.size.dockIcon + 2 * Tokens.spacing.xs)
            verify(root.bottomBar.width > root.bottomBar.height, "bottom bar is wider than tall")
            verify(Qt.colorEqual(root.bottomBar.color, Tokens.material.dock))
        }

        function test_followsDarkMode() {
            // Copy as strings: a color read from a property is a live reference.
            const lightTop = String(topBar.color)
            const lightBottom = String(root.bottomBar.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(topBar.color, lightTop))
            verify(!Qt.colorEqual(root.bottomBar.color, lightBottom))
            verify(Qt.colorEqual(topBar.color, Tokens.material.bar))
        }

        function test_translucentUnlessReduced() {
            verify(topBar.color.a < 1, "top bar is a translucent material by default")
            verify(root.bottomBar.color.a < 1)
            Tokens.reduceTransparency = true
            compare(topBar.color.a, 1, "reduce transparency makes the top bar opaque")
            compare(root.bottomBar.color.a, 1)
            compare(topBar.height, Tokens.size.menuBarHeight, "layout does not change")
        }

        function test_accessibleNames() {
            compare(topBar.Accessible.name, "Menu bar")
            compare(dockSurface.Accessible.name, "Dock")
        }
    }
}
