// Floating bar centered at the bottom edge. Empty in T0.8; the Dock fills it in T1.3.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    id: bar
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: surface.implicitHeight + Tokens.spacing.xs
    color: "transparent"
    WlrLayershell.namespace: "jadro-bottombar"
    WlrLayershell.layer: WlrLayer.Top
    exclusiveZone: implicitHeight
    // Only the visible surface takes input; clicks beside it reach the windows below.
    mask: Region {
        item: surface
    }

    BottomBarSurface {
        id: surface
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
        }
    }
}
