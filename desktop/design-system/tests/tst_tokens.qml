import QtQuick
import QtTest
import JadroOS.DesignSystem

TestCase {
    name: "Tokens"

    function cleanup() {
        Tokens.dark = false
        Tokens.highContrast = false
        Tokens.reduceMotion = false
        Tokens.reduceTransparency = false
        Tokens.blurBehind = false
    }

    function test_lightAndDarkDiffer() {
        const light = Tokens.color.windowBackground
        const lightLabel = Tokens.color.label
        Tokens.dark = true
        verify(!Qt.colorEqual(Tokens.color.windowBackground, light), "window background changes in dark mode")
        verify(!Qt.colorEqual(Tokens.color.label, lightLabel), "label changes in dark mode")
        verify(Tokens.color.label.hslLightness > Tokens.color.windowBackground.hslLightness,
               "dark mode: label is lighter than the background")
    }

    function test_highContrastOverridesAndFallsBack() {
        Tokens.highContrast = true
        verify(Qt.colorEqual(Tokens.color.label, "#000000"), "light high-contrast label is black")
        // A token with no high-contrast override falls back to its normal value
        Tokens.highContrast = false
        const normal = Tokens.color.windowBackground
        Tokens.highContrast = true
        verify(Qt.colorEqual(Tokens.color.windowBackground, normal))
    }

    function test_materialsTurnOpaque() {
        verify(Tokens.material.bar.a < 1, "bar material is translucent by default")
        Tokens.reduceTransparency = true
        compare(Tokens.material.bar.a, 1)
        compare(Tokens.material.dock.a, 1)
        Tokens.reduceTransparency = false
        Tokens.highContrast = true
        compare(Tokens.material.dock.a, 1, "high contrast also makes materials opaque")
    }

    function test_floatingMaterialsNeedBlur() {
        compare(Tokens.material.popover.a, 1, "without blur, popovers hide the windows behind them")
        verify(Tokens.material.bar.a < 1, "the bar keeps its tint over the wallpaper")
        Tokens.blurBehind = true
        verify(Tokens.material.popover.a < 1, "translucent over blur")
        Tokens.highContrast = true
        compare(Tokens.material.popover.a, 1)
        Tokens.highContrast = false
        Tokens.blurBehind = false
    }

    function test_glassIsClearerThanThePlainMaterial() {
        for (const name of ["bar", "dock", "popover", "sidebar"]) {
            for (const dark of [false, true]) {
                Tokens.dark = dark
                Tokens.blurBehind = false
                const plain = Tokens.material[name].a
                Tokens.blurBehind = true
                verify(Tokens.material[name].a < plain, name + " is clearer over blur")
                Tokens.reduceTransparency = true
                compare(Tokens.material[name].a, 1, "reduce transparency wins over glass")
                Tokens.reduceTransparency = false
            }
        }
        Tokens.blurBehind = false
        Tokens.dark = false
    }

    function test_reduceMotionZeroesDurations() {
        verify(Tokens.motion.normal > 0)
        Tokens.reduceMotion = true
        compare(Tokens.motion.fast, 0)
        compare(Tokens.motion.normal, 0)
        compare(Tokens.motion.slow, 0)
    }

    function test_easingIsABezierSpline() {
        compare(Tokens.motion.standard.length, 6)
        compare(Tokens.motion.standard[4], 1)
        compare(Tokens.motion.standard[5], 1)
    }

    function test_typography() {
        compare(Tokens.text.body.font.pixelSize, Tokens.text.body.size)
        compare(Tokens.text.body.font.family, Tokens.fontFamily)
        compare(Tokens.text.headline.font.weight, Font.DemiBold)
        verify(Tokens.text.largeTitle.letterSpacing < 0, "large text is tracked tighter")
        verify(Tokens.text.footnote.letterSpacing > 0, "small text is tracked looser")
        // QFont stores letter spacing in 1/64 px steps
        fuzzyCompare(Tokens.text.footnote.font.letterSpacing, Tokens.text.footnote.letterSpacing, 1 / 64)
    }

    function test_sizes() {
        compare(Tokens.spacing.m, 16)
        verify(Tokens.size.targetLarge >= 44, "large targets are at least 44 px")
        verify(Tokens.radius.small < Tokens.radius.large)
    }
}
