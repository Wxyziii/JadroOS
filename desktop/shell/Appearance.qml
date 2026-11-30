// Light/dark decision for the whole shell. Plain Qt Quick so it can be unit-tested;
// shell.qml feeds it the saved mode and pushes the result into Tokens.dark.
import QtQuick

QtObject {
    id: appearance

    readonly property list<string> modes: ["light", "dark", "auto"]

    // Requested mode: "light", "dark" or "auto" (follow the system color scheme).
    // Anything else (for example a hand-edited settings file) is treated as "auto".
    property string mode: "auto"
    property bool systemDark: Application.styleHints.colorScheme === Qt.ColorScheme.Dark

    readonly property string effectiveMode: isValid(mode) ? mode : "auto"
    readonly property bool dark: effectiveMode === "dark" || (effectiveMode === "auto" && systemDark)
    // The explicit mode that flips what is on screen now.
    readonly property string toggled: dark ? "light" : "dark"

    function isValid(candidate: string): bool {
        return modes.indexOf(candidate) >= 0
    }
}
