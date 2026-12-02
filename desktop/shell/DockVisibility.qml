// Whether the Dock is out of sight on a screen: yes while a full screen or zoomed (maximized)
// window is on it, until the pointer rests at the bottom edge or the keyboard is in the Dock.
// Plain Qt Quick so it can be unit-tested; BottomBar.qml applies it.
import QtQuick

Item {
    id: visibility

    visible: false

    // DockData.windows, the screen's geometry and the desktop in view.
    property var windows: []
    property rect screenGeometry
    property var currentDesktop
    // Pointer on the bottom edge (or in the revealed Dock), and the Dock's keyboard mode.
    property bool pointerInside: false
    property bool keyboardActive: false
    // The pointer must rest at the edge this long, so brushing it doesn't pop the Dock up.
    property int revealDelay: 150
    property int leaveDelay: 350

    // Any such window on this screen, not only the focused one: focus moves to menus and
    // dialogs, and the window would change size each time.
    readonly property bool covered: windows.some(w => (w.fullScreen || w.maximized) && !w.minimized
        && w.screen.x === screenGeometry.x && w.screen.y === screenGeometry.y
        && w.screen.width === screenGeometry.width && w.screen.height === screenGeometry.height
        && (w.onAllDesktops || w.desktops.some(d => String(d) === String(currentDesktop))))
    property bool revealed: false
    readonly property bool hidden: covered && !revealed && !keyboardActive

    onCoveredChanged: revealed = false
    onPointerInsideChanged: {
        timer.interval = pointerInside ? revealDelay : leaveDelay
        timer.restart()
    }
    Timer {
        id: timer
        onTriggered: visibility.revealed = visibility.covered && visibility.pointerInside
    }
}
