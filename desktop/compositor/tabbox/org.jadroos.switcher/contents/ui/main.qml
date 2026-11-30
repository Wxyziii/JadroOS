// JadroOS window switcher (KWin tabbox theme, T2.1). KWin's TabBoxSwitcher supplies the
// windows in most-recent order (session defaults: every window, focus-chain switching) and
// handles Alt+Tab, Shift reverse and Escape; this file only shows SwitcherView in a window.
// org.kde.kwin exists only inside KWin, so qmllint can't check this file; SwitcherView is.
import QtQuick
import QtQuick.Window
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami
import JadroOS.DesignSystem

KWin.TabBoxSwitcher {
    id: tabBox

    // KWin runs its own copy of the tokens: follow the color scheme's palette for dark mode,
    // like the window decoration does.
    SystemPalette {
        id: systemPalette
    }
    Binding {
        target: Tokens
        property: "dark"
        value: systemPalette.window.hslLightness < 0.5
    }

    // The session turns KWin's blur off (T1.6 defaults), so a translucent material would show
    // the windows behind the switcher; use the opaque form of the material instead.
    Binding {
        target: Tokens
        property: "reduceTransparency"
        value: true
    }

    Instantiator {
        active: tabBox.visible
        delegate: Window {
            id: switcherWindow
            visible: true
            flags: Qt.ToolTip | Qt.FramelessWindowHint
            color: "transparent"
            width: view.implicitWidth
            height: view.implicitHeight
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - width) / 2
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - height) / 2

            SwitcherView {
                id: view
                anchors.fill: parent
                focus: true
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                available: Qt.size(tabBox.screenGeometry.width, tabBox.screenGeometry.height)
                onSelected: index => tabBox.currentIndex = index
                onActivated: index => tabBox.model.activate(index)
                appIcon: Component {
                    Kirigami.Icon {
                        // Parent chain: Loader -> SwitcherView's IconHost (icon).
                        source: parent && parent.parent ? parent.parent["icon"] : ""
                    }
                }
                thumbnail: Component {
                    KWin.WindowThumbnail {
                        // Parent chain: Loader -> SwitcherView's PreviewHost (windowId, minimized).
                        wId: parent && parent.parent ? parent.parent["windowId"] : ""
                    }
                }
            }
        }
    }
}
