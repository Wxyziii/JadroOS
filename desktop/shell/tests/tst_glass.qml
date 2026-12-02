import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 300
    height: 200

    GlassSurface {
        id: glass
        width: 200
        height: 100
        radius: Tokens.radius.large
        color: Tokens.material.popover
    }

    TestCase {
        name: "Glass"
        when: windowShown

        function cleanup() {
            Tokens.blurBehind = false
            Tokens.reduceTransparency = false
            Tokens.highContrast = false
            glass.edges = true
        }

        function test_solidWithoutBlur() {
            verify(!glass.clear)
            verify(!findChild(glass, "sheen").visible)
            compare(glass.color.a, 1)
            verify(Qt.colorEqual(glass.border.color, Tokens.color.separator))
        }
        function test_glassWithBlur() {
            Tokens.blurBehind = true
            verify(glass.clear)
            verify(findChild(glass, "sheen").visible)
            verify(glass.color.a < 1)
            verify(Qt.colorEqual(glass.border.color, Tokens.color.glassOutline))
        }
        function test_accessibilitySettingsWin() {
            Tokens.blurBehind = true
            Tokens.reduceTransparency = true
            verify(!glass.clear)
            compare(glass.color.a, 1)
            Tokens.reduceTransparency = false
            Tokens.highContrast = true
            verify(!glass.clear)
            compare(glass.color.a, 1)
        }
        function test_noEdges() {
            Tokens.blurBehind = true
            glass.edges = false
            compare(glass.border.width, 0)
            compare(findChild(glass, "sheen").border.width, 0)
        }
    }
}
