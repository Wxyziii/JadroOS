// Qt Quick Test for the shell's bar surfaces (the Quickshell windows are checked in the nested session).
// Run: QT_QPA_PLATFORM=offscreen qmltestrunner -import desktop/design-system/qml -input desktop/shell/tests
import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 1024
    height: 768

    TopBarSurface {
        id: topBar
        width: parent.width
        height: implicitHeight
    }
    BottomBarSurface {
        id: bottomBar
        anchors.bottom: parent.bottom
    }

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
            compare(bottomBar.radius, Tokens.radius.xlarge)
            compare(bottomBar.height, Tokens.size.dockIcon + 2 * Tokens.spacing.xs)
            verify(bottomBar.width > bottomBar.height, "bottom bar is wider than tall")
            verify(Qt.colorEqual(bottomBar.color, Tokens.material.dock))
        }

        function test_followsDarkMode() {
            // Copy as strings: a color read from a property is a live reference.
            const lightTop = String(topBar.color)
            const lightBottom = String(bottomBar.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(topBar.color, lightTop))
            verify(!Qt.colorEqual(bottomBar.color, lightBottom))
            verify(Qt.colorEqual(topBar.color, Tokens.material.bar))
        }

        function test_translucentUnlessReduced() {
            verify(topBar.color.a < 1, "top bar is a translucent material by default")
            verify(bottomBar.color.a < 1)
            Tokens.reduceTransparency = true
            compare(topBar.color.a, 1, "reduce transparency makes the top bar opaque")
            compare(bottomBar.color.a, 1)
            compare(topBar.height, Tokens.size.menuBarHeight, "layout does not change")
        }

        function test_accessibleNames() {
            compare(topBar.Accessible.name, "Menu bar")
            compare(bottomBar.Accessible.name, "Dock")
        }
    }
}
