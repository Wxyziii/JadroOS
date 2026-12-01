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
    // KDE color schemes to apply so apps, window decorations and KWin's own surfaces follow an
    // explicit choice: JadroOS's (generated from the tokens), else Breeze's if it isn't installed.
    // Empty in auto, where the shell follows the system scheme instead.
    readonly property list<string> colorSchemes: effectiveMode === "dark" ? ["JadroOSDark", "BreezeDark"]
        : effectiveMode === "light" ? ["JadroOSLight", "BreezeLight"] : []

    function isValid(candidate: string): bool {
        return modes.indexOf(candidate) >= 0
    }
}
