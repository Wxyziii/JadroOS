// Shell settings that KWin's JadroOS effects follow. Reduce motion turns the minimize-to-Dock
// animation (T2.4) into a cross-fade: written to kwinrc [Effect-org.jadroos.minimize] (the
// shell and KWin share XDG_CONFIG_HOME), then KWin is asked to reload the effect over D-Bus.
// kwriteconfig6 (KConfig, which KWin needs) and dbus-send (D-Bus) are session dependencies.
import QtQuick
import Quickshell.Io

Item {
    id: settings

    visible: false

    property bool reduceMotion: false
    // Value KWin was last told about ("" before the first write; for tests and IPC).
    property string applied: ""

    onReduceMotionChanged: apply()
    Component.onCompleted: apply()

    function wanted(): string {
        return reduceMotion ? "true" : "false"
    }
    function apply() {
        // A change while a write runs is applied when it finishes.
        if (writer.running || reloader.running)
            return
        // Built here, not bound: a binding could still hold the previous value when this runs
        // from onReduceMotionChanged.
        writer.value = wanted()
        writer.command = ["kwriteconfig6", "--file", "kwinrc", "--group", "Effect-org.jadroos.minimize",
            "--key", "ReduceMotion", "--type", "bool", writer.value]
        writer.running = true
    }

    Process {
        id: writer
        property string value
        onExited: code => {
            if (code !== 0) {
                console.warn("compositor settings: kwriteconfig6 failed with", code)
                return
            }
            reloader.value = value
            reloader.running = true
        }
    }
    Process {
        id: reloader
        property string value
        command: ["dbus-send", "--session", "--type=method_call", "--dest=org.kde.KWin", "/Effects",
            "org.kde.kwin.Effects.reconfigureEffect", "string:org.jadroos.minimize"]
        // The file is written either way: if KWin isn't up yet (or the effect isn't loaded),
        // it reads the value when the effect loads.
        onExited: code => {
            if (code !== 0)
                console.warn("compositor settings: couldn't ask KWin to reload the effect:", code)
            settings.applied = value
            if (value !== settings.wanted())
                settings.apply()
        }
    }
}
