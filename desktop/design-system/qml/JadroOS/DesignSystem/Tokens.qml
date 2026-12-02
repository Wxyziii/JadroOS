// GENERATED FILE. Do not edit by hand.
// Source: desktop/design-system/tokens.json
// Regenerate: python3 desktop/design-system/generate_tokens.py
pragma Singleton
import QtQuick

QtObject {
    id: root

    // Appearance switches. The shell sets these from user settings.
    property bool dark: false
    property bool highContrast: false
    property bool reduceMotion: false
    property bool reduceTransparency: false
    // Whether the compositor blurs what is behind translucent surfaces. The shell
    // sets it once KWin's blur runs; without blur, floating materials are opaque.
    property bool blurBehind: false

    // Fonts
    readonly property string fontFamily: "Inter"
    readonly property list<string> fontFallbacks: ["Noto Sans", "sans-serif"]
    readonly property string monoFontFamily: "JetBrains Mono"
    readonly property list<string> monoFontFallbacks: ["Noto Sans Mono", "monospace"]

    component ColorSet: QtObject {
        required property color windowBackground
        required property color contentBackground
        required property color underPageBackground
        required property color label
        required property color secondaryLabel
        required property color tertiaryLabel
        required property color separator
        required property color controlFill
        required property color controlFillHover
        required property color controlFillPressed
        required property color accent
        required property color accentForeground
        required property color focusRing
        required property color selection
        required property color selectionInactive
        required property color destructive
        required property color warning
        required property color success
        required property color trafficClose
        required property color trafficMinimize
        required property color trafficZoom
        required property color trafficInactive
        required property color trafficGlyph
        required property color shadow
        required property color glassRim
        required property color glassSheen
        required property color glassOutline
        required property color wallpaperBase
        required property color wallpaperDeep
        required property color wallpaperGlowWarm
        required property color wallpaperGlowCool
        required property color wallpaperRibbon
    }
    component MaterialSet: QtObject {
        required property color bar
        required property color dock
        required property color popover
        required property color sidebar
    }
    component RadiusSet: QtObject {
        readonly property int small: 6
        readonly property int medium: 10
        readonly property int large: 16
        readonly property int xlarge: 24
    }
    component SpacingSet: QtObject {
        readonly property int xxs: 4
        readonly property int xs: 8
        readonly property int s: 12
        readonly property int m: 16
        readonly property int l: 24
        readonly property int xl: 32
    }
    component SizeSet: QtObject {
        readonly property int menuBarHeight: 24
        readonly property int titleBarHeight: 28
        readonly property int windowResizeArea: 6
        readonly property int targetMinimum: 24
        readonly property int targetLarge: 44
        readonly property int focusRingWidth: 3
        readonly property int hairline: 1
        readonly property int trafficLightDiameter: 12
        readonly property int trafficLightSpacing: 8
        readonly property int dockIcon: 56
        readonly property int dockIconMagnified: 96
    }
    component TextStyle: QtObject {
        required property string family
        required property int size
        required property int weight
        required property int lineHeight
        required property real letterSpacing
        readonly property font font: Qt.font({ family: family, pixelSize: size, weight: weight, letterSpacing: letterSpacing })
    }
    component TextStyleSet: QtObject {
        required property TextStyle largeTitle
        required property TextStyle title1
        required property TextStyle title2
        required property TextStyle title3
        required property TextStyle headline
        required property TextStyle body
        required property TextStyle callout
        required property TextStyle subheadline
        required property TextStyle footnote
        required property TextStyle caption
    }
    component Shadow: QtObject {
        required property int offsetY
        required property int blur
    }
    component ShadowSet: QtObject {
        required property Shadow small
        required property Shadow popover
        required property Shadow window
    }
    component MotionSet: QtObject {
        // Durations in ms (0 when reduceMotion is on)
        required property int fast
        required property int normal
        required property int slow
        required property int window
        // Cubic bezier curves for easing.type: Easing.BezierSpline
        required property list<real> standard
        required property list<real> decelerate
        required property list<real> accelerate
    }

    readonly property ColorSet color: root.highContrast
        ? (root.dark ? root._darkHighContrastColors : root._lightHighContrastColors)
        : (root.dark ? root._darkColors : root._lightColors)
    readonly property MaterialSet material: root.dark ? root._darkMaterials : root._lightMaterials
    readonly property RadiusSet radius: RadiusSet {}
    readonly property SpacingSet spacing: SpacingSet {}
    readonly property SizeSet size: SizeSet {}
    readonly property TextStyleSet text: TextStyleSet {
        largeTitle: TextStyle { family: root.fontFamily; size: 26; weight: 700; lineHeight: 32; letterSpacing: -0.53 }
        title1: TextStyle { family: root.fontFamily; size: 22; weight: 600; lineHeight: 26; letterSpacing: -0.4 }
        title2: TextStyle { family: root.fontFamily; size: 17; weight: 600; lineHeight: 22; letterSpacing: -0.22 }
        title3: TextStyle { family: root.fontFamily; size: 15; weight: 600; lineHeight: 20; letterSpacing: -0.13 }
        headline: TextStyle { family: root.fontFamily; size: 13; weight: 600; lineHeight: 16; letterSpacing: -0.04 }
        body: TextStyle { family: root.fontFamily; size: 13; weight: 400; lineHeight: 16; letterSpacing: -0.04 }
        callout: TextStyle { family: root.fontFamily; size: 12; weight: 400; lineHeight: 15; letterSpacing: 0.01 }
        subheadline: TextStyle { family: root.fontFamily; size: 11; weight: 400; lineHeight: 14; letterSpacing: 0.05 }
        footnote: TextStyle { family: root.fontFamily; size: 10; weight: 400; lineHeight: 13; letterSpacing: 0.1 }
        caption: TextStyle { family: root.fontFamily; size: 10; weight: 500; lineHeight: 13; letterSpacing: 0.1 }
    }
    readonly property ShadowSet shadow: ShadowSet {
        small: Shadow { offsetY: 1; blur: 3 }
        popover: Shadow { offsetY: 8; blur: 24 }
        window: Shadow { offsetY: 16; blur: 48 }
    }
    readonly property MotionSet motion: MotionSet {
        fast: root.reduceMotion ? 0 : 150
        normal: root.reduceMotion ? 0 : 200
        slow: root.reduceMotion ? 0 : 250
        window: root.reduceMotion ? 0 : 400
        standard: [0.25, 0.1, 0.25, 1, 1, 1]
        decelerate: [0, 0, 0.2, 1, 1, 1]
        accelerate: [0.4, 0, 1, 1, 1, 1]
    }

    readonly property ColorSet _lightColors: ColorSet {
        windowBackground: "#ffececee"
        contentBackground: "#ffffffff"
        underPageBackground: "#ffe2e2e5"
        label: "#ff1c1c1e"
        secondaryLabel: "#ff5c5c62"
        tertiaryLabel: "#ff8e8e94"
        separator: "#1f000000"
        controlFill: "#0d000000"
        controlFillHover: "#17000000"
        controlFillPressed: "#24000000"
        accent: "#ff1f6ae0"
        accentForeground: "#ffffffff"
        focusRing: "#d91f6ae0"
        selection: "#ff1f6ae0"
        selectionInactive: "#ffdcdce0"
        destructive: "#ffd93a30"
        warning: "#ffc96a00"
        success: "#ff2e8a3e"
        trafficClose: "#fff2605a"
        trafficMinimize: "#fff5be4f"
        trafficZoom: "#ff5bc657"
        trafficInactive: "#2e000000"
        trafficGlyph: "#99000000"
        shadow: "#40000000"
        glassRim: "#d9ffffff"
        glassSheen: "#33ffffff"
        glassOutline: "#24000000"
        wallpaperBase: "#ffdce6f2"
        wallpaperDeep: "#ff9db8dc"
        wallpaperGlowWarm: "#fff6c9a8"
        wallpaperGlowCool: "#ffb7d9e8"
        wallpaperRibbon: "#ffffffff"
    }
    readonly property ColorSet _darkColors: ColorSet {
        windowBackground: "#ff2a2a2d"
        contentBackground: "#ff1e1e20"
        underPageBackground: "#ff18181a"
        label: "#fff2f2f4"
        secondaryLabel: "#ffa6a6ad"
        tertiaryLabel: "#ff76767c"
        separator: "#1fffffff"
        controlFill: "#17ffffff"
        controlFillHover: "#24ffffff"
        controlFillPressed: "#33ffffff"
        accent: "#ff2a70e0"
        accentForeground: "#ffffffff"
        focusRing: "#b35c9bff"
        selection: "#ff2f6fd6"
        selectionInactive: "#ff3a3a3e"
        destructive: "#ffff5a4e"
        warning: "#ffffa43a"
        success: "#ff4cc860"
        trafficClose: "#fff2605a"
        trafficMinimize: "#fff5be4f"
        trafficZoom: "#ff5bc657"
        trafficInactive: "#2effffff"
        trafficGlyph: "#99000000"
        shadow: "#80000000"
        glassRim: "#59ffffff"
        glassSheen: "#14ffffff"
        glassOutline: "#73000000"
        wallpaperBase: "#ff0e1424"
        wallpaperDeep: "#ff1b2547"
        wallpaperGlowWarm: "#ff6a3a5c"
        wallpaperGlowCool: "#ff1d5a73"
        wallpaperRibbon: "#ff6a86c8"
    }
    readonly property ColorSet _lightHighContrastColors: ColorSet {
        windowBackground: "#ffececee"
        contentBackground: "#ffffffff"
        underPageBackground: "#ffe2e2e5"
        label: "#ff000000"
        secondaryLabel: "#ff2e2e32"
        tertiaryLabel: "#ff55555a"
        separator: "#80000000"
        controlFill: "#26000000"
        controlFillHover: "#17000000"
        controlFillPressed: "#24000000"
        accent: "#ff0a4cb8"
        accentForeground: "#ffffffff"
        focusRing: "#ff0a4cb8"
        selection: "#ff1f6ae0"
        selectionInactive: "#ffdcdce0"
        destructive: "#ffd93a30"
        warning: "#ffc96a00"
        success: "#ff2e8a3e"
        trafficClose: "#fff2605a"
        trafficMinimize: "#fff5be4f"
        trafficZoom: "#ff5bc657"
        trafficInactive: "#2e000000"
        trafficGlyph: "#99000000"
        shadow: "#40000000"
        glassRim: "#d9ffffff"
        glassSheen: "#33ffffff"
        glassOutline: "#24000000"
        wallpaperBase: "#ffdce6f2"
        wallpaperDeep: "#ff9db8dc"
        wallpaperGlowWarm: "#fff6c9a8"
        wallpaperGlowCool: "#ffb7d9e8"
        wallpaperRibbon: "#ffffffff"
    }
    readonly property ColorSet _darkHighContrastColors: ColorSet {
        windowBackground: "#ff2a2a2d"
        contentBackground: "#ff1e1e20"
        underPageBackground: "#ff18181a"
        label: "#ffffffff"
        secondaryLabel: "#ffd8d8de"
        tertiaryLabel: "#ffb4b4ba"
        separator: "#80ffffff"
        controlFill: "#33ffffff"
        controlFillHover: "#24ffffff"
        controlFillPressed: "#33ffffff"
        accent: "#ff6fa6ff"
        accentForeground: "#ff000000"
        focusRing: "#ff9cc2ff"
        selection: "#ff2f6fd6"
        selectionInactive: "#ff3a3a3e"
        destructive: "#ffff5a4e"
        warning: "#ffffa43a"
        success: "#ff4cc860"
        trafficClose: "#fff2605a"
        trafficMinimize: "#fff5be4f"
        trafficZoom: "#ff5bc657"
        trafficInactive: "#2effffff"
        trafficGlyph: "#99000000"
        shadow: "#80000000"
        glassRim: "#59ffffff"
        glassSheen: "#14ffffff"
        glassOutline: "#73000000"
        wallpaperBase: "#ff0e1424"
        wallpaperDeep: "#ff1b2547"
        wallpaperGlowWarm: "#ff6a3a5c"
        wallpaperGlowCool: "#ff1d5a73"
        wallpaperRibbon: "#ff6a86c8"
    }
    // Materials turn opaque with reduceTransparency or highContrast; floating ones (over
    // windows) also without blurBehind, so windows never show through. Layout never changes.
    readonly property MaterialSet _lightMaterials: MaterialSet {
        bar: (root.reduceTransparency || root.highContrast) ? "#fff6f6f8" : root.blurBehind ? "#59ffffff" : "#b8f6f6f8"
        dock: (root.reduceTransparency || root.highContrast) ? "#fff6f6f8" : root.blurBehind ? "#47ffffff" : "#99f6f6f8"
        popover: (root.reduceTransparency || root.highContrast || !root.blurBehind) ? "#fff8f8fa" : root.blurBehind ? "#8cfafafc" : "#e0f8f8fa"
        sidebar: (root.reduceTransparency || root.highContrast) ? "#ffeaeaed" : root.blurBehind ? "#b3f4f4f7" : "#cceaeaed"
    }
    readonly property MaterialSet _darkMaterials: MaterialSet {
        bar: (root.reduceTransparency || root.highContrast) ? "#ff1e1e20" : root.blurBehind ? "#661e1e22" : "#b81e1e20"
        dock: (root.reduceTransparency || root.highContrast) ? "#ff2a2a2d" : root.blurBehind ? "#522a2a30" : "#992a2a2d"
        popover: (root.reduceTransparency || root.highContrast || !root.blurBehind) ? "#ff2c2c30" : root.blurBehind ? "#a626262a" : "#e02c2c30"
        sidebar: (root.reduceTransparency || root.highContrast) ? "#ff232326" : root.blurBehind ? "#b8232326" : "#cc232326"
    }
}
