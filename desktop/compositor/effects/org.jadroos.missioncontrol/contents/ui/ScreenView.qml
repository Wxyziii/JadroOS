pragma ComponentBehavior: Bound
// Mission Control on one screen, connected to KWin: the current space's windows and every
// space, as plain lists for MissionControlView, and what its signals ask for done in KWin.
import QtQuick
import org.kde.kwin as KWinComponents

Item {
    id: screenView

    readonly property QtObject targetScreen: KWinComponents.SceneView.screen
    readonly property var desktopList: KWinComponents.Workspace.desktops
    readonly property QtObject currentDesktop: KWinComponents.Workspace.currentDesktop

    // Rebuilt when windows or spaces change, and on demand after our own changes.
    property int revision: 0
    function refresh() {
        revision++
    }
    Connections {
        target: KWinComponents.Workspace
        function onWindowAdded() { screenView.refresh() }
        function onWindowRemoved() { screenView.refresh() }
        function onDesktopsChanged() { screenView.refresh() }
        function onCurrentDesktopChanged() { screenView.refresh() }
    }
    Connections {
        target: effect
        function onVisibleChanged() { screenView.refresh() }
    }

    // Windows Mission Control shows: what Alt+Tab would, on this screen, not minimized
    // (those are in the Dock).
    function shown(w: QtObject): bool {
        return (w.normalWindow || w.dialog) && !w.skipSwitcher && !w.minimized && !w.deleted
            && w.output === targetScreen
    }
    function onDesktop(w: QtObject, desktop: QtObject): bool {
        return w.onAllDesktops || w.desktops.indexOf(desktop) >= 0
    }
    function entry(w: QtObject): var {
        const g = w.frameGeometry
        const s = targetScreen.geometry
        return { key: w.internalId, caption: w.caption, x: g.x - s.x, y: g.y - s.y, width: g.width, height: g.height }
    }
    function windowsOn(desktop: QtObject, all: var): var {
        // Bottom of the stack first, so previews draw the top window last.
        return all.filter(w => onDesktop(w, desktop)).map(entry)
    }
    readonly property var allWindows: {
        void revision
        return KWinComponents.Workspace.stackingOrder.filter(w => shown(w))
    }
    // The shell's own surfaces on this screen (layer-shell windows KWin keeps out of Alt+Tab):
    // the wallpaper fills the screen at the bottom of the stack, the Dock spans its bottom edge.
    // KWin's DesktopBackground crashed KWin 6.8.3 here (in its component setup), and it would
    // only show desktop-type windows anyway.
    function shellSurface(pick: var): QtObject {
        void revision
        const s = targetScreen.geometry
        return KWinComponents.Workspace.stackingOrder.find(w => w.resourceClass === "quickshell"
            && w.output === targetScreen && !w.deleted && pick(w.frameGeometry, s)) ?? null
    }
    readonly property QtObject wallpaper: shellSurface((g, s) => g.x === s.x && g.y === s.y
        && g.width === s.width && g.height === s.height)
    readonly property QtObject dock: shellSurface((g, s) => g.width === s.width && g.height < s.height / 2
        && g.y + g.height === s.y + s.height)

    // Dock icons of running apps on this screen (the shell publishes them to KWin as the
    // windows' icon geometry): the top window of each app first, so a click opens that one.
    readonly property var dockTargets: {
        void revision
        const s = targetScreen.geometry
        return KWinComponents.Workspace.stackingOrder.slice().reverse()
            .filter(w => (w.normalWindow || w.dialog) && !w.deleted && w.iconGeometry.width > 0
                && w.iconGeometry.x >= s.x && w.iconGeometry.x < s.x + s.width
                && w.iconGeometry.y >= s.y && w.iconGeometry.y < s.y + s.height)
            .map(w => ({ key: w.internalId, x: w.iconGeometry.x - s.x, y: w.iconGeometry.y - s.y,
                width: w.iconGeometry.width, height: w.iconGeometry.height }))
    }

    function find(key: var): QtObject {
        return KWinComponents.Workspace.stackingOrder.find(w => w.internalId === key) ?? null
    }

    MissionControlView {
        id: view
        anchors.fill: parent
        focus: true
        activation: effect.activation
        reduceMotion: effect.reduceMotion
        windows: screenView.windowsOn(screenView.currentDesktop, screenView.allWindows)
        desktops: screenView.desktopList.map((d, i) => ({
            key: d.id,
            name: d.name.length > 0 ? d.name : qsTr("Desktop %1").arg(i + 1),
            windows: screenView.windowsOn(d, screenView.allWindows)
        }))
        currentDesktop: screenView.desktopList.indexOf(screenView.currentDesktop)
        dockTargets: screenView.dockTargets
        // Up to 20 spaces, as KWin allows.
        canAddDesktop: screenView.desktopList.length < 20
        // Below the area windows can be maximized into: the Dock's reserved strip.
        bottomInset: {
            void screenView.revision
            const s = screenView.targetScreen.geometry
            const a = KWinComponents.Workspace.clientArea(KWinComponents.Workspace.MaximizeArea, screenView.targetScreen, screenView.currentDesktop)
            return Math.max(0, s.y + s.height - (a.y + a.height))
        }

        thumbnail: KWinComponents.WindowThumbnail {
            property var windowKey
            wId: windowKey
        }
        background: KWinComponents.WindowThumbnail {
            wId: screenView.wallpaper ? screenView.wallpaper.internalId : undefined
        }
        // The Dock stays where it is, as on the reference. It's a picture: clicks on a running
        // app's icon are answered from dockTargets.
        foreground: KWinComponents.WindowThumbnail {
            readonly property rect g: screenView.dock ? screenView.dock.frameGeometry : Qt.rect(0, 0, 0, 0)
            visible: screenView.dock !== null
            wId: screenView.dock ? screenView.dock.internalId : undefined
            x: g.x - screenView.targetScreen.geometry.x
            y: g.y - screenView.targetScreen.geometry.y
            width: g.width
            height: g.height
        }

        onWindowActivated: key => {
            const w = screenView.find(key)
            if (w) {
                // From the Dock it may be minimized or on another space.
                if (w.minimized)
                    w.minimized = false
                KWinComponents.Workspace.activeWindow = w
            }
            effect.hide()
        }
        onDesktopActivated: index => {
            KWinComponents.Workspace.currentDesktop = screenView.desktopList[index]
            effect.hide()
        }
        onDesktopShown: index => {
            KWinComponents.Workspace.currentDesktop = screenView.desktopList[index]
        }
        onWindowMovedToDesktop: (key, index) => {
            const w = screenView.find(key)
            if (w)
                w.desktops = [screenView.desktopList[index]]
            screenView.refresh()
        }
        onDesktopAdded: KWinComponents.Workspace.createDesktop(screenView.desktopList.length, "")
        onDesktopRemoved: index => KWinComponents.Workspace.removeDesktop(screenView.desktopList[index])
        onDismissed: effect.hide()
    }
}
