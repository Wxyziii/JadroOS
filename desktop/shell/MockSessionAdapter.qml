// Session adapter that only simulates: nothing sleeps, restarts, shuts down, locks or logs out.
// Used in development (tools/dev-nested.sh), nested tests and unit tests, and wherever the real
// session integration isn't there yet. The UI says that actions are simulated.
//
// Adapter interface (shared with SystemSessionAdapter.qml):
//   name, simulated, available { action: bool }, reasons { action: string },
//   perform(action), signal finished(action, ok, message).
import QtQuick

Item {
    id: adapter

    visible: false

    readonly property string name: "mock"
    readonly property bool simulated: true
    property var available: ({ settings: false, sleep: true, restart: true, shutdown: true, lock: true, logout: true })
    property var reasons: ({ settings: qsTr("Not available yet") })

    // Actions that fail, for testing failure states, and the message they fail with.
    property list<string> failing: []
    property string failureMessage: qsTr("The request was refused (simulated).")
    // How long a request takes.
    property int delay: 300
    // Every request, in order (for tests and IPC).
    property list<string> requests: []

    signal finished(string action, bool ok, string message)

    property string pending: ""
    function perform(action: string) {
        requests = requests.concat([action])
        pending = action
        timer.restart()
    }

    Timer {
        id: timer
        interval: adapter.delay
        onTriggered: {
            const action = adapter.pending
            const fails = adapter.failing.indexOf(action) >= 0
            adapter.finished(action, !fails, fails ? adapter.failureMessage : "")
        }
    }
}
