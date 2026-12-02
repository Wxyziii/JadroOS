// Shell settings that KWin's minimize animation (T2.4) and Mission Control (T2.5) follow.
//
// Window motion (minimize, restore, open, close) is JadroOS's own effect (org.jadroos.minimize),
// which fades in place with Reduce motion. The shell loads it over D-Bus and unloads KWin's Magic
// Lamp and Squash (loading reads its config afresh). When the setting changes it's also
// written to kwinrc (the shell and KWin share XDG_CONFIG_HOME), so it holds when KWin restarts.
// At startup the shell only switches over D-Bus: KWin saves kwinrc while it starts, and writes
// made at the same moment were lost (seen in the nested session). The session defaults hold
// the normal case; the shell switches again on every start.
// Mission Control cross-fades instead of moving windows with Reduce motion: its setting is
// written and the effect reloaded every time, whether or not the shell manages the minimize
// effect.
// KWin's own animations (the Alt+Tab fade, the edge-drag preview, window open/close) follow
// KDE's animation speed, not an effect setting, so Reduce motion also sets that speed to
// instant (kdeglobals [KDE] AnimationDurationFactor=0, which KWin and Kirigami watch). The
// speed it replaced is kept in kwinrc [JadroOS] SavedAnimationDurationFactor and put back when
// Reduce motion goes off, unless something else changed the speed meanwhile. This happens only
// when the setting changes; the speed itself persists.
// kwriteconfig6/kreadconfig6 (KConfig, which KWin needs), dbus-send (D-Bus) are
// session dependencies.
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

    readonly property list<string> others: ["magiclamp", "squash"]
    readonly property string jadro: "org.jadroos.minimize"
    readonly property string missionControl: "org.jadroos.missioncontrol"
    // The production launcher leaves explicit KWin selections under the user's control.
    // The development launcher uses its own managed defaults.
    readonly property bool manageMinimize: Quickshell.env("JADRO_MANAGE_MINIMIZE_EFFECT") !== "false"

    // KWin's blur runs, so surfaces can be glass. The session's defaults leave blur off, so the
    // shell loads it at every start; it asks KWin whether that worked.
    property bool blurLoaded: false
    // Reduce transparency turns the effect itself off, so title bars (drawn inside KWin, which
    // ask whether blur runs when KWin is reconfigured) and the shell always agree.
    property bool glass: true
    onGlassChanged: {
        if (ready)
            switchBlur()
    }
    function switchBlur() {
        // A change while switching is applied when the current run finishes.
        if (blurLoader.running)
            return
        blurLoader.wanted = glass
        blurLoader.running = true
    }
    Process {
        id: blurLoader
        property bool wanted: true
        command: ["sh", "-c", "c='dbus-send --session --print-reply --dest=org.kde.KWin'; e=org.kde.kwin.Effects; "
            + "$c /Effects $e." + (wanted ? "loadEffect" : "unloadEffect") + " string:blur >/dev/null; "
            + "$c /Effects $e.isEffectLoaded string:blur; $c /KWin org.kde.KWin.reconfigure >/dev/null"]
        onExited: {
            if (wanted !== settings.glass)
                Qt.callLater(settings.switchBlur)
        }
        stdout: StdioCollector {
            onStreamFinished: settings.blurLoaded = text.includes("boolean true")
        }
    }

    property bool ready: false
    onReduceMotionChanged: {
        if (ready)
            apply(true)
    }
    Component.onCompleted: {
        ready = true
        switchBlur()
        apply(false)
    }

    function wanted(): string {
        return reduceMotion ? "true" : "false"
    }
    function writeConfig(group: string, key: string, value: bool): var {
        return ["kwriteconfig6", "--file", "kwinrc", "--group", group, "--key", key,
            "--type", "bool", String(value)]
    }
    // A shell command (sh -c) that sets KDE's animation speed for Reduce motion on or off.
    function speedCommand(on: bool): var {
        const read = "kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --default 1"
        const factor = "kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor --notify"
        const saved = "kwriteconfig6 --file kwinrc --group JadroOS --key SavedAnimationDurationFactor"
        const script = on
            ? `f=$(${read}); [ "$f" = 0 ] || ${saved} "$f"; ${factor} 0`
            : `s=$(kreadconfig6 --file kwinrc --group JadroOS --key SavedAnimationDurationFactor); `
              + `if [ "$(${read})" = 0 ]; then ${factor} --delete ""; `
              + `[ -z "$s" ] || [ "$(${read})" = "$s" ] || ${factor} "$s"; fi; ${saved} --delete ""`
        return ["sh", "-c", script]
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
        if (writeFiles)
            list.push(speedCommand(on))
        let calls = [effectsCall("reconfigureEffect", missionControl)]
        if (manageMinimize) {
            pendingEffect = jadro
            // The effect reads ReduceMotion when it loads, so that one is written first.
            list.push(writeConfig("Effect-org.jadroos.minimize", "ReduceMotion", on))
            if (writeFiles) {
                for (const other of others)
                    list.push(writeConfig("Plugins", other + "Enabled", false))
                list.push(writeConfig("Plugins", jadro + "Enabled", true))
            }
            // Unloading and loading again makes KWin read the effect's config afresh.
            calls = others.concat([jadro]).map(e => effectsCall("unloadEffect", e))
                .concat([effectsCall("loadEffect", jadro)], calls)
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
