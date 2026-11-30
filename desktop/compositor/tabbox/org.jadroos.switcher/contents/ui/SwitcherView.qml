pragma ComponentBehavior: Bound
// The JadroOS window switcher's contents: one cell per window (live preview, app icon,
// minimized marker), the selected one highlighted, its title and app name underneath.
// Plain Qt Quick: KWin's types are only plugged in from main.qml, so this is unit-tested.
import QtQuick
import JadroOS.DesignSystem

FocusScope {
    id: view

    // Rows with roles caption, icon (image source), minimized, closeable, windowId
    // (KWin's tabbox model in the theme, a ListModel in tests).
    property var model
    property int currentIndex: 0  // set by the owner; see select()
    // Live preview for a cell. Gets `windowId` and `minimized` set; KWin's WindowThumbnail
    // in the theme, a plain item in tests. Null: no preview (icon only).
    property Component thumbnail: null
    // App icon for a cell. Gets `icon` (whatever the model's icon role holds; KWin gives a QIcon)
    // from its host, like `thumbnail`. Kirigami's Icon in the theme; null: no icon.
    property Component appIcon: null
    // Room the switcher may use (the theme passes the screen size).
    property size available: Qt.size(1280, 800)
    // Draw the panel material fully opaque (when nothing blurs what's behind it).
    property bool opaqueMaterial: false
    // Screen aspect for preview cells.
    property real aspect: available.width / Math.max(1, available.height)

    // The current window's caption and minimized state (published by its cell).
    property string currentCaption: ""
    property bool currentMinimized: false

    signal activated(int index)
    signal selected(int index)

    // Counted with a Repeater, which updates as soon as the model changes (GridView.count
    // lags until the next layout, which made the column maths use stale numbers).
    readonly property int count: counter.count

    // Cell geometry: previews shrink (down to a floor) and wrap into rows as windows add up.
    readonly property real padding: Tokens.spacing.l
    readonly property real cellPadding: Tokens.spacing.xs
    readonly property real maxPreviewWidth: 220
    readonly property real minPreviewWidth: 120
    readonly property real maxWidth: available.width * 0.9 - 2 * padding
    readonly property int columns: {
        if (count === 0)
            return 1
        const fit = Math.max(1, Math.floor(maxWidth / (minPreviewWidth + 2 * cellPadding)))
        return Math.min(count, fit, 8)
    }
    readonly property int rows: Math.max(1, Math.ceil(count / columns))
    readonly property real previewWidth: Math.max(minPreviewWidth,
        Math.min(maxPreviewWidth, maxWidth / columns - 2 * cellPadding))
    readonly property real previewHeight: Math.round(previewWidth / aspect)
    readonly property real iconSize: Math.round(Math.min(48, previewWidth * 0.28))
    readonly property real cellWidth: previewWidth + 2 * cellPadding
    // Room under the preview for the overlapping icon.
    readonly property real cellHeight: previewHeight + iconSize / 2 + 2 * cellPadding
    readonly property real captionHeight: Tokens.text.title3.lineHeight + Tokens.text.callout.lineHeight + Tokens.spacing.xs

    implicitWidth: (count === 0 ? 320 : columns * cellWidth) + 2 * padding
    implicitHeight: (count === 0 ? 96 : rows * cellHeight + captionHeight + Tokens.spacing.s) + 2 * padding

    Accessible.role: Accessible.List
    Accessible.name: qsTr("Windows")

    // Ask to select a cell (wrapping). The owner sets currentIndex in response (KWin's tabbox
    // in the theme), so currentIndex stays bound to the switcher's own selection.
    function select(i: int) {
        if (count === 0)
            return
        selected(((i % count) + count) % count)
    }
    function rowData(i: int): var {
        return i >= 0 && i < count ? grid.itemAtIndex(i) : null
    }

    Keys.onLeftPressed: select(currentIndex - 1)
    Keys.onRightPressed: select(currentIndex + 1)
    Keys.onUpPressed: select(currentIndex - columns)
    Keys.onDownPressed: select(currentIndex + columns)

    Repeater {
        id: counter
        model: view.model
        delegate: Item {}
    }

    Rectangle {
        id: panel
        objectName: "panel"
        anchors.fill: parent
        radius: Tokens.radius.xlarge
        readonly property color material: Tokens.material.popover
        color: view.opaqueMaterial ? Qt.rgba(material.r, material.g, material.b, 1) : material
        border.width: Tokens.size.hairline
        border.color: Tokens.color.separator
    }

    GridView {
        id: grid
        objectName: "grid"
        x: view.padding
        y: view.padding
        width: view.columns * view.cellWidth
        height: view.rows * view.cellHeight
        cellWidth: view.cellWidth
        cellHeight: view.cellHeight
        model: view.model
        currentIndex: view.currentIndex
        interactive: false
        visible: view.count > 0

        delegate: Cell {}
    }

    component Cell: Item {
        id: cell
        required property int index
        required property string caption
        required property var icon
        required property bool minimized
        required property var windowId
        objectName: "cell" + index
        readonly property bool isCurrent: index === view.currentIndex
        width: view.cellWidth
        height: view.cellHeight

        Accessible.role: Accessible.ListItem
        Accessible.name: cell.minimized ? qsTr("%1, minimized").arg(cell.caption) : cell.caption
        Accessible.selected: cell.isCurrent

        Binding {
            when: cell.isCurrent
            target: view
            property: "currentCaption"
            value: cell.caption
        }
        Binding {
            when: cell.isCurrent
            target: view
            property: "currentMinimized"
            value: cell.minimized
        }

        // Selection: drawn by the cell itself so it's exactly where the current cell is.
        Rectangle {
            objectName: "selection"
            anchors.fill: parent
            visible: cell.isCurrent
            radius: Tokens.radius.large
            color: Tokens.color.controlFillPressed
            border.width: 2
            border.color: Tokens.color.focusRing
        }

        Item {
            id: previewBox
            objectName: "preview"
            x: view.cellPadding
            y: view.cellPadding
            width: view.previewWidth
            height: view.previewHeight
            opacity: cell.minimized ? 0.45 : 1

            Rectangle {
                // Backdrop so empty or still-loading previews have a shape.
                anchors.fill: parent
                radius: Tokens.radius.small
                color: Tokens.color.controlFill
            }
            // The preview component reads `windowId` and `minimized` from its host (its
            // parent), which keeps this file free of KWin types.
            PreviewHost {
                anchors.fill: parent
                windowId: cell.windowId
                minimized: cell.minimized
                Loader {
                    anchors.fill: parent
                    active: view.thumbnail !== null
                    sourceComponent: view.thumbnail
                }
            }
        }

        IconHost {
            objectName: "appIcon"
            anchors.horizontalCenter: previewBox.horizontalCenter
            anchors.verticalCenter: previewBox.bottom
            width: view.iconSize
            height: view.iconSize
            icon: cell.icon
            Loader {
                anchors.fill: parent
                active: view.appIcon !== null
                sourceComponent: view.appIcon
            }
        }

        Rectangle {
            objectName: "minimizedBadge"
            visible: cell.minimized
            anchors.top: previewBox.top
            anchors.right: previewBox.right
            anchors.margins: Tokens.spacing.xxs
            width: badgeText.implicitWidth + Tokens.spacing.xs * 2
            height: badgeText.implicitHeight + Tokens.spacing.xxs
            radius: height / 2
            color: Tokens.material.popover
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: qsTr("Minimized")
                color: Tokens.color.secondaryLabel
                font: Tokens.text.caption.font
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: view.select(cell.index)
            onClicked: view.activated(cell.index)
        }
    }

    component IconHost: Item {
        property var icon
    }
    component PreviewHost: Item {
        property var windowId
        property bool minimized
    }

    // Title of the selected window, and whether it's minimized, under the previews.
    Column {
        objectName: "caption"
        visible: view.count > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.padding + grid.height + Tokens.spacing.s
        width: parent.width - 2 * view.padding
        spacing: Tokens.spacing.xxs

        Text {
            objectName: "title"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: view.count > 0 ? view.currentCaption : ""
            color: Tokens.color.label
            font: Tokens.text.title3.font
            elide: Text.ElideMiddle
        }
        Text {
            objectName: "subtitle"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: view.currentMinimized ? qsTr("Minimized") : " "
            color: Tokens.color.secondaryLabel
            font: Tokens.text.callout.font
        }
    }

    Text {
        objectName: "empty"
        visible: view.count === 0
        anchors.centerIn: parent
        text: qsTr("No open windows")
        color: Tokens.color.secondaryLabel
        font: Tokens.text.body.font
    }
}
