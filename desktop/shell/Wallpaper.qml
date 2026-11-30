// Full-screen wallpaper on the layer-shell background layer, behind every window.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Tokens.color.wallpaperBase
    WlrLayershell.namespace: "jadro-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    // Cover the whole screen, including the space the bars reserve (they are translucent).
    exclusionMode: ExclusionMode.Ignore

    WallpaperSurface {
        anchors.fill: parent
    }
}
