// What the Dock shows: pinned apps (config order), then running apps that aren't pinned
// (in the order they first appeared, so icons don't shuffle as focus moves), with a
// separator between the two groups. Plain Qt Quick so it can be unit-tested.
import QtQuick

QtObject {
    id: model

    // Pinned apps that are installed: [{ id: "org.kde.dolphin.desktop", name, icon }]
    property var pinned: []
    // Open windows, most recently active first: [{ appId, appName, icon, active, minimized }]
    property var windows: []
    // Desktop ids being launched (shows a launching indicator until a window appears).
    property var launching: []

    // Result: [{ key, desktopId, appId, name, icon, pinned, running, active, windowCount, launching }]
    property var items: []
    // Index of the first unpinned item (the separator goes before it), -1 for none.
    property int separatorIndex: -1

    // Unpinned running apps in first-seen order.
    property var unpinnedOrder: []

    onPinnedChanged: update()
    onWindowsChanged: update()
    onLaunchingChanged: update()
    Component.onCompleted: update()

    // "org.kde.Dolphin.desktop" and "org.kde.dolphin" name the same app.
    function normalize(id: string): string {
        const s = (id || "").toLowerCase()
        return s.endsWith(".desktop") ? s.slice(0, -8) : s
    }

    function update() {
        const byApp = {}
        for (const w of windows) {
            const key = normalize(w.appId)
            if (key.length === 0)
                continue
            if (!byApp[key])
                byApp[key] = { appId: w.appId, appName: w.appName, icon: w.icon, active: false, count: 0, allMinimized: true }
            const a = byApp[key]
            a.count++
            a.active = a.active || w.active === true
            a.allMinimized = a.allMinimized && w.minimized === true
        }

        const result = []
        const pinnedKeys = {}
        for (const p of pinned) {
            const key = normalize(p.id)
            if (pinnedKeys[key])
                continue // a duplicate pin shows once
            pinnedKeys[key] = true
            const a = byApp[key]
            result.push({
                key: key,
                desktopId: p.id,
                appId: a ? a.appId : key,
                name: p.name || (a ? a.appName : key),
                icon: p.icon || (a ? a.icon : ""),
                pinned: true,
                running: a !== undefined,
                active: a ? a.active : false,
                windowCount: a ? a.count : 0,
                launching: !a && launching.indexOf(p.id) >= 0
            })
        }

        // Keep first-seen order for unpinned apps; drop ones that closed or got pinned.
        const order = unpinnedOrder.filter(k => byApp[k] && !pinnedKeys[k])
        for (const key of Object.keys(byApp)) {
            if (!pinnedKeys[key] && order.indexOf(key) < 0)
                order.push(key)
        }
        // Newly seen apps are appended in MRU order of their first window.
        unpinnedOrder = order

        separatorIndex = order.length > 0 && result.length > 0 ? result.length : -1
        for (const key of order) {
            const a = byApp[key]
            result.push({
                key: key,
                desktopId: "",
                appId: a.appId,
                name: a.appName || key,
                icon: a.icon || "",
                pinned: false,
                running: true,
                active: a.active,
                windowCount: a.count,
                launching: false
            })
        }
        items = result
    }
}
