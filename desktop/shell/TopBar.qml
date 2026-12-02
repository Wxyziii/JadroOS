// The menu bar: a full-width layer-shell bar along the top edge (T1.2).
// The system menu (JadroOS mark: About, settings, sleep, restart, shut down, lock, log out), the
// focused app's name with its fallback menu (About, Hide, Quit), placeholder status icons, clock.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    id: topBar

    required property FocusedApp focusedApp
    required property AppMenuModel appMenu
    required property SystemMenuModel systemMenu
    // Shared clock from shell.qml.
    property date now: new Date()

    // Keyboard mode: the menu bar holds keyboard focus (IPC "menubar focus", later a shortcut).
    property bool keyboardActive: false
    readonly property bool menuOpen: popup.visible
    readonly property int highlightedItem: panel.currentIndex
    // Index of the open menu: 0 the system menu, 1 the app menu, -1 none.
    readonly property int openMenuIndex: surface.openMenu
    readonly property int systemMenuIndex: 0
    readonly property int appMenuIndex: 1

    // About for this app (captured before the menu closes, when focus is still known).
    signal aboutRequested(string name, string appId, bool isSystem)
    // A session item of the system menu (sleep, restart, shutdown, lock, logout).
    signal sessionActionRequested(string action)

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Tokens.size.menuBarHeight
    color: "transparent"
    WlrLayershell.namespace: "jadro-topbar"
    WlrLayershell.layer: WlrLayer.Top
    // Only take the keyboard while the user works the menu bar; otherwise apps keep it.
    WlrLayershell.keyboardFocus: keyboardActive || menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Windows (and maximized windows) stay below the bar.
    exclusiveZone: implicitHeight
    BackgroundEffect.blurRegion: Region {
        item: Tokens.blurBehind ? topBar.contentItem : null
    }

    function focusMenuBar() {
        keyboardActive = true
        surface.focusEntry(0)
    }
    function openMenu(index: int, fromKeyboard: bool) {
        const anchorItem = surface.entry(index)
        if (!anchorItem)
            return
        keyboardActive = keyboardActive || fromKeyboard
        surface.openMenu = index
        // Just below the entry, left edges aligned.
        popup.anchorX = anchorItem.mapToItem(surface, 0, 0).x
        popup.visible = true
        if (fromKeyboard) {
            panel.openWithKeyboard()
        } else {
            // Opened with the pointer: nothing highlighted until the pointer moves over an item.
            panel.keyboardMode = false
            panel.currentIndex = -1
            panel.resetPointer()
            panel.forceActiveFocus()
        }
    }
    function closeMenu(returnFocus: bool) {
        // Focus goes back to the entry whose menu was open.
        const was = surface.openMenu
        popup.visible = false
        surface.openMenu = -1
        if (returnFocus && keyboardActive)
            surface.focusEntry(Math.max(0, was >= 0 ? was : surface.focusedIndex()))
    }
    function leave() {
        closeMenu(false)
        keyboardActive = false
        surface.keyboardMode = false
    }
    // Left/Right inside an open menu: the neighbouring menu, opened from the keyboard.
    function moveMenu(direction: int) {
        const count = surface.menus.length
        const next = ((surface.openMenu + direction) % count + count) % count
        if (next === surface.openMenu)
            return
        closeMenu(false)
        openMenu(next, true)
        surface.focusEntry(next)
        // Focus moved to the entry; the open menu takes it back.
        panel.forceActiveFocus()
    }
    function trigger(action: string) {
        if (surface.openMenu === systemMenuIndex) {
            triggerSystem(action)
            return
        }
        const id = appMenu.appId
        const name = appMenu.displayName
        const isSystem = !appMenu.hasApp
        // Hidden or quitting apps must not get focus back when the menu closes.
        focusedApp.restoreFocus = action === "about"
        leave()
        if (action === "about")
            aboutRequested(name, id, isSystem)
        else if (action === "hide")
            focusedApp.hide(id)
        else if (action === "quit")
            focusedApp.quit(id)
    }

    function triggerSystem(action: string) {
        // The app gets its focus back; a session dialog then takes the keyboard if it needs it.
        focusedApp.restoreFocus = true
        leave()
        if (action === "about")
            aboutRequested(qsTr("JadroOS"), "", true)
        else if (systemMenu.sessionActions.indexOf(action) >= 0)
            sessionActionRequested(action)
    }

    // For tests: where entries and open menu items are, in screen coordinates [x, y, w, h].
    function entryRects(): var {
        const rects = []
        for (let i = 0; i < surface.menus.length; i++) {
            const e = surface.entry(i)
            if (!e)
                continue
            const p = e.mapToItem(surface, 0, 0)
            rects.push([Math.round(p.x), Math.round(p.y), Math.round(e.width), Math.round(e.height)])
        }
        return rects
    }
    function menuItemRects(): var {
        if (!menuOpen)
            return []
        return panel.items.map((item, i) => {
            const box = panel.itemBox(i)
            if (!box)
                return null
            const p = box.mapToItem(panel, 0, 0)
            return [Math.round(popup.anchorX + p.x), Math.round(popup.anchorY + p.y), Math.round(box.width), Math.round(box.height)]
        })
    }

    // The bar or its menu holds the keyboard (shell.qml freezes the focused app meanwhile).
    readonly property bool wantsKeyboard: keyboardActive || menuOpen

    TopBarSurface {
        anchors.fill: parent
    }

    MenuBarSurface {
        id: surface
        anchors.fill: parent
        menus: [{ text: qsTr("JadroOS"), mark: true }, { text: topBar.appMenu.displayName, bold: true }]
        openMenu: -1
        now: topBar.now
        onMenuRequested: (index, anchor) => {
            if (topBar.menuOpen && openMenu === index)
                topBar.closeMenu(true)
            else
                topBar.openMenu(index, keyboardMode)
        }
        onReleased: topBar.leave()
    }

    PopupWindow {
        id: popup
        // Left edge of the open entry, set by openMenu().
        property real anchorX: 0
        readonly property real anchorY: topBar.implicitHeight + Tokens.spacing.xxs
        // Quickshell's qmltypes declare PopupAnchor as an opaque value type, so qmllint can't
        // see its members; they exist at runtime (the older parentWindow/relativeX are deprecated).
        anchor.window: topBar // qmllint disable missing-property
        anchor.rect.x: anchorX // qmllint disable missing-property unqualified unresolved-type
        anchor.rect.y: anchorY // qmllint disable missing-property unqualified unresolved-type
        grabFocus: true
        implicitWidth: panel.implicitWidth
        implicitHeight: panel.implicitHeight
        color: "transparent"
        visible: false
        BackgroundEffect.blurRegion: Region {
            item: Tokens.blurBehind ? panel : null
            radius: Tokens.radius.medium
        }
        onVisibleChanged: {
            if (!visible && surface.openMenu !== -1) {
                // Closed from outside (click elsewhere): tidy up.
                surface.openMenu = -1
                if (!topBar.keyboardActive)
                    topBar.leave()
            }
        }

        MenuPanel {
            id: panel
            anchors.fill: parent
            items: surface.openMenu === topBar.systemMenuIndex ? topBar.systemMenu.items : topBar.appMenu.items
            onTriggered: (index, action) => topBar.trigger(action)
            onDismissed: topBar.closeMenu(true)
            onMoveRequested: direction => topBar.moveMenu(direction)
        }
    }
}
