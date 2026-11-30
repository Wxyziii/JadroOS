// Shell settings that KWin's minimize animation (T2.4) and Mission Control (T2.5) follow.
//
// Minimizing into the Dock uses KWin's Magic Lamp (Genie style) for motion.duration.window ms.
// With Reduce motion on, the shell swaps in JadroOS's own effect (org.jadroos.minimize), which
// then cross-fades in place. KWin is switched over D-Bus by unloading the other effect and
// loading the chosen one (loading reads its config afresh). When the setting changes it's also
// written to kwinrc (the shell and KWin share XDG_CONFIG_HOME), so it holds when KWin restarts.
// At startup the shell only switches over D-Bus: KWin saves kwinrc while it starts, and writes
// made at the same moment were lost (seen in the nested session). The session defaults hold
// the normal case; the shell switches again on every start.
// kwriteconfig6 (KConfig, which KWin needs) and dbus-send (D-Bus) are session dependencies.
import QtQuick
import Quickshell.Io

Item {
    id: settings

    visible: false

    property bool reduceMotion: false
    // Value KWin was last given ("" before the first time; for tests and IPC).
    property string applied: ""
    // The minimize effect the shell last loaded ("" before the first time).
    property string minimizeEffect: ""

    readonly property string genie: "magiclamp"
    readonly property string jadro: "org.jadroos.minimize"
    readonly property string missionControl: "org.jadroos.missioncontrol"
    // tokens.json motion.duration.window (Tokens.motion.window reads 0 while Reduce motion is
    // on, and Magic Lamp is configured for when it's off). The nested test checks they match.
    readonly property int genieDuration: 400

    onReduceMotionChanged: apply(true)
    Component.onCompleted: apply(false)

    function wanted(): string {
        return reduceMotion ? "true" : "false"
    }
    // kwriteconfig6 knows only "bool"; anything else is written as plain text (numbers too).
    function writeConfig(group: string, key: string, type: string, value: string): var {
        const typeArgs = type === "bool" ? ["--type", "bool"] : []
        return ["kwriteconfig6", "--file", "kwinrc", "--group", group, "--key", key].concat(typeArgs, [value])
    }
    function effectsCall(method: string, effect: string): var {
        return ["dbus-send", "--session", "--type=method_call", "--dest=org.kde.KWin", "/Effects",
            "org.kde.kwin.Effects." + method, "string:" + effect]
    }

    // Commands still to run, one after another.
    property var steps: []
    property string pendingValue
    property string pendingEffect

    property bool writePending: false

    function apply(writeFiles: bool) {
        // A change while applying is applied when the current run finishes.
        if (runner.running || steps.length > 0) {
            writePending = writePending || writeFiles
            return
        }
        const on = reduceMotion
        const use = on ? jadro : genie
        const other = on ? genie : jadro
        pendingValue = wanted()
        pendingEffect = use
        // The effects read ReduceMotion when they load or reload, so it's always written first.
        let list = [
            writeConfig("Effect-org.jadroos.minimize", "ReduceMotion", "bool", on ? "true" : "false"),
            writeConfig("Effect-org.jadroos.missioncontrol", "ReduceMotion", "bool", on ? "true" : "false")
        ]
        if (writeFiles) {
            list = list.concat([
                writeConfig("Effect-magiclamp", "AnimationDuration", "number", String(genieDuration)),
                writeConfig("Plugins", genie + "Enabled", "bool", on ? "false" : "true"),
                writeConfig("Plugins", jadro + "Enabled", "bool", on ? "true" : "false")
            ])
        }
        steps = list.concat([
            effectsCall("unloadEffect", other),
            // Unloading and loading again makes KWin read the effect's config afresh.
            effectsCall("unloadEffect", use),
            effectsCall("loadEffect", use),
            // Mission Control (T2.5) cross-fades instead of moving windows.
            effectsCall("reconfigureEffect", missionControl)
        ])
        next()
    }
    function next() {
        if (steps.length === 0) {
            applied = pendingValue
            minimizeEffect = pendingEffect
            if (pendingValue !== wanted() || writePending) {
                const write = writePending
                writePending = false
                apply(write || pendingValue !== wanted())
            }
            return
        }
        runner.command = steps[0]
        steps = steps.slice(1)
        runner.running = true
    }

    Process {
        id: runner
        onExited: code => {
            if (code !== 0) {
                // Keep going: the config is written either way, and KWin reads it at startup.
                console.warn("compositor settings:", command.join(" "), "failed with", code)
            }
            // Not from inside this handler: a Process started while it's still reporting its
            // exit doesn't run (only the first step ran, seen in the nested session).
            Qt.callLater(settings.next)
        }
    }
}
