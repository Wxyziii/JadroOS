pragma ComponentBehavior: Bound
// The menu bar's contents: app menu entries on the left, status icons and clock on the right.
// Plain Qt Quick (no Quickshell types) so it can be unit-tested; TopBar.qml wires it up.
//
// Keyboard: Left/Right move between entries, Enter/Space/Down open the focused entry's menu,
// Escape leaves the menu bar.
import QtQuick
import JadroOS.DesignSystem

Item {
    id: bar

    // Top-level entries: [{ text, bold, mark }]. The system menu (mark: the JadroOS mark, text as
    // its accessible name) and the app menu; the global menu adds more (T4.5).
    property var menus: []
    // Index of the entry whose menu is open, -1 for none.
    property int openMenu: -1
    // Focus arrived from the keyboard (shows focus rings).
    property bool keyboardMode: false

    property date now: new Date()
    property var locale: Qt.locale()

    readonly property string clockText: locale.toString(now, "ddd d MMM") + "  "
        + locale.toString(now, locale.timeFormat(Locale.ShortFormat))
    readonly property string clockAccessibleText: locale.toString(now, Locale.LongFormat)

    signal menuRequested(int index, Item anchor)
    signal released()

    implicitHeight: Tokens.size.menuBarHeight

    function entry(index: int): Item {
        return entries.itemAt(index) as Item
    }
    // Put keyboard focus on an entry (wraps around).
    function focusEntry(index: int) {
        if (entries.count === 0)
            return
        const i = ((index % entries.count) + entries.count) % entries.count
        keyboardMode = true
        entry(i).forceActiveFocus()
    }
    function focusedIndex(): int {
        for (let i = 0; i < entries.count; i++) {
            if (entry(i).activeFocus)
                return i
        }
        return -1
    }

    Row {
        id: leading
        objectName: "leading"
        anchors {
            left: parent.left
            leftMargin: Tokens.spacing.s
            verticalCenter: parent.verticalCenter
        }
        spacing: 0

        Repeater {
            id: entries
            model: bar.menus
            delegate: MenuBarButton {
                id: entryButton
                required property var modelData
                required property int index
                objectName: "menuEntry" + index
                text: modelData.text
                bold: modelData.bold === true
                mark: modelData.mark === true
                open: bar.openMenu === index
                keyboardFocus: bar.keyboardMode
                onActivated: bar.menuRequested(index, entryButton)

                Keys.onLeftPressed: bar.focusEntry(index - 1)
                Keys.onRightPressed: bar.focusEntry(index + 1)
                Keys.onDownPressed: bar.menuRequested(index, entryButton)
                Keys.onReturnPressed: bar.menuRequested(index, entryButton)
                Keys.onEnterPressed: bar.menuRequested(index, entryButton)
                Keys.onSpacePressed: bar.menuRequested(index, entryButton)
                Keys.onEscapePressed: {
                    bar.keyboardMode = false
                    bar.released()
                }
            }
        }
    }

    Row {
        id: trailing
        objectName: "trailing"
        anchors {
            right: parent.right
            rightMargin: Tokens.spacing.s
            verticalCenter: parent.verticalCenter
        }
        spacing: Tokens.spacing.m

        StatusIcons {
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            id: clock
            objectName: "clock"
            anchors.verticalCenter: parent.verticalCenter
            text: bar.clockText
            color: Tokens.color.label
            font: Tokens.text.body.font
            Accessible.role: Accessible.StaticText
            Accessible.name: bar.clockAccessibleText
        }
    }
}
