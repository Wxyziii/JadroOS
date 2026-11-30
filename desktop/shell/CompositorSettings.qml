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
// Mission Control cross-fades instead of moving windows with Reduce motion: its setting is
// written and the effect reloaded every time, whether or not the shell manages the minimize
// effect.
// kwriteconfig6 (KConfig, which KWin needs) and dbus-send (D-Bus) are session dependencies.
import QtQuick
import Quickshell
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
    // The production launcher leaves explicit KWin selections under the user's control.
    // The development launcher uses its own managed defaults.
    readonly property bool manageMinimize: Quickshell.env("JADRO_MANAGE_MINIMIZE_EFFECT") !== "false"

    property bool ready: false
    onReduceMotionChanged: {
        if (ready)
            apply(true)
    }
    Component.onCompleted: {
        ready = true
        apply(false)
    }

    function wanted(): string {
        return reduceMotion ? "true" : "false"
    }
    function writeConfig(group: string, key: string, value: bool): var {
        return ["kwriteconfig6", "--file", "kwinrc", "--group", group, "--key", key,
            "--type", "bool", String(value)]
    }
    function effectsCall(method: string, effect: string): var {
        return ["dbus-send", "--session", "--print-reply", "--dest=org.kde.KWin", "/Effects",
            "org.kde.kwin.Effects." + method, "string:" + effect]
    }

    // Commands still to run, one after another.
    property var steps: []
    property string pendingValue
    property string pendingEffect

    property bool applying: false
    property bool writePending: false

    function apply(writeFiles: bool) {
        // A change while applying is applied when the current run finishes.
        if (applying) {
            writePending = writePending || writeFiles
            return
        }
        applying = true
        const on = reduceMotion
        pendingValue = wanted()
        // Mission Control (T2.5): its setting, then a reload so it reads it.
        let list = [writeConfig("Effect-org.jadroos.missioncontrol", "ReduceMotion", on)]
        let calls = [effectsCall("reconfigureEffect", missionControl)]
        if (manageMinimize) {
            const use = on ? jadro : genie
            const other = on ? genie : jadro
            pendingEffect = use
            // The effect reads ReduceMotion when it loads, so that one is written first.
            list.push(writeConfig("Effect-org.jadroos.minimize", "ReduceMotion", on))
            if (writeFiles) {
                list.push(writeConfig("Plugins", other + "Enabled", false))
                list.push(writeConfig("Plugins", use + "Enabled", true))
            }
            calls = [
                effectsCall("unloadEffect", "squash"),
                effectsCall("unloadEffect", other),
                // Unloading and loading again makes KWin read the effect's config afresh.
                effectsCall("unloadEffect", use),
                effectsCall("loadEffect", use)
            ].concat(calls)
        }
        steps = list.concat(calls)
        next()
    }
    function next() {
        if (steps.length === 0) {
            applying = false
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
