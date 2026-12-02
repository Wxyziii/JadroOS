pragma ComponentBehavior: Bound
// JadroOS shell entry point, run by Quickshell (ADR-0005).
// Needs desktop/design-system/qml on QML_IMPORT_PATH; tools/dev-nested.sh sets it.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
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
        property bool reduceTransparency: false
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
    Binding {
        target: Tokens
        property: "reduceTransparency"
        value: savedAppearance.reduceTransparency
    }
    // Glass needs KWin's blur; until it runs (or if it can't) surfaces stay solid.
    Binding {
        target: Tokens
        property: "blurBehind"
        value: compositorSettings.blurLoaded && !savedAppearance.reduceTransparency
    }

    // An explicit light or dark choice is applied to the whole system (KDE color scheme).
    SystemColorScheme {
        id: systemColorScheme
        schemes: appearance.colorSchemes
    }

    // KWin's JadroOS effects follow the shell's reduce motion setting.
    CompositorSettings {
        id: compositorSettings
        glass: !savedAppearance.reduceTransparency
        reduceMotion: savedAppearance.reduceMotion
    }

    // Session control: the system menu's Sleep, Restart, Shut Down, Lock Screen and Log Out.
    // JADRO_SESSION_CONTROL picks the adapter:
    //   mock    simulate everything (the default outside a JadroOS login: development, tests)
    //   exit    Log Out ends the session; the rest says it isn't set up yet (the default in a
    //           JadroOS login, until the session enables logind)
    //   logind  also Sleep, Restart, Shut Down and Lock Screen through systemd-logind
    readonly property string sessionControl: {
        const chosen = Quickshell.env("JADRO_SESSION_CONTROL") ?? ""
        if (["mock", "exit", "logind"].indexOf(chosen) >= 0)
            return chosen
        if (chosen.length > 0)
            console.warn("JADRO_SESSION_CONTROL: unknown value", chosen, "- using the default")
        return Quickshell.env("XDG_SESSION_DESKTOP") === "JadroOS" ? "exit" : "mock"
    }
    // The adapter in use (duck-typed: see MockSessionAdapter.qml).
    readonly property var adapter: sessionAdapter.item
    Loader {
        id: sessionAdapter
        sourceComponent: shell.sessionControl === "mock" ? mockAdapter : systemAdapter
    }
    Component {
        id: mockAdapter
        MockSessionAdapter {
            // Tests: actions that fail ("restart,sleep").
            failing: (Quickshell.env("JADRO_SESSION_MOCK_FAIL") ?? "").split(",").filter(a => a.length > 0)
        }
    }
    Component {
        id: systemAdapter
        SystemSessionAdapter {
            useLogind: shell.sessionControl === "logind"
        }
    }
    SessionController {
        id: sessionController
        adapter: shell.adapter
        apps: focusedAppModel
        quitTimeout: parseInt(Quickshell.env("JADRO_SESSION_QUIT_TIMEOUT_MS") ?? "") || 10000
    }
    SystemMenuModel {
        id: systemMenuModel
        userName: Quickshell.env("USER") ?? ""
        available: shell.adapter ? shell.adapter.available : ({})
        reasons: shell.adapter ? shell.adapter.reasons : ({})
        simulated: shell.adapter ? shell.adapter.simulated : false
        busy: sessionController.busy
    }

    // Confirmation for Restart, Shut Down and Log Out, and notices when one fails. An overlay
    // above everything that holds the keyboard while it's shown. It's hidden while apps quit
    // (they may ask to save) and while the request runs (PolicyKit may ask for a password).
    PanelWindow { // qmllint disable uncreatable-type
        id: sessionDialogWindow
        readonly property int shadowMargin: Tokens.shadow.window.blur
        visible: sessionController.dialogVisible
        implicitWidth: sessionDialog.implicitWidth + 2 * shadowMargin
        implicitHeight: sessionDialog.implicitHeight + 2 * shadowMargin
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "jadro-session-dialog"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        BackgroundEffect.blurRegion: Region {
            item: Tokens.blurBehind ? sessionDialog : null
            radius: Tokens.radius.large
        }
        onVisibleChanged: {
            if (visible)
                sessionDialog.arm()
        }

        RectangularShadow {
            anchors.fill: sessionDialog
            offset.y: Tokens.shadow.window.offsetY / 2
            blur: Tokens.shadow.window.blur
            radius: Tokens.radius.large
            color: Tokens.color.shadow
        }
        SessionDialog {
            id: sessionDialog
            x: sessionDialogWindow.shadowMargin
            y: sessionDialogWindow.shadowMargin
            width: implicitWidth
            height: implicitHeight
            focus: true
            title: sessionController.dialogTitle
            message: sessionController.dialogMessage
            confirmText: sessionController.confirmText
            cancelText: sessionController.cancelText
            onConfirmed: sessionController.confirm()
            onCancelled: sessionController.cancel()
        }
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

    SystemInfo {
        id: systemInfo
        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }

    // About JadroOS and the fallback "About <App>": a normal window, so it gets the JadroOS decoration.
    FloatingWindow {
        id: aboutWindow
        property string name
        property string appId
        property bool isSystem
        title: qsTr("About %1").arg(name)
        implicitWidth: aboutContent.implicitWidth
        implicitHeight: aboutContent.implicitHeight
        color: "transparent"
        BackgroundEffect.blurRegion: Region {
            item: Tokens.blurBehind ? aboutContent : null
        }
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
            details: systemInfo.details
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
            bar.openMenu(bar.appMenuIndex, true)
            return "opened"
        }
        function close(): string {
            const bar = shell.firstTopBar()
            if (bar)
                bar.leave()
            return "closed"
        }
        function openSystem(): string {
            const bar = shell.firstTopBar()
            if (!bar)
                return "error: no menu bar"
            bar.openMenu(bar.systemMenuIndex, true)
            return "opened"
        }
        function state(): string {
            const bar = shell.firstTopBar()
            return JSON.stringify({
                app: appMenuModel.displayName,
                openMenu: bar ? bar.openMenuIndex : -1,
                hasApp: appMenuModel.hasApp,
                appId: appMenuModel.appId,
                menuOpen: bar ? bar.menuOpen : false,
                highlighted: bar ? bar.highlightedItem : -1,
                keyboardActive: bar ? bar.keyboardActive : false,
                entries: bar ? bar.entryRects() : [],
                items: bar ? bar.menuItemRects() : [],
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
                hidden: d ? d.dockHidden : false,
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
        // Reduce transparency: solid surfaces instead of glass (saved with the appearance).
        function reduceTransparency(on: bool): string {
            savedAppearance.reduceTransparency = on
            return on ? "reduce transparency on" : "reduce transparency off"
        }
        // Whether surfaces are glass right now.
        function glass(): string {
            return Tokens.blurBehind ? "on" : "off"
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

    // Untyped: qmllint's Quickshell types don't list the screen's size.
    readonly property var dialogScreen: sessionDialogWindow.screen
    function dialogButtonRects(): var {
        const w = dialogScreen
        const ox = Math.round((w.width - sessionDialogWindow.implicitWidth) / 2)
        const oy = Math.round((w.height - sessionDialogWindow.implicitHeight) / 2)
        const rects = {}
        for (const name of ["confirmButton", "cancelButton"]) {
            const b = sessionDialog.button(name)
            if (!b || !b.visible)
                continue
            const p = b.mapToItem(sessionDialogWindow.contentItem, 0, 0)
            rects[name] = [ox + Math.round(p.x), oy + Math.round(p.y), Math.round(b.width), Math.round(b.height)]
        }
        return rects
    }

    // Session actions (what the system menu does), for tests and scripts:
    //   qs ipc … call session state        JSON: phase, action, message, adapter, availability
    //   qs ipc … call session request logout   confirming | started | busy | unavailable | unknown
    //   qs ipc … call session confirm / cancel
    IpcHandler {
        target: "session"

        function state(): string {
            const a = shell.adapter
            return JSON.stringify({
                phase: sessionController.phase,
                action: sessionController.action,
                message: sessionController.message,
                busy: sessionController.busy,
                dialogVisible: sessionDialogWindow.visible,
                dialogTitle: sessionController.dialogTitle,
                dialogArmed: sessionDialog.armed,
                // Dialog buttons in screen coordinates [x, y, w, h] (the dialog is centred).
                buttons: sessionDialogWindow.visible ? shell.dialogButtonRects() : {},
                adapter: a ? a.name : "",
                simulated: a ? a.simulated : false,
                available: a ? a.available : {},
                requests: a && a.simulated ? a.requests : [],
                menu: systemMenuModel.items.map(i => ({ action: i.action, text: i.text, enabled: i.enabled, detail: i.detail }))
            })
        }
        function request(action: string): string {
            return sessionController.request(action)
        }
        // Mock adapter only (tests): actions that fail from now on, comma-separated ("" for none).
        function simulateFailure(actions: string): string {
            const a = shell.adapter
            if (!a || !a.simulated)
                return "error: only the mock adapter can simulate failures"
            a.failing = actions.split(",").filter(x => x.length > 0)
            return "failing: " + a.failing.join(",")
        }
        function confirm(): string {
            return sessionController.confirm() ? "confirmed" : "nothing to confirm"
        }
        function cancel(): string {
            return sessionController.cancel() ? "cancelled" : "nothing to cancel"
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
                systemMenu: systemMenuModel
                now: clock.date
                onAboutRequested: (name, appId, isSystem) => {
                    if (isSystem)
                        systemInfo.screen = perScreen.modelData
                    aboutWindow.showFor(name, appId, isSystem)
                }
                onSessionActionRequested: action => {
                    // The dialog appears on the screen whose menu was used.
                    if (!sessionController.busy)
                        sessionDialogWindow.screen = perScreen.modelData
                    sessionController.request(action)
                }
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
