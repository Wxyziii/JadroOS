// The Dock's data and actions: pinned apps from config, open windows from KDE's task model
// (ADR-0005), launching from desktop entries, activating an app's most recent window.
import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.taskmanager as TaskManager

Item {
    id: dockSource

    visible: false

    // Pinned desktop ids in use (the user's saved list if there is one, else the defaults).
    readonly property list<string> pinnedIds: userConfig.pinned !== null ? userConfig.pinned : defaultConfig.pinned
    readonly property bool magnification: userConfig.magnification !== null ? userConfig.magnification : defaultConfig.magnification
    // Pinned ids that aren't installed (skipped; reported over IPC).
    property list<string> missingPins: []

    property var windows: []
    property var launchingIds: []

    // Items for DockSurface: DockModel items plus a resolved icon URL.
    readonly property var surfaceItems: model.items.map(i => Object.assign({}, i, { iconSource: iconUrl(i.icon) }))

    readonly property DockModel model: DockModel {
        pinned: dockSource.resolvePins(dockSource.pinnedIds, DesktopEntries.applications.values.length)
        windows: dockSource.windows
        launching: dockSource.launchingIds
    }

    // --- Config ---------------------------------------------------------------------------
    QtObject {
        id: defaultConfig
        property list<string> pinned: []
        property bool magnification: true
    }
    QtObject {
        id: userConfig
        property var pinned: null // null: no user list, use the defaults
        property var magnification: null
    }
    FileView {
        id: defaultFile
        path: Quickshell.shellDir + "/defaults/dock.json"
        onLoaded: dockSource.loadDefaults(text())
    }
    FileView {
        id: userFile
        path: Quickshell.statePath("dock.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: dockSource.loadUser(text())
        onLoadFailed: {
            userConfig.pinned = null
            userConfig.magnification = null
        }
    }

    // Invalid entries are ignored: a broken user file falls back to the defaults.
    function parse(text: string): var {
        let json = null
        try {
            json = JSON.parse(text)
        } catch (e) {
            console.warn("dock: ignoring unreadable config:", e)
        }
        return {
            pinned: json && Array.isArray(json.pinned) ? json.pinned.filter(p => typeof p === "string" && p.length > 0) : null,
            magnification: json && typeof json.magnification === "boolean" ? json.magnification : null
        }
    }
    function loadDefaults(text: string) {
        const c = parse(text)
        defaultConfig.pinned = c.pinned ?? []
        defaultConfig.magnification = c.magnification ?? true
    }
    function loadUser(text: string) {
        const c = parse(text)
        userConfig.pinned = c.pinned
        userConfig.magnification = c.magnification
    }

    function saveUserPins(pins: list<string>) {
        const json = { pinned: pins, magnification: magnification }
        // Apply directly: FileView doesn't reliably report the shell's own writes back
        // (seen in the nested test); the file watch still picks up edits made elsewhere.
        userConfig.pinned = pins
        userConfig.magnification = magnification
        userFile.setText(JSON.stringify(json, null, 4) + "\n")
    }
    function pin(id: string): bool {
        if (entryFor(id) === null)
            return false
        const pins = Array.from(pinnedIds)
        if (pins.indexOf(id) < 0)
            pins.push(id)
        saveUserPins(pins)
        return true
    }
    function unpin(id: string): bool {
        const pins = Array.from(pinnedIds)
        const i = pins.indexOf(id)
        if (i < 0)
            return false
        pins.splice(i, 1)
        saveUserPins(pins)
        return true
    }

    // --- Desktop entries ------------------------------------------------------------------
    function entryFor(id: string): DesktopEntry {
        const bare = id.endsWith(".desktop") ? id.slice(0, -8) : id
        return DesktopEntries.byId(bare) ?? DesktopEntries.byId(id) ?? null
    }
    // `revision` only makes the binding re-run when the application list loads or changes.
    function resolvePins(ids: list<string>, revision: int): var {
        const result = []
        const missing = []
        for (const id of ids) {
            const entry = entryFor(id)
            if (entry === null) {
                missing.push(id)
                continue
            }
            result.push({ id: id, name: entry.name, icon: entry.icon })
        }
        missingPins = missing
        return result
    }
    function iconUrl(icon: string): string {
        return icon && icon.length > 0 ? Quickshell.iconPath(icon, true) : ""
    }

    // --- Windows --------------------------------------------------------------------------
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortLastActivated
        onDataChanged: dockSource.refreshWindows()
        onRowsInserted: dockSource.refreshWindows()
        onRowsRemoved: dockSource.refreshWindows()
        onModelReset: dockSource.refreshWindows()
        onActiveTaskChanged: dockSource.refreshWindows()
    }
    Component.onCompleted: refreshWindows()

    readonly property var currentDesktop: desktopInfo.currentDesktop
    TaskManager.VirtualDesktopInfo {
        id: desktopInfo
    }

    // The shell's own windows (About) aren't Dock apps.
    property list<string> shellAppIds: ["org.quickshell"]

    function role(index: var, r: int): var {
        return tasks.data(index, r)
    }
    function refreshWindows() {
        const list = []
        for (let row = 0; row < tasks.count; row++) {
            const index = tasks.index(row, 0)
            if (!role(index, TaskManager.AbstractTasksModel.IsWindow))
                continue
            const appId = role(index, TaskManager.AbstractTasksModel.AppId) ?? ""
            if (shellAppIds.indexOf(appId) >= 0)
                continue
            const entry = appId.length > 0 ? entryFor(appId) : null
            list.push({
                appId: appId,
                appName: entry ? entry.name : (role(index, TaskManager.AbstractTasksModel.AppName) ?? ""),
                icon: entry ? entry.icon : "",
                active: role(index, TaskManager.AbstractTasksModel.IsActive) === true,
                minimized: role(index, TaskManager.AbstractTasksModel.IsMinimized) === true,
                fullScreen: role(index, TaskManager.AbstractTasksModel.IsFullScreen) === true,
                maximized: role(index, TaskManager.AbstractTasksModel.IsMaximized) === true,
                screen: role(index, TaskManager.AbstractTasksModel.ScreenGeometry) ?? Qt.rect(0, 0, 0, 0),
                onAllDesktops: role(index, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops) === true,
                desktops: Array.from(role(index, TaskManager.AbstractTasksModel.VirtualDesktops) ?? [])
            })
        }
        windows = list
    }

    // Tell KWin where item `itemIndex`'s icon is, for every window of its app, so the
    // minimize effect (T2.4) can shrink them into it. KWin keeps one rectangle per window and
    // Dock surface and uses the Dock nearest the window. On Wayland the task model takes the
    // rectangle from `icon` itself (its scene position in its layer surface).
    function publishIconGeometry(itemIndex: int, icon: Item): int {
        const item = model.items[itemIndex]
        if (!item || !item.running || !icon)
            return 0
        const key = model.normalize(item.appId)
        const topLeft = icon.mapToGlobal(0, 0)
        const rect = Qt.rect(topLeft.x, topLeft.y, icon.width, icon.height)
        let published = 0
        for (let row = 0; row < tasks.count; row++) {
            const index = tasks.index(row, 0)
            if (role(index, TaskManager.AbstractTasksModel.IsWindow)
                    && model.normalize(role(index, TaskManager.AbstractTasksModel.AppId) ?? "") === key) {
                tasks.requestPublishDelegateGeometry(index, rect, icon)
                published++
            }
        }
        return published
    }

    // --- Actions --------------------------------------------------------------------------
    // Running: activate the app's most recently used window (un-minimizes it).
    // Not running: launch it from its desktop entry.
    function activate(itemIndex: int): string {
        const item = model.items[itemIndex]
        if (!item)
            return "error: no item " + itemIndex
        if (item.running) {
            const key = model.normalize(item.appId)
            for (let row = 0; row < tasks.count; row++) {
                const index = tasks.index(row, 0)
                if (role(index, TaskManager.AbstractTasksModel.IsWindow)
                        && model.normalize(role(index, TaskManager.AbstractTasksModel.AppId) ?? "") === key) {
                    tasks.requestActivate(index)
                    return "activated " + item.name
                }
            }
            return "error: no window for " + item.name
        }
        const entry = entryFor(item.desktopId)
        if (entry === null)
            return "error: " + item.desktopId + " isn't installed"
        entry.execute()
        if (launchingIds.indexOf(item.desktopId) < 0)
            launchingIds = launchingIds.concat([item.desktopId])
        launchTimeout.restart()
        return "launching " + item.name
    }

    // Give up on the launching indicator if no window appears.
    Timer {
        id: launchTimeout
        interval: 12000
        onTriggered: dockSource.launchingIds = []
    }
}
