// The focused app, from KDE's task model (ADR-0005, T0.5 spike): an ungrouped,
// last-activated model over all windows. Also hides or quits every window of an app, and asks
// all apps to quit before the session ends (SessionController).
import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: focused

    // While the menu bar itself holds keyboard focus KWin deactivates the app's window;
    // keep showing the app the user came from, and give its window focus back afterwards.
    property bool frozen: false
    // Set before unfreezing when the window must not come back (Hide, Quit).
    property bool restoreFocus: true
    property var savedWindow: null
    // The shell's own windows (such as the fallback About window) aren't apps: while one is
    // focused, keep showing the app the user came from.
    property list<string> shellAppIds: ["org.quickshell"]

    property bool hasApp: false
    property string appName: ""
    property string appId: ""
    property string windowTitle: ""

    visible: false

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortLastActivated
        onActiveTaskChanged: focused.refresh()
        onDataChanged: focused.refresh()
        onRowsInserted: focused.refresh()
        onRowsRemoved: focused.refresh()
        onModelReset: focused.refresh()
    }

    onFrozenChanged: {
        if (frozen) {
            rememberActiveWindow()
        } else {
            if (restoreFocus)
                restoreActiveWindow()
            savedWindow = null
            restoreFocus = true
        }
        refresh()
    }
    Component.onCompleted: refresh()

    function role(index: var, r: int): var {
        return tasks.data(index, r)
    }

    function rememberActiveWindow() {
        savedWindow = null
        for (let row = 0; row < tasks.count; row++) {
            if (role(tasks.index(row, 0), TaskManager.AbstractTasksModel.IsActive)) {
                savedWindow = tasks.makePersistentModelIndex(row, -1)
                return
            }
        }
    }
    // Re-activate the remembered window unless another window took focus meanwhile.
    function restoreActiveWindow() {
        if (savedWindow === null)
            return
        for (let row = 0; row < tasks.count; row++) {
            if (role(tasks.index(row, 0), TaskManager.AbstractTasksModel.IsActive))
                return
        }
        if (role(savedWindow, TaskManager.AbstractTasksModel.IsWindow) === true)
            tasks.requestActivate(savedWindow)
    }

    function refresh() {
        if (frozen)
            return
        const index = tasks.activeTask
        // An invalid index (desktop focused) has no data.
        const valid = index !== undefined && index !== null && role(index, TaskManager.AbstractTasksModel.IsWindow) === true
        if (valid && isShellWindow(index)) {
            // A shell window (About) is focused: show the most recently active app window.
            const previous = lastAppWindow()
            if (previous !== null)
                show(previous)
            return
        }
        if (valid)
            show(index)
        else
            clear()
    }

    function isShellWindow(index: var): bool {
        return shellAppIds.indexOf(role(index, TaskManager.AbstractTasksModel.AppId)) >= 0
    }
    // Rows are sorted by last activation, so the first non-shell window is the latest app.
    function lastAppWindow(): var {
        for (let row = 0; row < tasks.count; row++) {
            const index = tasks.index(row, 0)
            if (role(index, TaskManager.AbstractTasksModel.IsWindow) && !isShellWindow(index))
                return index
        }
        return null
    }
    function clear() {
        hasApp = false
        appName = ""
        appId = ""
        windowTitle = ""
    }
    function show(index: var) {
        hasApp = true
        appName = role(index, TaskManager.AbstractTasksModel.AppName) ?? ""
        appId = role(index, TaskManager.AbstractTasksModel.AppId) ?? ""
        windowTitle = role(index, Qt.DisplayRole) ?? ""
    }

    // Current model indexes of all windows of the app with this id (rows move on activation,
    // so they're collected right before each request; see ADR-0005).
    function windowsOf(id: string): list<var> {
        const result = []
        if (id.length === 0)
            return result
        for (let row = 0; row < tasks.count; row++) {
            const index = tasks.index(row, 0)
            if (role(index, TaskManager.AbstractTasksModel.IsWindow) && role(index, TaskManager.AbstractTasksModel.AppId) === id)
                result.push(index)
        }
        return result
    }

    // "Hide": minimize every window of the app. Returns how many were asked.
    function hide(id: string): int {
        let n = 0
        for (const index of windowsOf(id)) {
            if (!role(index, TaskManager.AbstractTasksModel.IsMinimized) && role(index, TaskManager.AbstractTasksModel.IsMinimizable)) {
                tasks.requestToggleMinimized(index)
                n++
            }
        }
        return n
    }

    // "Quit": ask every window of the app to close (the app may still ask to save).
    function quit(id: string): int {
        let n = 0
        for (const index of windowsOf(id)) {
            if (role(index, TaskManager.AbstractTasksModel.IsClosable)) {
                tasks.requestClose(index)
                n++
            }
        }
        return n
    }

    // Every app window (not the shell's own), as current model indexes.
    function appWindows(): list<var> {
        const result = []
        for (let row = 0; row < tasks.count; row++) {
            const index = tasks.index(row, 0)
            if (role(index, TaskManager.AbstractTasksModel.IsWindow) && !isShellWindow(index))
                result.push(index)
        }
        return result
    }
    // Before Log Out, Restart and Shut Down: ask every app window to close, so apps can save or
    // ask to. Returns how many were asked.
    function closeApps(): int {
        let n = 0
        for (const index of appWindows()) {
            tasks.requestClose(index)
            n++
        }
        return n
    }
    // Names of the apps that still have windows (each once).
    function openApps(): list<string> {
        const names = []
        for (const index of appWindows()) {
            const name = role(index, TaskManager.AbstractTasksModel.AppName) || role(index, Qt.DisplayRole) || qsTr("An app")
            if (names.indexOf(name) < 0)
                names.push(name)
        }
        return names
    }
}
