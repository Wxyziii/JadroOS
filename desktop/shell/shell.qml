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
        // Reduce motion: animations become instant cross-fades (saved with the appearance).
        function reduceMotion(on: bool): string {
            savedAppearance.reduceMotion = on
            return on ? "reduce motion on" : "reduce motion off"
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
                screen: perScreen.modelData
            }
        }
    }
}
