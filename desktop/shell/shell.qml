// JadroOS shell entry point, run by Quickshell (ADR-0005).
// Needs desktop/design-system/qml on QML_IMPORT_PATH; tools/dev-nested.sh sets it.
import QtQuick
import Quickshell
import JadroOS.DesignSystem

ShellRoot {
    // Temporary appearance switch until settings exist: JADRO_APPEARANCE=dark tools/dev-nested.sh
    Component.onCompleted: Tokens.dark = Quickshell.env("JADRO_APPEARANCE") === "dark"

    // One top bar and one bottom bar per monitor.
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData

            TopBar {
                screen: perScreen.modelData
            }
            BottomBar {
                screen: perScreen.modelData
            }
        }
    }
}
