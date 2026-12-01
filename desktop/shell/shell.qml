pragma ComponentBehavior: Bound
// JadroOS shell entry point, run by Quickshell (ADR-0005).
// Needs desktop/design-system/qml on QML_IMPORT_PATH; tools/dev-nested.sh sets it.
import QtQuick
import Quickshell
import Quickshell.Io
import JadroOS.DesignSystem

ShellRoot {
    id: shell

    // Light/dark/auto, saved across restarts. Missing or unreadable file: "auto".
    FileView {
        id: appearanceFile
        path: Quickshell.statePath("appearance.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // A missing file just means nothing was chosen yet.
        printErrors: false
        adapter: savedAppearance // qmllint disable missing-type
    }
    // Declared outside FileView so qmllint can resolve the id (Quickshell's qmltypes
    // don't export FileView's adapter property type).
    JsonAdapter {
        id: savedAppearance
        property string mode: "auto"
        property bool reduceMotion: false
    }

    Appearance {
        id: appearance
        mode: savedAppearance.mode
    }

    Binding {
        target: Tokens
        property: "dark"
        value: appearance.dark
    }
    Binding {
        target: Tokens
        property: "reduceMotion"
        value: savedAppearance.reduceMotion
    }

    // An explicit light or dark choice is applied to the whole system (KDE color scheme).
    SystemColorScheme {
        id: systemColorScheme
        schemes: appearance.colorSchemes
    }

    // KWin's JadroOS effects follow the shell's reduce motion setting.
    CompositorSettings {
        id: compositorSettings
        reduceMotion: savedAppearance.reduceMotion
    }

    // Focused app (KDE task model, ADR-0005) and what the menu bar shows for it.
    FocusedApp {
        id: focusedAppModel
    }
    AppMenuModel {
        id: appMenuModel
        hasApp: focusedAppModel.hasApp
        appName: focusedAppModel.appName
        appId: focusedAppModel.appId
        windowTitle: focusedAppModel.windowTitle
    }
    // Dock data (pinned apps, windows, launching), shared by the Dock on every screen.
    DockData {
        id: dockDataModel
    }

    // While the menu bar or the Dock holds the keyboard, KWin deactivates the app's window:
    // keep showing that app and give its window focus back afterwards.
    Binding {
        target: focusedAppModel
        property: "frozen"
        value: topBars.instances.some(s => s.topBar.wantsKeyboard || s.dock.keyboardActive)
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Fallback "About <App>": a normal window, so it gets the JadroOS decoration.
    FloatingWindow {
        id: aboutWindow
        property string name
        property string appId
        property bool isSystem
        title: qsTr("About %1").arg(name)
        implicitWidth: aboutContent.implicitWidth
        implicitHeight: aboutContent.implicitHeight
        color: Tokens.color.windowBackground
        visible: false
        onVisibleChanged: if (visible) aboutContent.forceActiveFocus()

        function showFor(appName: string, id: string, system: bool) {
            name = appName
            appId = id
            isSystem = system
            visible = true
        }

        AboutContent {
            id: aboutContent
            anchors.fill: parent
            focus: true
            name: aboutWindow.name
            appId: aboutWindow.appId
            isSystem: aboutWindow.isSystem
            onCloseRequested: aboutWindow.visible = false
        }
    }

    // Menu bar control (a global shortcut binds "focus" in T1.6) and state for tests:
    //   quickshell ipc --path desktop/shell/shell.qml call menubar focus
    // The menu bar on the first screen (IPC targets it).
    function firstTopBar(): TopBar {
        return topBars.instances.length > 0 ? topBars.instances[0].topBar : null
    }

    IpcHandler {
        target: "menubar"
        function focus(): string {
            const bar = shell.firstTopBar()
            if (!bar)
                return "error: no menu bar"
            bar.focusMenuBar()
            return "focused"
        }
        function open(): string {
            const bar = shell.firstTopBar()
            if (!bar)
                return "error: no menu bar"
            bar.openMenu(0, true)
            return "opened"
        }
        function close(): string {
            const bar = shell.firstTopBar()
            if (bar)
                bar.leave()
            return "closed"
        }
        function state(): string {
            const bar = shell.firstTopBar()
            return JSON.stringify({
                app: appMenuModel.displayName,
                hasApp: appMenuModel.hasApp,
                appId: appMenuModel.appId,
                menuOpen: bar ? bar.menuOpen : false,
                highlighted: bar ? bar.highlightedItem : -1,
                keyboardActive: bar ? bar.keyboardActive : false,
                aboutVisible: aboutWindow.visible,
                reduceMotion: Tokens.reduceMotion,
                dark: Tokens.dark
            })
        }
    }

    // Dock control (a global shortcut binds "focus" later) and state for tests.
    IpcHandler {
        target: "dock"

        function focus(): string {
            if (topBars.instances.length === 0)
                return "error: no dock"
            topBars.instances[0].dock.focusDock()
            return "focused"
        }
        function activate(index: int): string {
            return dockDataModel.activate(index)
        }
        function pin(desktopId: string): string {
            return dockDataModel.pin(desktopId) ? "pinned " + desktopId : "error: " + desktopId + " isn't installed"
        }
        function unpin(desktopId: string): string {
            return dockDataModel.unpin(desktopId) ? "unpinned " + desktopId : "error: " + desktopId + " isn't pinned"
        }
        function state(): string {
            const d = topBars.instances.length > 0 ? topBars.instances[0].dock : null
            return JSON.stringify({
                items: dockDataModel.model.items.map((i, n) => {
                    const c = d ? d.iconCenter(n) : Qt.point(-1, -1)
                    return { name: i.name, key: i.key, pinned: i.pinned, running: i.running, active: i.active,
                             windows: i.windowCount, launching: i.launching, x: c.x, fromBottom: c.y }
                }),
                separatorIndex: dockDataModel.model.separatorIndex,
                missingPins: dockDataModel.missingPins,
                magnification: dockDataModel.magnification,
                keyboardActive: d ? d.keyboardActive : false,
                focusedIndex: d ? d.surface.currentIndex : -1,
                hoveredIndex: d ? d.surface.hoveredIndex : -1,
                // Icon rectangles in the Dock's coordinates [x, y, width, height] (for tests).
                geometry: d ? dockDataModel.model.items.map((i, n) => {
                    const icon = d.surface.iconAt(n)
                    if (!icon)
                        return null
                    const p = icon.mapToItem(d.surface, 0, 0)
                    return [Math.round(p.x), Math.round(p.y), Math.round(icon.width), Math.round(icon.height)]
                }) : []
            })
        }
    }

    // Switch from a terminal (the Settings app will use the same calls):
    //   quickshell ipc --path desktop/shell/shell.qml call appearance set dark
    //   quickshell ipc --path desktop/shell/shell.qml call appearance toggle
    IpcHandler {
        target: "appearance"

        function get(): string {
            return appearance.effectiveMode + (appearance.dark ? " (dark)" : " (light)")
        }
        function set(mode: string): string {
            if (!appearance.isValid(mode))
                return "error: mode must be one of " + appearance.modes.join(", ")
            savedAppearance.mode = mode
            return get()
        }
        function toggle(): string {
            return set(appearance.toggled)
        }
        // The KDE color scheme the shell last applied ("" before the first, or in auto).
        function colorScheme(): string {
            return systemColorScheme.applied
        }
        // Reduce motion: animations become instant cross-fades (saved with the appearance).
        function reduceMotion(on: bool): string {
            savedAppearance.reduceMotion = on
            return on ? "reduce motion on" : "reduce motion off"
        }
        // The reduce motion value KWin's effects were last given ("" before the first).
        function compositorReduceMotion(): string {
            return compositorSettings.applied
        }
        // The minimize effect the shell last loaded in KWin ("" before the first time).
        function minimizeEffect(): string {
            return compositorSettings.minimizeEffect
        }
    }

    // Per monitor: wallpaper behind everything, then the top and bottom bars.
    Variants {
        id: topBars
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData
            property alias topBar: bar
            property alias dock: dockWindow

            Wallpaper {
                screen: perScreen.modelData
            }
            TopBar {
                id: bar
                screen: perScreen.modelData
                focusedApp: focusedAppModel
                appMenu: appMenuModel
                now: clock.date
                onAboutRequested: (name, appId, isSystem) => aboutWindow.showFor(name, appId, isSystem)
            }
            BottomBar {
                id: dockWindow
                screen: perScreen.modelData
                dockData: dockDataModel
                onActivationRequested: index => {
                    // Leave keyboard mode first (restores focus), so the activation lands last.
                    leave()
                    dockDataModel.activate(index)
                }
            }
        }
    }
}
