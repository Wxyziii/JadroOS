pragma ComponentBehavior: Bound
// The Dock: a rounded material panel with app icons, a separator between pinned and other
// running apps, magnification on hover and the app name above the hovered icon.
// Plain Qt Quick (no Quickshell types) so it can be unit-tested; BottomBar.qml hosts it.
//
// Keyboard: Left/Right move, Enter/Space activate, Escape leaves the Dock.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: dock

    // From DockModel.
    property var items: []
    property int separatorIndex: -1
    property bool magnification: true
    property bool keyboardMode: false

    signal activated(int index)
    signal released()
    // An icon may have moved or changed size (the host republishes icon rectangles to KWin
    // for the minimize animation). Emitted often while magnifying; the host coalesces.
    signal iconsMoved()

    readonly property real base: Tokens.size.dockIcon
    readonly property real maxSize: magnification ? Tokens.size.dockIconMagnified : base
    readonly property real gap: Tokens.spacing.xxs
    readonly property real padding: Tokens.spacing.xs
    readonly property real separatorWidth: 2 * Tokens.spacing.xs + Tokens.size.hairline
    readonly property real panelHeight: base + 2 * padding
    // Room above the panel for magnified icons and the name label.
    readonly property real labelHeight: Tokens.text.body.lineHeight + 2 * Tokens.spacing.xxs
    readonly property real headroom: (maxSize - base) + labelHeight + Tokens.spacing.xs

    // Width at rest, used to map the pointer back to resting slot positions.
    readonly property real restingWidth: items.length * base + Math.max(0, items.length - 1) * gap
        + (separatorIndex > 0 ? separatorWidth - gap : 0) + 2 * padding
    property int hoveredIndex: -1
    property int currentIndex: -1

    readonly property bool hovering: hover.hovered
    // The Dock's center in scene (window) coordinates; set by the host (BottomBar centers it).
    property real centerSceneX: width / 2

    implicitWidth: Math.max(panel.width, restingWidth)
    implicitHeight: panelHeight + headroom

    Accessible.role: Accessible.ToolBar
    Accessible.name: qsTr("Dock")

    // Resting center of slot i (separator included), in panel coordinates at rest.
    function restingCenter(i: int): real {
        let x = padding + i * (base + gap) + base / 2
        if (separatorIndex > 0 && i >= separatorIndex)
            x += separatorWidth - gap
        return x
    }

    // The icon item of slot i (for tests and IPC).
    function iconAt(i: int): Item {
        const d = row.itemAt(i) as DockSlot
        return d ? d.icon : null
    }

    // Keyboard focus lives on the Dock itself, with currentIndex marking the icon: when the
    // layer surface regains keyboard focus Qt restores focus to the scope, not reliably to an
    // icon inside it, so per-icon key handlers could miss keys (seen in the nested session).
    function focusItem(i: int) {
        if (items.length === 0)
            return
        currentIndex = ((i % items.length) + items.length) % items.length
        keyboardMode = true
        forceActiveFocus()
    }
    function leaveKeyboard() {
        keyboardMode = false
        currentIndex = -1
        released()
    }

    Keys.onLeftPressed: focusItem(currentIndex - 1)
    Keys.onRightPressed: focusItem(currentIndex + 1)
    Keys.onReturnPressed: if (currentIndex >= 0) activated(currentIndex)
    Keys.onEnterPressed: if (currentIndex >= 0) activated(currentIndex)
    Keys.onSpacePressed: if (currentIndex >= 0) activated(currentIndex)
    Keys.onEscapePressed: leaveKeyboard()

    Magnifier {
        id: magnifier
        enabled: dock.magnification
        baseSize: dock.base
        maxSize: dock.maxSize
        // Pointer in resting coordinates: its offset from the Dock's center (which never moves,
        // the Dock is centered in its window) applied to the resting layout. Deliberately not
        // scaled by the current width: that would feed icon sizes back into the pointer position
        // (a binding loop Qt breaks by freezing the layout; seen in the nested session).
        pointerX: !dock.hovering ? -1
            : dock.restingWidth / 2 + (hover.point.scenePosition.x - dock.centerSceneX)
    }

    HoverHandler {
        id: hover
        // Only the panel and the icons above it count, not the empty headroom corners.
    }

    Rectangle {
        id: panel
        objectName: "panel"
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: content.width + 2 * dock.padding
        height: dock.panelHeight
        radius: Tokens.radius.xlarge
        color: Tokens.material.dock
        border.width: Tokens.size.hairline
        border.color: Tokens.color.separator
    }

    Row {
        id: content
        objectName: "content"
        anchors.bottom: parent.bottom
        anchors.bottomMargin: dock.padding
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: dock.gap
        // Icons move when the row moves or resizes (icons growing or added) or an icon grows.
        onXChanged: dock.iconsMoved()
        onWidthChanged: dock.iconsMoved()

        Repeater {
            id: row
            model: dock.items
            delegate: DockSlot {}
            onItemAdded: dock.iconsMoved()
        }
    }

    // Name of the hovered (or keyboard-focused) app above its icon.
    Rectangle {
        id: label
        objectName: "nameLabel"
        readonly property int shownIndex: dock.hoveredIndex >= 0 ? dock.hoveredIndex
                                        : (dock.keyboardMode ? dock.currentIndex : -1)
        readonly property Item target: shownIndex >= 0 ? (row.itemAt(shownIndex) as DockSlot)?.icon ?? null : null
        visible: target !== null
        width: labelText.implicitWidth + 2 * Tokens.spacing.s
        height: dock.labelHeight
        radius: height / 2
        color: Tokens.material.popover
        border.width: Tokens.size.hairline
        border.color: Tokens.color.separator
        // Bound to geometry properties (not mapToItem) so it follows icons as they grow.
        x: target ? content.x + target.parent.x + target.x + target.width / 2 - width / 2 : 0
        y: target ? dock.height - dock.padding - target.height - height - Tokens.spacing.xs : 0
        Text {
            id: labelText
            anchors.centerIn: parent
            text: label.shownIndex >= 0 && label.shownIndex < dock.items.length ? dock.items[label.shownIndex].name : ""
            color: Tokens.color.label
            font: Tokens.text.body.font
        }
    }

    // Every slot is as tall as the largest icon, with its icon on the bottom edge, so icons
    // share a baseline however much each one is magnified.
    component DockSlot: Row {
        id: slot
        required property var modelData
        required property int index
        property alias icon: dockItem
        spacing: 0
        height: dock.maxSize

        Item {
            objectName: "separator"
            visible: slot.index === dock.separatorIndex && slot.index > 0
            width: visible ? dock.separatorWidth - dock.gap : 0
            height: dock.base
            anchors.bottom: parent.bottom
            Rectangle {
                anchors.centerIn: parent
                width: Tokens.size.hairline
                height: parent.height * 0.8
                color: Tokens.color.separator
            }
        }

        DockItem {
            id: dockItem
            objectName: "dockItem" + slot.index
            anchors.bottom: parent.bottom
            name: slot.modelData.name
            iconSource: slot.modelData.iconSource ?? ""
            running: slot.modelData.running
            launching: slot.modelData.launching === true
            size: magnifier.sizeAt(dock.restingCenter(slot.index))
            animateSize: !dock.hovering
            keyboardFocus: dock.keyboardMode && dock.activeFocus && dock.currentIndex === slot.index
            onActivated: dock.activated(slot.index)
            onSizeChanged: dock.iconsMoved()

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        dock.hoveredIndex = slot.index
                    else if (dock.hoveredIndex === slot.index)
                        dock.hoveredIndex = -1
                }
            }

        }
    }
}
