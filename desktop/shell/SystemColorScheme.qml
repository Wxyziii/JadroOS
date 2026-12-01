// Applies a KDE color scheme so the system follows the shell's light/dark choice: apps, window
// decorations, Alt+Tab and Mission Control read their colors from it, the shell from Tokens.
// One switch for everything, as on the reference (Phase 2 audit, finding 1).
//
// `schemes` lists candidates in order (JadroOS's own, then Breeze's); the first that
// plasma-apply-colorscheme knows is applied. It writes kdeglobals and tells running apps and
// KWin, which update at once. Empty `schemes` (auto) applies nothing: the shell follows the
// system scheme then. Applied at startup and on every change, so a scheme changed while the
// shell wasn't running is put right. plasma-apply-colorscheme (plasma-workspace) is a session
// dependency.
import QtQuick
import Quickshell.Io

Item {
    id: scheme

    visible: false

    property list<string> schemes: []
    // The scheme last applied ("" before the first time; for IPC and tests).
    property string applied: ""

    property bool pending: false
    onSchemesChanged: apply()
    Component.onCompleted: apply()

    function apply() {
        if (schemes.length === 0)
            return
        if (runner.running) {
            pending = true
            return
        }
        const list = Array.from(schemes)
        // Positional parameters, so scheme names are never parsed as shell code.
        runner.command = ["sh", "-c",
            'for s in "$@"; do plasma-apply-colorscheme "$s" >/dev/null && { echo "$s"; exit 0; }; done; exit 1',
            "sh"].concat(list)
        runner.running = true
    }

    Process {
        id: runner
        stdout: SplitParser {
            onRead: line => scheme.applied = line
        }
        onExited: code => {
            if (code !== 0)
                console.warn("color scheme: none of", command.slice(4).join(", "), "could be applied")
            if (scheme.pending) {
                scheme.pending = false
                // Not from inside this handler (see CompositorSettings).
                Qt.callLater(scheme.apply)
            }
        }
    }
}
