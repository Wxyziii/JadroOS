// The JadroOS mark: a nucleus ("jadro") inside an open orbit, with a small body at the gap.
// Original artwork drawn with shapes, so it stays sharp at any (fractional) scale.
import QtQuick
import QtQuick.Shapes
import JadroOS.DesignSystem

Item {
    id: mark

    property color color: Tokens.color.label

    implicitWidth: 16
    implicitHeight: 16

    // Strokes scale with the mark, but never get thinner than a hairline-and-a-half.
    readonly property real stroke: Math.max(1.4, width * 0.11)
    readonly property real ring: (Math.min(width, height) - stroke) / 2

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // Orbit: open at the upper right.
        ShapePath {
            strokeColor: mark.color
            strokeWidth: mark.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: mark.width / 2
                centerY: mark.height / 2
                radiusX: mark.ring
                radiusY: mark.ring
                startAngle: -20
                sweepAngle: 290
            }
        }
        // Nucleus.
        ShapePath {
            strokeColor: "transparent"
            fillColor: mark.color
            PathAngleArc {
                centerX: mark.width / 2
                centerY: mark.height / 2
                radiusX: mark.width * 0.2
                radiusY: mark.width * 0.2
                startAngle: 0
                sweepAngle: 360
            }
        }
        // The small body in the orbit's gap.
        ShapePath {
            strokeColor: "transparent"
            fillColor: mark.color
            PathAngleArc {
                centerX: mark.width / 2 + mark.ring * Math.cos(-55 * Math.PI / 180)
                centerY: mark.height / 2 + mark.ring * Math.sin(-55 * Math.PI / 180)
                radiusX: mark.stroke * 0.85
                radiusY: mark.stroke * 0.85
                startAngle: 0
                sweepAngle: 360
            }
        }
    }
}
