import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 400
    height: 300

    WallpaperSurface {
        id: wallpaper
        anchors.fill: parent
    }

    TestCase {
        name: "Wallpaper"
        when: windowShown

        function cleanup() {
            Tokens.reduceMotion = false
            Tokens.dark = false
            tryVerify(() => Qt.colorEqual(wallpaper.base, Tokens.color.wallpaperBase))
        }

        function luminance(c) {
            return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        }

        function test_colorsComeFromTokens() {
            verify(Qt.colorEqual(wallpaper.base, Tokens.color.wallpaperBase))
            verify(Qt.colorEqual(wallpaper.deep, Tokens.color.wallpaperDeep))
            verify(Qt.colorEqual(wallpaper.warm, Tokens.color.wallpaperGlowWarm))
            verify(Qt.colorEqual(wallpaper.cool, Tokens.color.wallpaperGlowCool))
            verify(Qt.colorEqual(wallpaper.ribbon, Tokens.color.wallpaperRibbon))
        }

        function test_crossFadesToDark() {
            compare(wallpaper.fadeDuration, Tokens.motion.slow)
            const lightBase = String(wallpaper.base)
            Tokens.dark = true
            // Mid-fade the color is neither light nor dark yet
            verify(!Qt.colorEqual(wallpaper.base, Tokens.color.wallpaperBase), "fade has started, not jumped")
            tryVerify(() => Qt.colorEqual(wallpaper.base, Tokens.color.wallpaperBase), 2000)
            verify(!Qt.colorEqual(wallpaper.base, lightBase))
        }

        function test_reduceMotionSwitchesWithoutFade() {
            Tokens.reduceMotion = true
            compare(wallpaper.fadeDuration, 0)
            Tokens.dark = true
            tryVerify(() => Qt.colorEqual(wallpaper.base, Tokens.color.wallpaperBase), 200)
        }

        function test_rendersLighterInLightMode() {
            const light = grabImage(wallpaper)
            const lightPixel = light.pixel(20, 20)
            Tokens.dark = true
            tryVerify(() => Qt.colorEqual(wallpaper.ribbon, Tokens.color.wallpaperRibbon), 2000)
            wait(50)
            const dark = grabImage(wallpaper)
            verify(luminance(lightPixel) > luminance(dark.pixel(20, 20)) + 0.3,
                   "light wallpaper is clearly lighter than dark")
            // The art is not a flat fill: corners differ.
            verify(!Qt.colorEqual(dark.pixel(10, 10), dark.pixel(390, 290)))
        }

        function test_decorativeForAccessibility() {
            verify(wallpaper.Accessible.ignored)
        }
    }
}
