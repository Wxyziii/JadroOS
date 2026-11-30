pragma ComponentBehavior: Bound
// Placeholder status icons (network, battery, Control Center). Original, simple shapes;
// not interactive until the real status items arrive (Control Center is T4.1).
import QtQuick
import QtQuick.Shapes
import JadroOS.DesignSystem

Row {
    id: icons
    spacing: Tokens.spacing.s
    readonly property int glyph: 14

    // Network: three arcs and a dot
    Item {
        objectName: "networkIcon"
        width: icons.glyph
        height: icons.glyph
        anchors.verticalCenter: parent.verticalCenter
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("Network (placeholder)")
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Tokens.color.label
                strokeWidth: 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 7; centerY: 12; radiusX: 10; radiusY: 10; startAngle: -130; sweepAngle: 80 }
            }
            ShapePath {
                strokeColor: Tokens.color.label
                strokeWidth: 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 7; centerY: 12; radiusX: 6; radiusY: 6; startAngle: -130; sweepAngle: 80 }
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: Tokens.color.label
                PathAngleArc { centerX: 7; centerY: 11.5; radiusX: 1.6; radiusY: 1.6; startAngle: 0; sweepAngle: 360 }
            }
        }
    }

    // Battery: outline, charge level and terminal
    Item {
        objectName: "batteryIcon"
        width: 22
        height: icons.glyph
        anchors.verticalCenter: parent.verticalCenter
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("Battery (placeholder)")
        Rectangle {
            x: 0; y: 3; width: 19; height: 9
            radius: 2.5
            color: "transparent"
            border.width: 1
            border.color: Tokens.color.secondaryLabel
            Rectangle {
                x: 2; y: 2; width: 11; height: 5
                radius: 1
                color: Tokens.color.label
            }
        }
        Rectangle {
            x: 19.5; y: 6; width: 1.5; height: 3
            radius: 0.75
            color: Tokens.color.secondaryLabel
        }
    }

    // Control Center: two stacked toggles
    Item {
        objectName: "controlCenterIcon"
        width: icons.glyph
        height: icons.glyph
        anchors.verticalCenter: parent.verticalCenter
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("Control Center (placeholder)")
        Repeater {
            model: 2
            delegate: Rectangle {
                required property int index
                x: 1
                y: 2 + index * 6
                width: 12
                height: 4.5
                radius: height / 2
                color: "transparent"
                border.width: 1.2
                border.color: Tokens.color.label
                Rectangle {
                    width: 3
                    height: 3
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.index === 0 ? parent.width - width - 1 : 1
                    color: Tokens.color.label
                }
            }
        }
    }
}
