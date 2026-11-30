pragma ComponentBehavior: Bound
// JadroOS shell entry point, run by Quickshell (ADR-0005).
// Needs desktop/design-system/qml on QML_IMPORT_PATH; tools/dev-nested.sh sets it.
import QtQuick
import Quickshell
import Quickshell.Io
import JadroOS.DesignSystem

ShellRoot {
    id: shell

    // Light/dark/auto, saved across restarts. Missing or unreadable file: "auto".
    FileView {
        id: appearanceFile
        path: Quickshell.statePath("appearance.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // A missing file just means nothing was chosen yet.
        printErrors: false
        adapter: savedAppearance // qmllint disable missing-type
    }
    // Declared outside FileView so qmllint can resolve the id (Quickshell's qmltypes
    // don't export FileView's adapter property type).
    JsonAdapter {
        id: savedAppearance
        property string mode: "auto"
    }

    Appearance {
        id: appearance
        mode: savedAppearance.mode
    }

    Binding {
        target: Tokens
        property: "dark"
        value: appearance.dark
    }

    // Switch from a terminal (the Settings app will use the same calls):
    //   quickshell ipc --path desktop/shell/shell.qml call appearance set dark
    //   quickshell ipc --path desktop/shell/shell.qml call appearance toggle
    IpcHandler {
        target: "appearance"

        function get(): string {
            return appearance.effectiveMode + (appearance.dark ? " (dark)" : " (light)")
        }
        function set(mode: string): string {
            if (!appearance.isValid(mode))
                return "error: mode must be one of " + appearance.modes.join(", ")
            savedAppearance.mode = mode
            return get()
        }
        function toggle(): string {
            return set(appearance.toggled)
        }
    }

    // Per monitor: wallpaper behind everything, then the top and bottom bars.
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property ShellScreen modelData

            Wallpaper {
                screen: perScreen.modelData
            }
            TopBar {
                screen: perScreen.modelData
            }
            BottomBar {
                screen: perScreen.modelData
            }
        }
    }
}
