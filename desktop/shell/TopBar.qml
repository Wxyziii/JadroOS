// Full-width bar along the top edge. Empty in T0.8; the menu bar fills it in T1.2.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Tokens.size.menuBarHeight
    color: "transparent"
    WlrLayershell.namespace: "jadro-topbar"
    WlrLayershell.layer: WlrLayer.Top
    // Windows (and maximized windows) stay below the bar.
    exclusiveZone: implicitHeight

    TopBarSurface {
        anchors.fill: parent
    }
}
