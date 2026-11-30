// The built-in JadroOS wallpaper: an original abstract composition (a deep color field,
// two soft glows and two flowing ribbons), drawn live so it is sharp at any resolution.
// All colors come from Tokens; on a light/dark change they cross-fade.
// Plain Qt Quick (no Quickshell types) so Qt Quick Test can load it.
import QtQuick
import QtQuick.Shapes
import JadroOS.DesignSystem

Item {
    id: wallpaper

    // Cross-fade time for appearance changes (0 with reduce motion).
    readonly property int fadeDuration: Tokens.motion.slow

    // Colors in use, animated towards the current Tokens values.
    property color base: Tokens.color.wallpaperBase
    property color deep: Tokens.color.wallpaperDeep
    property color warm: Tokens.color.wallpaperGlowWarm
    property color cool: Tokens.color.wallpaperGlowCool
    property color ribbon: Tokens.color.wallpaperRibbon

    Behavior on base { ColorAnimation { duration: wallpaper.fadeDuration } }
    Behavior on deep { ColorAnimation { duration: wallpaper.fadeDuration } }
    Behavior on warm { ColorAnimation { duration: wallpaper.fadeDuration } }
    Behavior on cool { ColorAnimation { duration: wallpaper.fadeDuration } }
    Behavior on ribbon { ColorAnimation { duration: wallpaper.fadeDuration } }

    // Decorative only.
    Accessible.ignored: true

    function clear(c: color): color {
        return Qt.rgba(c.r, c.g, c.b, 0)
    }
    function faded(c: color, alpha: real): color {
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    // Base field: lighter at the top, deeper towards the bottom.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: wallpaper.base }
            GradientStop { position: 1.0; color: wallpaper.deep }
        }
    }

    Shape {
        id: art
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real w: width
        readonly property real h: height
        readonly property real span: Math.max(w, h)

        // Warm glow, upper right
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: art.w * 0.82; centerY: art.h * 0.18
                focalX: centerX; focalY: centerY
                centerRadius: art.span * 0.55
                GradientStop { position: 0.0; color: wallpaper.faded(wallpaper.warm, 0.85) }
                GradientStop { position: 1.0; color: wallpaper.clear(wallpaper.warm) }
            }
            PathRectangle { width: art.w; height: art.h }
        }
        // Cool glow, lower left
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: art.w * 0.12; centerY: art.h * 0.86
                focalX: centerX; focalY: centerY
                centerRadius: art.span * 0.6
                GradientStop { position: 0.0; color: wallpaper.faded(wallpaper.cool, 0.8) }
                GradientStop { position: 1.0; color: wallpaper.clear(wallpaper.cool) }
            }
            PathRectangle { width: art.w; height: art.h }
        }
        // Wide ribbon sweeping from the left edge down to the right edge
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: art.h * 0.4
                x2: art.w; y2: art.h * 0.75
                GradientStop { position: 0.0; color: wallpaper.faded(wallpaper.ribbon, 0.0) }
                GradientStop { position: 0.45; color: wallpaper.faded(wallpaper.ribbon, 0.28) }
                GradientStop { position: 1.0; color: wallpaper.faded(wallpaper.ribbon, 0.06) }
            }
            startX: 0; startY: art.h * 0.52
            PathCubic {
                x: art.w; y: art.h * 0.62
                control1X: art.w * 0.35; control1Y: art.h * 0.30
                control2X: art.w * 0.62; control2Y: art.h * 0.92
            }
            PathLine { x: art.w; y: art.h * 0.78 }
            PathCubic {
                x: 0; y: art.h * 0.66
                control1X: art.w * 0.62; control1Y: art.h * 1.05
                control2X: art.w * 0.35; control2Y: art.h * 0.45
            }
        }
        // Thin ribbon above it, for depth
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: art.w; y2: 0
                GradientStop { position: 0.0; color: wallpaper.faded(wallpaper.ribbon, 0.18) }
                GradientStop { position: 0.6; color: wallpaper.faded(wallpaper.ribbon, 0.10) }
                GradientStop { position: 1.0; color: wallpaper.faded(wallpaper.ribbon, 0.0) }
            }
            startX: 0; startY: art.h * 0.44
            PathCubic {
                x: art.w; y: art.h * 0.50
                control1X: art.w * 0.30; control1Y: art.h * 0.26
                control2X: art.w * 0.66; control2Y: art.h * 0.80
            }
            PathLine { x: art.w; y: art.h * 0.54 }
            PathCubic {
                x: 0; y: art.h * 0.49
                control1X: art.w * 0.66; control1Y: art.h * 0.86
                control2X: art.w * 0.30; control2Y: art.h * 0.32
            }
        }
    }
}
