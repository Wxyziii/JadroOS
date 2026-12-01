pragma ComponentBehavior: Bound
// Mission Control (T2.5) for one screen: the spaces bar along the top (every desktop as a
// small preview, plus a button to add one) and the current space's windows side by side
// below it.
//
// Plain Qt Quick: KWin's parts (window thumbnails, the wallpaper) come in as components, so
// this view is unit-tested with stand-ins. ScreenView.qml connects it to KWin.
//
// `activation` goes from 0 (windows where they really are) to 1 (laid out); the host animates
// it, or a touchpad swipe drives it. With reduceMotion nothing moves: the laid-out windows
// cross-fade with the real ones.
//
// Keyboard: arrows move between windows, Enter or Space opens the selected one, Escape
// leaves, Ctrl+Left/Right shows the previous/next space.
import QtQuick
import JadroOS.DesignSystem
import "layout.js" as Layout

FocusScope {
    id: view

    // Windows of the current space: [{ key, caption, x, y, width, height }], geometry in this
    // view's coordinates (where they are on screen).
    property var windows: []
    // Every space: [{ key, name, windows: [{ key, x, y, width, height }] }].
    property var desktops: []
    property int currentDesktop: 0
    property real activation: 0
    property bool reduceMotion: false
    property bool canAddDesktop: true
    // Room kept free at the bottom for the Dock, which stays visible.
    property real bottomInset: 0
    // The Dock's icons for running apps: [{ key, x, y, width, height }] in this view's
    // coordinates, each with the window clicking it opens (first match wins). The Dock is only a
    // picture here, so clicks on it are answered from this list.
    property var dockTargets: []
    // A window's picture. Gets `windowKey`; fills its parent.
    property Component thumbnail: Rectangle {
        property var windowKey
        color: Tokens.color.windowBackground
        border.color: Tokens.color.separator
    }
    // The wallpaper. Fills its parent.
    property Component background: Rectangle {
        color: Tokens.color.wallpaperBase
    }
    // Drawn over the windows at its own place, e.g. the Dock. Optional.
    property Component foreground

    signal windowActivated(var key)
    // Switch to a space and leave Mission Control (clicking its preview).
    signal desktopActivated(int index)
    // Show another space's windows and stay (Ctrl+Left/Right).
    signal desktopShown(int index)
    signal windowMovedToDesktop(var key, int index)
    signal desktopAdded()
    signal desktopRemoved(int index)
    signal dismissed()

    // Keyboard selection and pointer hover, as indexes into `windows`.
    property int selectedIndex: -1
    property int hoveredIndex: -1
    readonly property int highlightedIndex: hoveredIndex >= 0 ? hoveredIndex : selectedIndex

    readonly property real progress: reduceMotion ? 1 : Math.max(0, Math.min(1, activation))
    readonly property real fade: Math.max(0, Math.min(1, activation))

    // Spaces bar: previews at the screen's shape, an eighth of its height.
    readonly property real previewHeight: Math.round(Math.max(48, height / 8))
    readonly property real previewWidth: Math.round(previewHeight * (width > 0 && height > 0 ? width / height : 16 / 9))
    readonly property real barHeight: previewHeight + Tokens.text.caption.lineHeight + 3 * Tokens.spacing.s
    readonly property real gap: Tokens.spacing.l
    readonly property rect windowArea: Qt.rect(Tokens.spacing.xl, barHeight + Tokens.spacing.l,
        Math.max(0, width - 2 * Tokens.spacing.xl),
        Math.max(0, height - bottomInset - barHeight - Tokens.spacing.l - Tokens.spacing.xl - Tokens.text.body.lineHeight))
    // Laid-out rectangles, one per window.
    readonly property var layout: Layout.arrange(windows, windowArea, gap)

    onWindowsChanged: {
        if (selectedIndex >= windows.length)
            selectedIndex = windows.length - 1
        hoveredIndex = -1
    }

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Mission Control")

    function select(dx: int, dy: int) {
        const next = Layout.neighbor(layout, selectedIndex, dx, dy)
        if (next >= 0)
            selectedIndex = next
    }
    function activateSelected() {
        if (selectedIndex >= 0 && selectedIndex < windows.length)
            windowActivated(windows[selectedIndex].key)
    }
    // Index of the space whose preview is at `point` (view coordinates), or -1.
    function desktopAt(point: point): int {
        for (let i = 0; i < previews.count; i++) {
            const p = previews.itemAt(i) as Item
            if (!p)
                continue
            const local = p.mapFromItem(view, point.x, point.y)
            if (local.x >= 0 && local.y >= 0 && local.x <= p.width && local.y <= p.height)
                return i
        }
        return -1
    }

    Keys.onLeftPressed: event => {
        if (event.modifiers & Qt.ControlModifier) {
            if (currentDesktop > 0)
                desktopShown(currentDesktop - 1)
        } else {
            select(-1, 0)
        }
    }
    Keys.onRightPressed: event => {
        if (event.modifiers & Qt.ControlModifier) {
            if (currentDesktop < desktops.length - 1)
                desktopShown(currentDesktop + 1)
        } else {
            select(1, 0)
        }
    }
    Keys.onUpPressed: select(0, -1)
    Keys.onDownPressed: select(0, 1)
    Keys.onReturnPressed: activateSelected()
    Keys.onEnterPressed: activateSelected()
    Keys.onSpacePressed: activateSelected()
    Keys.onEscapePressed: dismissed()

    // Wallpaper, dimmed as Mission Control comes in.
    Loader {
        anchors.fill: parent
        sourceComponent: view.background
    }
    Rectangle {
        objectName: "dim"
        anchors.fill: parent
        color: "black"
        opacity: 0.25 * view.fade
    }
    // The window a Dock icon at (x, y) opens, or undefined.
    function dockTargetAt(x: real, y: real): var {
        const t = dockTargets.find(d => x >= d.x && x < d.x + d.width && y >= d.y && y < d.y + d.height)
        return t ? t.key : undefined
    }

    // Clicking a running app's Dock icon opens its window; clicking the empty space leaves.
    MouseArea {
        anchors.fill: parent
        onClicked: mouse => {
            const key = view.dockTargetAt(mouse.x, mouse.y)
            if (key !== undefined)
                view.windowActivated(key)
            else
                view.dismissed()
        }
    }

    // With reduce motion: the windows where they are, fading out as the laid-out ones fade in.
    Repeater {
        model: view.reduceMotion ? view.windows : []
        delegate: Loader {
            required property var modelData
            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height
            opacity: 1 - view.fade
            sourceComponent: view.thumbnail
            onLoaded: (item as Item).windowKey = modelData.key // qmllint disable missing-property
        }
    }

    // --- Spaces bar ---------------------------------------------------------------------
    Item {
        id: bar
        objectName: "spacesBar"
        x: 0
        y: view.reduceMotion ? 0 : -view.barHeight * (1 - view.fade)
        width: view.width
        height: view.barHeight
        opacity: view.fade

        Row {
            id: previewRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: Tokens.spacing.s
            spacing: Tokens.spacing.l

            Repeater {
                id: previews
                model: view.desktops
                delegate: DesktopPreview {}
            }
        }

        // Add a space (macOS shows it at the right end of the bar).
        Rectangle {
            id: addButton
            objectName: "addDesktop"
            visible: view.canAddDesktop
            width: Tokens.size.targetLarge
            height: Tokens.size.targetLarge
            radius: Tokens.radius.medium
            anchors.right: parent.right
            anchors.rightMargin: Tokens.spacing.xl
            y: Tokens.spacing.s + (view.previewHeight - height) / 2
            color: addArea.containsMouse ? Tokens.material.popover : Qt.rgba(1, 1, 1, 0.16)
            border.width: Tokens.size.hairline
            border.color: Tokens.color.separator
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Add desktop")
            Accessible.onPressAction: view.desktopAdded()
            Text {
                anchors.centerIn: parent
                text: "+"
                color: addArea.containsMouse ? Tokens.color.label : "white"
                font.family: Tokens.fontFamily
                font.pixelSize: parent.height * 0.6
                font.weight: Font.Light
            }
            MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: view.desktopAdded()
            }
        }
    }

    // --- Windows ------------------------------------------------------------------------
    Repeater {
        id: tiles
        model: view.windows
        delegate: WindowTile {}
    }

    Loader {
        objectName: "foreground"
        sourceComponent: view.foreground
        active: view.foreground !== null
        z: 3
    }

    // Name of the hovered or selected window, below it.
    Rectangle {
        id: caption
        objectName: "caption"
        readonly property int index: view.highlightedIndex
        readonly property Item tile: index >= 0 ? tiles.itemAt(index) : null
        // Hidden while dragging: the space previews' names are what matter then.
        visible: tile !== null && view.fade > 0.99 && !(tile as WindowTile).dragging
        z: 4
        width: Math.min(captionText.implicitWidth + 2 * Tokens.spacing.m, view.width * 0.4)
        height: Tokens.text.body.lineHeight + 2 * Tokens.spacing.xxs
        radius: height / 2
        color: Tokens.material.popover
        border.width: Tokens.size.hairline
        border.color: Tokens.color.separator
        x: tile ? Math.max(0, Math.min(view.width - width, tile.x + (tile.width - width) / 2)) : 0
        y: tile ? Math.min(view.height - height, tile.y + tile.height + Tokens.spacing.xs) : 0
        Text {
            id: captionText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 2 * Tokens.spacing.m)
            elide: Text.ElideRight
            text: caption.index >= 0 && caption.index < view.windows.length ? view.windows[caption.index].caption : ""
            color: Tokens.color.label
            font: Tokens.text.body.font
        }
    }

    // One window: moves from where it is to its laid-out place with `progress`, can be
    // clicked, and dragged onto a space's preview.
    component WindowTile: Item {
        id: tile
        required property var modelData
        required property int index
        readonly property var target: index < view.layout.length ? view.layout[index] : modelData
        readonly property bool highlighted: view.highlightedIndex === index
        property bool dragging: false

        objectName: "window" + index
        x: modelData.x + (target.x - modelData.x) * view.progress
        y: modelData.y + (target.y - modelData.y) * view.progress
        width: modelData.width + (target.width - modelData.width) * view.progress
        height: modelData.height + (target.height - modelData.height) * view.progress
        opacity: view.reduceMotion ? view.fade : 1
        z: dragging ? 2 : 1

        Accessible.role: Accessible.Button
        Accessible.name: modelData.caption
        Accessible.onPressAction: view.windowActivated(modelData.key)

        Loader {
            id: picture
            anchors.fill: parent
            sourceComponent: view.thumbnail
            onLoaded: (item as Item).windowKey = tile.modelData.key // qmllint disable missing-property
        }
        // Highlight (hover, keyboard selection, dragging).
        Rectangle {
            objectName: "highlight"
            anchors.fill: parent
            anchors.margins: -Tokens.size.focusRingWidth - 1
            radius: Tokens.radius.medium
            color: "transparent"
            border.width: Tokens.size.focusRingWidth
            border.color: Tokens.color.focusRing
            visible: (tile.highlighted || tile.dragging) && view.fade > 0.99
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            property point pressedAt
            // Where it was grabbed: in the view, and as a fraction of the window.
            property point startPoint
            property point grab
            property size startSize
            property bool moved: false
            onEntered: view.hoveredIndex = tile.index
            onExited: if (view.hoveredIndex === tile.index) view.hoveredIndex = -1
            onPressed: mouse => {
                pressedAt = Qt.point(mouse.x, mouse.y)
                startPoint = mapToItem(view, mouse.x, mouse.y)
                grab = Qt.point(mouse.x / tile.width, mouse.y / tile.height)
                startSize = Qt.size(tile.width, tile.height)
                moved = false
            }
            onPositionChanged: mouse => {
                if (!pressed)
                    return
                if (!moved && Math.hypot(mouse.x - pressedAt.x, mouse.y - pressedAt.y) < 6)
                    return
                moved = true
                tile.dragging = true
                // Follow the pointer, shrinking to a space preview's scale on the way up to the
                // spaces bar (as on the reference), so the previews stay in view.
                const p = mapToItem(view, mouse.x, mouse.y)
                const toBar = startPoint.y - view.barHeight / 2
                const t = toBar > 0 ? Math.max(0, Math.min(1, (startPoint.y - p.y) / toBar)) : 1
                // At the bar: twice its size in a preview (never larger than it was).
                const small = view.width > 0 ? view.previewWidth / view.width : 0.1
                const k = 1 + (Math.min(1, 2 * small * tile.modelData.width / startSize.width) - 1) * t
                tile.width = startSize.width * k
                tile.height = startSize.height * k
                tile.x = p.x - grab.x * tile.width
                tile.y = p.y - grab.y * tile.height
            }
            onReleased: mouse => {
                if (!moved) {
                    view.windowActivated(tile.modelData.key)
                    return
                }
                const p = mapToItem(view, mouse.x, mouse.y)
                const target = view.desktopAt(p)
                tile.dragging = false
                // Back to the laid-out place (or the window leaves this space).
                tile.x = Qt.binding(() => tile.modelData.x + (tile.target.x - tile.modelData.x) * view.progress)
                tile.y = Qt.binding(() => tile.modelData.y + (tile.target.y - tile.modelData.y) * view.progress)
                tile.width = Qt.binding(() => tile.modelData.width + (tile.target.width - tile.modelData.width) * view.progress)
                tile.height = Qt.binding(() => tile.modelData.height + (tile.target.height - tile.modelData.height) * view.progress)
                if (target >= 0 && target !== view.currentDesktop)
                    view.windowMovedToDesktop(tile.modelData.key, target)
            }
        }
    }

    // One space in the bar: its wallpaper and windows in miniature, its name below.
    component DesktopPreview: Item {
        id: preview
        required property var modelData
        required property int index
        readonly property bool current: index === view.currentDesktop
        readonly property bool hovered: previewArea.containsMouse || closeArea.containsMouse

        objectName: "desktop" + index
        width: view.previewWidth
        height: view.previewHeight + Tokens.text.caption.lineHeight + Tokens.spacing.xs

        Accessible.role: Accessible.Button
        Accessible.name: modelData.name
        Accessible.onPressAction: view.desktopActivated(index)

        Item {
            id: screenPreview
            width: view.previewWidth
            height: view.previewHeight
            clip: true
            Loader {
                anchors.fill: parent
                sourceComponent: view.background
            }
            // Its windows, scaled down from the screen.
            Repeater {
                model: preview.modelData.windows ?? []
                delegate: Loader {
                    required property var modelData
                    readonly property real scale_: view.width > 0 ? view.previewWidth / view.width : 0
                    x: modelData.x * scale_
                    y: modelData.y * scale_
                    width: modelData.width * scale_
                    height: modelData.height * scale_
                    sourceComponent: view.thumbnail
                    onLoaded: (item as Item).windowKey = modelData.key // qmllint disable missing-property
                }
            }
        }
        Rectangle {
            objectName: "frame"
            anchors.fill: screenPreview
            anchors.margins: -border.width
            radius: Tokens.radius.small
            color: "transparent"
            border.width: preview.current ? 2 : Tokens.size.hairline
            border.color: preview.current ? "white" : Qt.rgba(1, 1, 1, 0.4)
        }
        Text {
            anchors.top: screenPreview.bottom
            anchors.topMargin: Tokens.spacing.xs
            anchors.horizontalCenter: parent.horizontalCenter
            text: preview.modelData.name
            color: "white"
            font: Tokens.text.caption.font
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.4)
        }
        MouseArea {
            id: previewArea
            anchors.fill: screenPreview
            hoverEnabled: true
            onClicked: view.desktopActivated(preview.index)
        }
        // Remove the space (shown on hover; not for the last one).
        Rectangle {
            objectName: "removeDesktop"
            visible: preview.hovered && view.desktops.length > 1
            width: Tokens.size.targetMinimum
            height: width
            radius: width / 2
            x: -width / 3
            y: -height / 3
            color: Tokens.material.popover
            border.width: Tokens.size.hairline
            border.color: Tokens.color.separator
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Remove %1").arg(preview.modelData.name)
            Accessible.onPressAction: view.desktopRemoved(preview.index)
            Text {
                anchors.centerIn: parent
                text: "×"
                color: Tokens.color.label
                font.family: Tokens.fontFamily
                font.pixelSize: parent.height * 0.7
            }
            MouseArea {
                id: closeArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: view.desktopRemoved(preview.index)
            }
        }
    }
}
