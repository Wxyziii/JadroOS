// The Dock (T1.3): a layer-shell window along the bottom edge hosting DockSurface.
// Only the resting panel height is reserved; magnified icons and the name label grow into
// the window's transparent headroom, which takes input only while the pointer is in the Dock.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    id: bar

    required property DockData dockData
    // Keyboard mode: the Dock holds keyboard focus (IPC "dock focus", later a shortcut).
    property bool keyboardActive: false
    readonly property DockSurface surface: dock

    // Activation requested (by click or keyboard); shell.qml leaves keyboard mode first.
    signal activationRequested(int index)

    anchors {
        bottom: true
        left: true
        right: true
    }
    readonly property real bottomMargin: Tokens.spacing.xs
    implicitHeight: dock.implicitHeight + bottomMargin
    color: "transparent"
    WlrLayershell.namespace: "jadro-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: keyboardActive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Reserve only the resting panel, not the magnification headroom.
    exclusiveZone: dock.panelHeight + bottomMargin
    mask: Region {
        item: inputArea
    }

    function focusDock() {
        keyboardActive = true
        dock.focusItem(0)
    }
    // Icon i's center: x on the screen, and distance up from the screen's bottom edge
    // (the window sits on that edge). For tests and IPC.
    function iconCenter(i: int): point {
        const icon = dock.iconAt(i)
        if (!icon)
            return Qt.point(-1, -1)
        const p = icon.mapToItem(dock.parent, icon.width / 2, icon.height / 2)
        return Qt.point(Math.round(p.x), Math.round(bar.height - p.y))
    }
    function leave() {
        keyboardActive = false
        dock.keyboardMode = false
        dock.currentIndex = -1
    }

    // Input region: the panel at rest, the whole Dock area while hovered or in keyboard mode.
    Item {
        id: inputArea
        readonly property bool expanded: dock.hovering || bar.keyboardActive
        x: expanded ? dock.x : dock.x + (dock.width - width) / 2
        y: expanded ? dock.y : dock.y + dock.height - dock.panelHeight
        width: expanded ? dock.width : dock.restingWidth
        height: expanded ? dock.height : dock.panelHeight
    }

    // Icon rectangles for KWin's minimize animation (T2.4): republished when icons move or
    // windows come and go, at most every `interval` ms while icons keep moving (magnifying).
    Timer {
        id: publishTimer
        interval: 100
        onTriggered: bar.publishIconGeometry()
    }
    function schedulePublish() {
        if (!publishTimer.running)
            publishTimer.start()
    }
    function publishIconGeometry() {
        for (let i = 0; i < dock.items.length; i++)
            bar.dockData.publishIconGeometry(i, dock.iconAt(i))
    }
    Connections {
        target: bar.dockData
        function onWindowsChanged() {
            bar.schedulePublish()
        }
    }
    onWidthChanged: schedulePublish()
    onHeightChanged: schedulePublish()

    DockSurface {
        id: dock
        onIconsMoved: bar.schedulePublish()
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: bar.bottomMargin
        }
        width: implicitWidth
        height: implicitHeight
        // Centered in a full-width window: the center is fixed.
        centerSceneX: bar.width / 2
        items: bar.dockData.surfaceItems
        separatorIndex: bar.dockData.model.separatorIndex
        magnification: bar.dockData.magnification
        onActivated: index => bar.activationRequested(index)
        onReleased: bar.leave()
    }
}
