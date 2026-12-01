import QtQuick
import QtTest
import ".."

TestCase {
    name: "Appearance"

    Appearance {
        id: appearance
    }

    function init() {
        appearance.mode = "auto"
        appearance.systemDark = false
    }

    function test_explicitModes() {
        appearance.mode = "dark"
        verify(appearance.dark)
        appearance.mode = "light"
        appearance.systemDark = true
        verify(!appearance.dark, "an explicit light mode ignores the system scheme")
    }

    function test_colorSchemesFollowExplicitModes() {
        compare(appearance.colorSchemes.length, 0, "auto follows the system scheme, applies none")
        appearance.mode = "dark"
        compare(appearance.colorSchemes, ["JadroOSDark", "BreezeDark"])
        appearance.mode = "light"
        appearance.systemDark = true
        compare(appearance.colorSchemes, ["JadroOSLight", "BreezeLight"])
        appearance.mode = "purple"
        compare(appearance.colorSchemes.length, 0)
    }

    function test_autoFollowsSystem() {
        verify(!appearance.dark)
        appearance.systemDark = true
        verify(appearance.dark)
    }

    function test_invalidModeFallsBackToAuto() {
        appearance.mode = "purple"
        compare(appearance.effectiveMode, "auto")
        appearance.systemDark = true
        verify(appearance.dark)
        appearance.mode = ""
        compare(appearance.effectiveMode, "auto")
    }

    function test_validation() {
        verify(appearance.isValid("light"))
        verify(appearance.isValid("dark"))
        verify(appearance.isValid("auto"))
        verify(!appearance.isValid("Dark"), "modes are case-sensitive")
        verify(!appearance.isValid(""))
    }

    function test_toggleFlipsWhatIsShown() {
        compare(appearance.toggled, "dark")
        appearance.systemDark = true
        compare(appearance.toggled, "light", "auto showing dark toggles to light")
    }
}
