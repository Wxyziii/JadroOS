pragma ComponentBehavior: Bound
// A dropdown menu: rounded popover material with items, separators and keyboard navigation.
// Plain Qt Quick (no Quickshell types) so it can be unit-tested; TopBar.qml shows it in a popup.
//
// Keyboard: Up/Down move (skipping separators and disabled items), Enter/Space activate,
// Escape closes, Left/Right ask to switch to the neighbouring menu.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: panel

    // [{ action, text, enabled, separatorBefore, detail }]. detail (optional) is shown dimmed at
    // the trailing edge, e.g. why an item is unavailable; it's also the accessible description.
    property var items: []
    property int currentIndex: -1
    // Keyboard focus came from the keyboard: highlight follows currentIndex even without hover.
    property bool keyboardMode: false

    signal triggered(int index, string action)
    signal dismissed()
    signal moveRequested(int direction)

    readonly property int itemHeight: Tokens.size.targetMinimum - 2
    readonly property int padding: Tokens.spacing.xxs + 1

    // Widest label (plus its detail) and the item's text insets.
    readonly property real contentWidth: {
        let widest = 0
        for (const item of items) {
            const detail = item.detail ? Tokens.spacing.l + detailMetrics.advanceWidth(item.detail) : 0
            widest = Math.max(widest, metrics.advanceWidth(item.text) + detail)
        }
        return Math.ceil(widest) + Tokens.spacing.s + Tokens.spacing.l
    }

    implicitWidth: Math.max(Tokens.size.dockIcon * 3, contentWidth + 2 * padding)
    implicitHeight: column.implicitHeight + 2 * padding

    Accessible.role: Accessible.PopupMenu

    function isSelectable(index: int): bool {
        return index >= 0 && index < items.length && items[index].enabled === true
    }
    function step(direction: int) {
        if (items.length === 0)
            return
        let i = currentIndex
        for (let n = 0; n < items.length; n++) {
            i = (i + direction + items.length) % items.length
            if (isSelectable(i)) {
                currentIndex = i
                return
            }
        }
    }
    // Pointer tracking. On Wayland a newly shown popup gets synthetic hovers: first at a wrong
    // position (Qt doesn't know the popup's global position yet), then at the pointer's real one,
    // which differ. Positions reported in the first moments after opening are only recorded, and
    // highlighting starts once the pointer really moves from there; so a pointer resting where
    // the menu appears doesn't steal the keyboard's highlight.
    property point hoverOrigin: Qt.point(-1, -1)
    property double openedAt: 0
    readonly property int settleTime: 250
    function resetPointer() {
        hoverOrigin = Qt.point(-1, -1)
        openedAt = Date.now()
    }
    function pointerMoved(p: point): bool {
        if (hoverOrigin.x < 0 || Date.now() - openedAt < settleTime) {
            hoverOrigin = p
            return false
        }
        return Math.abs(p.x - hoverOrigin.x) + Math.abs(p.y - hoverOrigin.y) > 1
    }

    // The row box of an item (for tests).
    function itemBox(index: int): Item {
        const row = rows.itemAt(index)
        return row ? row.children[1] : null
    }

    function activate(index: int) {
        if (isSelectable(index))
            triggered(index, items[index].action)
    }
    // Open from the keyboard: highlight the first usable item.
    function openWithKeyboard() {
        resetPointer()
        keyboardMode = true
        currentIndex = -1
        step(1)
        forceActiveFocus()
    }

    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity {
        NumberAnimation {
            objectName: "fade"
            duration: Tokens.motion.fast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.motion.decelerate
        }
    }

    Keys.onUpPressed: { keyboardMode = true; step(-1) }
    Keys.onDownPressed: { keyboardMode = true; step(1) }
    Keys.onReturnPressed: activate(currentIndex)
    Keys.onEnterPressed: activate(currentIndex)
    Keys.onSpacePressed: activate(currentIndex)
    Keys.onEscapePressed: dismissed()
    Keys.onLeftPressed: moveRequested(-1)
    Keys.onRightPressed: moveRequested(1)

    Rectangle {
        id: background
        anchors.fill: parent
        radius: Tokens.radius.medium
        color: Tokens.material.popover
        border.width: Tokens.size.hairline
        border.color: Tokens.color.separator
    }

    Column {
        id: column
        x: panel.padding
        y: panel.padding
        width: panel.width - 2 * panel.padding

        Repeater {
            id: rows
            model: panel.items
            delegate: Column {
                id: row
                required property var modelData
                required property int index
                width: column.width

                Item {
                    visible: row.modelData.separatorBefore === true && row.index > 0
                    width: parent.width
                    height: visible ? Tokens.spacing.xs + 1 : 0
                    Rectangle {
                        objectName: "separator"
                        anchors.verticalCenter: parent.verticalCenter
                        x: Tokens.spacing.xs
                        width: parent.width - 2 * Tokens.spacing.xs
                        height: Tokens.size.hairline
                        color: Tokens.color.separator
                    }
                }

                Rectangle {
                    id: itemBox
                    objectName: "menuItem" + row.index
                    readonly property bool selectable: panel.isSelectable(row.index)
                    readonly property bool highlighted: selectable && panel.currentIndex === row.index
                    width: parent.width
                    height: panel.itemHeight
                    radius: Tokens.radius.small
                    color: highlighted ? Tokens.color.selection : "transparent"

                    Accessible.role: Accessible.MenuItem
                    Accessible.name: row.modelData.text
                    Accessible.description: row.modelData.detail ?? ""
                    Accessible.onPressAction: panel.activate(row.index)

                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: Tokens.spacing.s
                            right: detailText.visible ? detailText.left : parent.right
                            rightMargin: detailText.visible ? Tokens.spacing.s : Tokens.spacing.l
                            verticalCenter: parent.verticalCenter
                        }
                        text: row.modelData.text
                        font: Tokens.text.body.font
                        elide: Text.ElideRight
                        color: !itemBox.selectable ? Tokens.color.tertiaryLabel
                             : itemBox.highlighted ? Tokens.color.accentForeground
                             : Tokens.color.label
                    }

                    Text {
                        id: detailText
                        objectName: "detail"
                        anchors {
                            right: parent.right
                            rightMargin: Tokens.spacing.s
                            verticalCenter: parent.verticalCenter
                        }
                        visible: text.length > 0
                        text: row.modelData.detail ?? ""
                        font: Tokens.text.footnote.font
                        color: itemBox.highlighted ? Tokens.color.accentForeground : Tokens.color.tertiaryLabel
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        // Highlight on real pointer motion only: a popup can get a synthetic
                        // hover-enter when it appears, which mustn't pre-select an item.
                        onPositionChanged: mouse => {
                            if (!panel.pointerMoved(mapToItem(panel, mouse.x, mouse.y)))
                                return
                            panel.keyboardMode = false
                            if (itemBox.selectable)
                                panel.currentIndex = row.index
                        }
                        onExited: {
                            if (!panel.keyboardMode && panel.currentIndex === row.index)
                                panel.currentIndex = -1
                        }
                        onClicked: panel.activate(row.index)
                    }
                }
            }
        }
    }

    // Measure the widest label so the panel fits its items.
    FontMetrics {
        id: metrics
        font: Tokens.text.body.font
    }
    FontMetrics {
        id: detailMetrics
        font: Tokens.text.footnote.font
    }
}
