// Session adapter for a real JadroOS login. Same interface as MockSessionAdapter.qml.
//
// Log Out quits the shell: the session launcher runs KWin with --exit-with-session, so KWin
// ends with it and the display manager comes back (platform/session/README.md). Apps have
// already been asked to quit by SessionController.
// With useLogind, Sleep, Restart and Shut Down go to systemd-logind on the system bus
// (Suspend/Reboot/PowerOff with interactive=true, so PolicyKit decides and asks the user when
// it needs to), and Lock Screen asks logind to lock this session (loginctl lock-session), which
// KWin's screen locker handles. Without it those items say they aren't set up yet.
// No privileged helper is involved; the shell never runs anything as another user.
// The session launcher chooses the mode (JADRO_SESSION_CONTROL, see shell.qml).
import QtQuick
import Quickshell
import Quickshell.Io
import "sessioncommands.js" as Commands

Item {
    id: adapter

    visible: false

    property bool useLogind: false
    readonly property string name: useLogind ? "logind" : "exit"
    readonly property bool simulated: false
    readonly property string sessionId: Quickshell.env("XDG_SESSION_ID") ?? ""

    // logind's answers to CanSuspend, CanReboot, CanPowerOff ("" until known).
    property var answers: ({})

    readonly property var available: ({
        settings: false,
        sleep: useLogind && Commands.canIsAvailable(answers.sleep),
        restart: useLogind && Commands.canIsAvailable(answers.restart),
        shutdown: useLogind && Commands.canIsAvailable(answers.shutdown),
        lock: useLogind && sessionId.length > 0,
        logout: true
    })
    readonly property var reasons: {
        const r = { settings: qsTr("Not available yet") }
        for (const a of ["sleep", "restart", "shutdown", "lock"]) {
            if (!useLogind)
                r[a] = qsTr("Not set up yet")
            else if (a === "lock")
                r[a] = qsTr("No login session")
            else if (answers[a] === undefined || answers[a] === "")
                r[a] = qsTr("Checking…")
            else
                r[a] = qsTr("Not supported here")
        }
        return r
    }

    signal finished(string action, bool ok, string message)

    // Ask logind what this machine and user may do (read-only).
    property list<string> toQuery: []
    function refresh() {
        if (!useLogind || query.running)
            return
        toQuery = ["sleep", "restart", "shutdown"]
        nextQuery()
    }
    function nextQuery() {
        if (toQuery.length === 0)
            return
        query.action = toQuery[0]
        toQuery = toQuery.slice(1)
        query.command = Commands.queryCommand(query.action)
        query.running = true
    }
    Component.onCompleted: refresh()
    onUseLogindChanged: refresh()

    Process {
        id: query
        property string action
        stdout: StdioCollector {
            id: queryOut
        }
        onExited: code => {
            const answers = Object.assign({}, adapter.answers)
            answers[action] = code === 0 ? Commands.parseCan(queryOut.text) : "na"
            adapter.answers = answers
            Qt.callLater(adapter.nextQuery)
        }
    }

    property string running: ""
    function perform(action: string) {
        if (action === "logout") {
            finished(action, true, "")
            // Let the reply and the last frame go out first.
            Qt.callLater(Qt.quit)
            return
        }
        const command = available[action] === true ? Commands.actionCommand(action, sessionId) : null
        if (!command || runner.running) {
            finished(action, false, qsTr("This isn't available right now."))
            return
        }
        running = action
        runner.command = command
        runner.running = true
    }

    Process {
        id: runner
        stderr: StdioCollector {
            id: runnerErr
        }
        onExited: code => {
            const action = adapter.running
            adapter.running = ""
            adapter.finished(action, code === 0, code === 0 ? "" : Commands.failureMessage(runnerErr.text, code))
            // What's allowed can change (e.g. after authentication).
            adapter.refresh()
        }
    }
}
