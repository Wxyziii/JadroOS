import QtQuick
import QtTest
import ".."

TestCase {
    name: "DockModel"

    DockModel {
        id: model
    }

    readonly property var pins: [
        { id: "org.kde.dolphin.desktop", name: "Files", icon: "system-file-manager" },
        { id: "systemsettings.desktop", name: "Settings", icon: "preferences-system" }
    ]

    function init() {
        model.unpinnedOrder = []
        model.launching = []
        model.windows = []
        model.pinned = pins
    }

    function keys() {
        return model.items.map(i => i.key)
    }

    function test_pinnedOnly() {
        compare(keys(), ["org.kde.dolphin", "systemsettings"])
        verify(model.items.every(i => i.pinned && !i.running))
        compare(model.separatorIndex, -1, "no separator without unpinned apps")
    }

    function test_runningPinnedGetsDot() {
        model.windows = [{ appId: "org.kde.Dolphin", appName: "Dolphin", active: true, minimized: false }]
        const files = model.items[0]
        verify(files.running, "app ids match case-insensitively and without .desktop")
        verify(files.active)
        compare(files.windowCount, 1)
        compare(files.name, "Files", "pinned name wins over the window's app name")
    }

    function test_unpinnedAfterSeparatorInFirstSeenOrder() {
        model.windows = [{ appId: "org.qt-project.qml", appName: "qml", active: true }]
        model.windows = [{ appId: "org.kde.spectacle", appName: "Spectacle", active: true },
                         { appId: "org.qt-project.qml", appName: "qml", active: false }]
        compare(keys(), ["org.kde.dolphin", "systemsettings", "org.qt-project.qml", "org.kde.spectacle"],
                "qml was seen first and keeps its place although Spectacle is now more recent")
        compare(model.separatorIndex, 2)
        verify(!model.items[2].pinned && model.items[2].running)
    }

    function test_closingRemovesUnpinned() {
        model.windows = [{ appId: "org.qt-project.qml", appName: "qml" }]
        compare(model.items.length, 3)
        model.windows = []
        compare(model.items.length, 2)
        compare(model.separatorIndex, -1)
    }

    function test_multipleWindowsOneIcon() {
        model.windows = [{ appId: "org.qt-project.qml", appName: "qml", active: false, minimized: true },
                         { appId: "org.qt-project.qml", appName: "qml", active: true }]
        compare(model.items.length, 3)
        compare(model.items[2].windowCount, 2)
        verify(model.items[2].active)
    }

    function test_launching() {
        model.launching = ["systemsettings.desktop"]
        verify(model.items[1].launching)
        model.windows = [{ appId: "systemsettings", appName: "System Settings", active: true }]
        verify(!model.items[1].launching, "a window ends the launching state")
        verify(model.items[1].running)
    }

    function test_duplicatePinShowsOnce() {
        model.pinned = pins.concat([{ id: "org.kde.dolphin.desktop", name: "Files" }])
        compare(model.items.length, 2)
    }

    function test_windowWithoutAppIdIsIgnored() {
        model.windows = [{ appId: "", appName: "mystery" }]
        compare(model.items.length, 2)
    }

    function test_nothingPinned() {
        model.pinned = []
        model.windows = [{ appId: "org.qt-project.qml", appName: "qml" }]
        compare(model.items.length, 1)
        compare(model.separatorIndex, -1, "no separator when nothing is pinned")
    }
}
