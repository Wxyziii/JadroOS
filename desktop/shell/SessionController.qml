// What happens after a session item in the system menu is chosen: confirmation, asking apps to
// quit, the request to the session adapter, and what the user is told when it fails.
// Plain Qt Quick (no Quickshell types) so it can be unit-tested with MockSessionAdapter.
//
// Phases:
//   idle         nothing in progress
//   confirming   Restart, Shut Down or Log Out wait for the user to confirm (dialog shown)
//   closingApps  apps are asked to quit first, so they can save; if one is still open after
//                quitTimeout the action is cancelled and the user is told which one
//   requesting   the adapter is working (a PolicyKit prompt may be up: no dialog of ours)
//   done         the request was accepted; the system is going down (back to idle after a while
//                in case it never does)
//   simulated    the adapter only simulates: a dialog says what would have happened
//   failed       the request failed or was cancelled by an app: a dialog says why
// While busy, requests are refused (repeated clicks, IPC and shortcuts can't stack up), and after
// Sleep or Lock a short cooldown keeps the wake-up click from sleeping again.
import QtQuick

Item {
    id: controller

    visible: false

    // The session adapter (MockSessionAdapter or SystemSessionAdapter).
    property var adapter: null
    // Asks apps to quit and reports what's still open: closeApps() -> int, openApps() -> [name].
    // Null: nothing to close (tests).
    property var apps: null

    property int quitTimeout: 10000
    property int pollInterval: 200
    property int cooldown: 1500
    property int doneTimeout: 60000

    property string phase: "idle"
    property string action: ""
    // Why it failed (failed), or what was simulated (simulated).
    property string message: ""

    readonly property list<string> actions: ["sleep", "restart", "shutdown", "lock", "logout"]
    // Destructive: confirmed first, and apps are asked to quit before the request.
    readonly property list<string> confirmedActions: ["restart", "shutdown", "logout"]

    readonly property bool busy: phase !== "idle" || cooldownTimer.running
    readonly property bool dialogVisible: phase === "confirming" || phase === "simulated" || phase === "failed"

    // Texts for the dialog in the current state.
    readonly property string dialogTitle: {
        if (phase === "failed")
            return failedTitle(action)
        if (phase === "simulated")
            return qsTr("%1 simulated").arg(actionName(action))
        if (action === "restart")
            return qsTr("Are you sure you want to restart your computer now?")
        if (action === "shutdown")
            return qsTr("Are you sure you want to shut down your computer now?")
        if (action === "logout")
            return qsTr("Are you sure you want to quit all apps and log out now?")
        return ""
    }
    readonly property string dialogMessage: {
        if (phase === "failed" || phase === "simulated")
            return message
        return qsTr("Open apps will be asked to quit first, so you can save your work.")
    }
    readonly property string confirmText: phase === "confirming" ? actionName(action) : qsTr("OK")
    // Empty: the dialog has one button (OK), which dismisses it.
    readonly property string cancelText: phase === "confirming" ? qsTr("Cancel") : ""

    function actionName(a: string): string {
        switch (a) {
        case "sleep": return qsTr("Sleep")
        case "restart": return qsTr("Restart")
        case "shutdown": return qsTr("Shut Down")
        case "lock": return qsTr("Lock Screen")
        case "logout": return qsTr("Log Out")
        }
        return a
    }
    function failedTitle(a: string): string {
        switch (a) {
        case "sleep": return qsTr("Couldn't go to sleep")
        case "restart": return qsTr("Couldn't restart")
        case "shutdown": return qsTr("Couldn't shut down")
        case "lock": return qsTr("Couldn't lock the screen")
        case "logout": return qsTr("Couldn't log out")
        }
        return qsTr("Something went wrong")
    }

    // Returns what happened: "confirming", "started", "busy", "unavailable" or "unknown".
    function request(a: string): string {
        if (actions.indexOf(a) < 0)
            return "unknown"
        if (busy)
            return "busy"
        if (!adapter || adapter.available[a] !== true)
            return "unavailable"
        action = a
        message = ""
        if (confirmedActions.indexOf(a) >= 0) {
            phase = "confirming"
            return "confirming"
        }
        perform()
        return "started"
    }
    // The dialog's main button: confirms, or dismisses a failure or simulation notice.
    function confirm(): bool {
        if (phase === "confirming") {
            closeApps()
            return true
        }
        if (phase === "failed" || phase === "simulated") {
            finish()
            return true
        }
        return false
    }
    // Cancel (Escape): before confirming, or while apps are being asked to quit.
    function cancel(): bool {
        if (phase === "confirming" || phase === "failed" || phase === "simulated") {
            finish()
            return true
        }
        if (phase === "closingApps") {
            pollTimer.stop()
            deadline.stop()
            finish()
            return true
        }
        return false
    }

    function finish() {
        phase = "idle"
        cooldownTimer.restart()
    }
    function fail(text: string) {
        message = text
        phase = "failed"
    }

    function closeApps() {
        if (!apps) {
            perform()
            return
        }
        phase = "closingApps"
        apps.closeApps()
        deadline.restart()
        pollTimer.restart()
    }
    function checkApps() {
        if (phase !== "closingApps")
            return
        if (apps.openApps().length === 0) {
            pollTimer.stop()
            deadline.stop()
            perform()
        }
    }
    function appsDidNotQuit() {
        if (phase !== "closingApps")
            return
        pollTimer.stop()
        const names = apps.openApps()
        if (names.length === 0) {
            perform()
            return
        }
        const list = names.length === 1 ? qsTr("“%1”").arg(names[0])
                                         : qsTr("“%1” and %2 other apps").arg(names[0]).arg(names.length - 1)
        fail(qsTr("%1 was cancelled because %2 didn't quit. Save your work there, then try again.")
             .arg(actionName(action)).arg(list))
    }

    function perform() {
        phase = "requesting"
        adapter.perform(action)
    }

    Connections {
        target: controller.adapter
        ignoreUnknownSignals: true
        function onFinished(a: string, ok: bool, text: string) {
            if (controller.phase !== "requesting" || a !== controller.action)
                return
            if (!ok) {
                controller.fail(text.length > 0 ? text : qsTr("The system didn't accept the request."))
            } else if (controller.adapter.simulated) {
                controller.message = controller.simulatedMessage(a)
                controller.phase = "simulated"
            } else if (a === "sleep" || a === "lock") {
                controller.finish()
            } else {
                controller.phase = "done"
                doneTimer.restart()
            }
        }
    }
    function simulatedMessage(a: string): string {
        switch (a) {
        case "sleep": return qsTr("This session only simulates session actions, so the computer didn't go to sleep.")
        case "lock": return qsTr("This session only simulates session actions, so the screen wasn't locked.")
        case "restart": return qsTr("This session only simulates session actions. Apps were asked to quit, but the computer didn't restart.")
        case "shutdown": return qsTr("This session only simulates session actions. Apps were asked to quit, but the computer didn't shut down.")
        case "logout": return qsTr("This session only simulates session actions. Apps were asked to quit, but you're still logged in.")
        }
        return ""
    }

    Timer {
        id: pollTimer
        interval: controller.pollInterval
        repeat: true
        onTriggered: controller.checkApps()
    }
    Timer {
        id: deadline
        interval: controller.quitTimeout
        onTriggered: controller.appsDidNotQuit()
    }
    Timer {
        id: cooldownTimer
        interval: controller.cooldown
    }
    Timer {
        id: doneTimer
        interval: controller.doneTimeout
        onTriggered: {
            if (controller.phase === "done")
                controller.finish()
        }
    }
}
