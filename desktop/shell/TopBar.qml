// The menu bar: a full-width layer-shell bar along the top edge (T1.2).
// Focused app name with its fallback menu (About, Hide, Quit), placeholder status icons, clock.
import QtQuick
import Quickshell
import Quickshell.Wayland
import JadroOS.DesignSystem

// Quickshell builds PanelWindow at runtime; its qmltypes mark it uncreatable.
PanelWindow { // qmllint disable uncreatable-type
    id: topBar

    required property FocusedApp focusedApp
    required property AppMenuModel appMenu
    // Shared clock from shell.qml.
    property date now: new Date()

    // Keyboard mode: the menu bar holds keyboard focus (IPC "menubar focus", later a shortcut).
    property bool keyboardActive: false
    readonly property bool menuOpen: popup.visible
    readonly property int highlightedItem: panel.currentIndex

    // About for this app (captured before the menu closes, when focus is still known).
    signal aboutRequested(string name, string appId, bool isSystem)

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
        popup.visible = false
        surface.openMenu = -1
        if (returnFocus && keyboardActive)
            surface.focusEntry(Math.max(0, surface.focusedIndex()))
    }
    function leave() {
        closeMenu(false)
        keyboardActive = false
        surface.keyboardMode = false
    }
    function trigger(action: string) {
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

    // Freeze the focused app while the bar or its menu has the keyboard.
    Binding {
        target: topBar.focusedApp
        property: "frozen"
        value: topBar.keyboardActive || topBar.menuOpen
    }

    TopBarSurface {
        anchors.fill: parent
    }

    MenuBarSurface {
        id: surface
        anchors.fill: parent
        menus: [{ text: topBar.appMenu.displayName, bold: true }]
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
        // Quickshell's qmltypes declare PopupAnchor as an opaque value type, so qmllint can't
        // see its members; they exist at runtime (the older parentWindow/relativeX are deprecated).
        anchor.window: topBar // qmllint disable missing-property
        anchor.rect.x: anchorX // qmllint disable missing-property unqualified unresolved-type
        anchor.rect.y: topBar.implicitHeight + Tokens.spacing.xxs // qmllint disable missing-property unqualified unresolved-type
        grabFocus: true
        implicitWidth: panel.implicitWidth
        implicitHeight: panel.implicitHeight
        color: "transparent"
        visible: false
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
            items: topBar.appMenu.items
            onTriggered: (index, action) => topBar.trigger(action)
            onDismissed: topBar.closeMenu(true)
            // One menu today; Left/Right will move between menus with the global menu (T4.5).
            onMoveRequested: direction => {}
        }
    }
}
