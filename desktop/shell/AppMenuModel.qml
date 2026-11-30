// What the menu bar shows for the focused app, and the items of its fallback app menu.
// Plain Qt Quick (no Quickshell or KDE types) so it can be unit-tested.
import QtQuick

QtObject {
    id: model

    // Inputs from the task model (empty when no window is focused).
    property bool hasApp: false
    property string appName: ""
    property string appId: ""
    property string windowTitle: ""
    // Shown when no app window is focused (the desktop has focus).
    property string systemName: "JadroOS"

    // Best human name: the app's name, else its id (last dotted part), else the window title.
    readonly property string displayName: {
        if (!hasApp)
            return systemName
        if (appName.length > 0)
            return appName
        if (appId.length > 0) {
            const parts = appId.split(".")
            return parts[parts.length - 1]
        }
        return windowTitle.length > 0 ? windowTitle : qsTr("Untitled")
    }

    // Menu entries: { action, text, enabled, separatorBefore }
    readonly property var items: [
        { action: "about", text: qsTr("About %1").arg(displayName), enabled: true, separatorBefore: false },
        { action: "hide", text: qsTr("Hide %1").arg(displayName), enabled: hasApp, separatorBefore: true },
        { action: "quit", text: qsTr("Quit %1").arg(displayName), enabled: hasApp, separatorBefore: true }
    ]
}
