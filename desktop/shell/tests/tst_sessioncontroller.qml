import QtQuick
import QtTest
import ".."

Item {
    id: root

    MockSessionAdapter {
        id: mock
        delay: 10
    }

    // Stands in for FocusedApp: apps that quit after some polls, or never.
    QtObject {
        id: fakeApps
        property list<string> open: []
        property int closeCalls: 0
        // Polls until the apps are gone; -1: they never quit.
        property int quitAfter: 2
        property int polls: 0
        function closeApps(): int {
            closeCalls++
            return open.length
        }
        function openApps(): list<string> {
            if (closeCalls > 0 && quitAfter >= 0 && ++polls >= quitAfter)
                open = []
            return open
        }
    }

    // A real (non-simulated) adapter that accepts everything.
    QtObject {
        id: realish
        readonly property string name: "fake"
        readonly property bool simulated: false
        property var available: ({ sleep: true, restart: true, shutdown: true, lock: true, logout: true })
        property list<string> requests: []
        signal finished(string action, bool ok, string message)
        function perform(action: string) {
            requests = requests.concat([action])
            finished(action, true, "")
        }
    }

    SessionController {
        id: controller
        adapter: mock
        apps: fakeApps
        pollInterval: 10
        quitTimeout: 300
        cooldown: 100
    }

    TestCase {
        name: "SessionController"
        when: windowShown

        function init() {
            controller.cancel()
            controller.adapter = mock
            controller.apps = fakeApps
            controller.quitTimeout = 300
            mock.failing = []
            mock.requests = []
            mock.available = { settings: false, sleep: true, restart: true, shutdown: true, lock: true, logout: true }
            realish.requests = []
            fakeApps.open = ["Notes", "Mail"]
            fakeApps.closeCalls = 0
            fakeApps.quitAfter = 2
            fakeApps.polls = 0
            tryVerify(() => !controller.busy, 1000, "previous test left it busy")
        }

        function test_unknownAndUnavailable() {
            compare(controller.request("format"), "unknown")
            mock.available = { sleep: false }
            compare(controller.request("sleep"), "unavailable")
            compare(controller.phase, "idle")
            compare(mock.requests.length, 0)
        }

        function test_sleepRunsAtOnceWithoutAsking() {
            compare(controller.request("sleep"), "started")
            verify(!controller.dialogVisible, "no confirmation for Sleep")
            compare(fakeApps.closeCalls, 0, "apps aren't asked to quit for Sleep")
            tryCompare(controller, "phase", "simulated")
            compare(mock.requests, ["sleep"])
            verify(controller.dialogVisible, "the simulation is reported")
            verify(controller.dialogTitle.indexOf("simulated") >= 0, controller.dialogTitle)
            verify(controller.confirm())
            compare(controller.phase, "idle")
            verify(controller.busy, "cooldown after dismissing")
            compare(controller.request("sleep"), "busy")
            tryVerify(() => !controller.busy, 1000)
        }

        function test_destructiveActionsAreConfirmed() {
            for (const action of ["restart", "shutdown", "logout"]) {
                compare(controller.request(action), "confirming", action)
                verify(controller.dialogVisible)
                compare(controller.cancelText, "Cancel")
                verify(controller.confirmText.length > 0)
                verify(controller.dialogTitle.indexOf("Are you sure") === 0, controller.dialogTitle)
                verify(controller.cancel())
                compare(controller.phase, "idle")
                tryVerify(() => !controller.busy, 1000)
            }
            compare(mock.requests.length, 0, "cancelled: nothing requested")
            compare(fakeApps.closeCalls, 0, "cancelled: no app asked to quit")
        }

        function test_confirmQuitsAppsThenRequests() {
            controller.request("shutdown")
            compare(controller.confirmText, "Shut Down")
            verify(controller.confirm())
            compare(controller.phase, "closingApps")
            verify(!controller.dialogVisible, "apps may ask to save: the dialog is out of the way")
            compare(fakeApps.closeCalls, 1)
            compare(mock.requests.length, 0, "no request before the apps have quit")
            tryCompare(controller, "phase", "simulated")
            compare(mock.requests, ["shutdown"])
            verify(controller.message.indexOf("didn't shut down") >= 0, controller.message)
        }

        function test_appThatDoesNotQuitCancels() {
            fakeApps.quitAfter = -1
            fakeApps.open = ["Notes"]
            controller.request("logout")
            controller.confirm()
            tryCompare(controller, "phase", "failed", 2000)
            compare(mock.requests.length, 0, "never requested")
            compare(controller.dialogTitle, "Couldn't log out")
            verify(controller.message.indexOf("“Notes”") >= 0, controller.message)
            compare(controller.cancelText, "", "a notice has one button")
            fakeApps.open = ["Notes", "Mail", "Files"]
            controller.confirm()
            tryVerify(() => !controller.busy, 1000)
            controller.request("logout")
            controller.confirm()
            tryCompare(controller, "phase", "failed", 2000)
            verify(controller.message.indexOf("“Notes” and 2 other apps") >= 0, controller.message)
            controller.confirm()
        }

        function test_cancelWhileAppsQuit() {
            fakeApps.quitAfter = -1
            controller.request("restart")
            controller.confirm()
            compare(controller.phase, "closingApps")
            verify(controller.cancel())
            compare(controller.phase, "idle")
            wait(400)
            compare(controller.phase, "idle", "the deadline doesn't fire after cancelling")
            compare(mock.requests.length, 0)
        }

        function test_repeatedRequestsAreRefused() {
            compare(controller.request("restart"), "confirming")
            compare(controller.request("restart"), "busy")
            compare(controller.request("shutdown"), "busy")
            compare(controller.action, "restart", "the first request stands")
            verify(controller.confirm())
            verify(!controller.confirm(), "a second confirm does nothing")
            tryCompare(controller, "phase", "simulated")
            compare(mock.requests, ["restart"], "requested exactly once")
            controller.confirm()
        }

        function test_failureIsReported() {
            mock.failing = ["shutdown", "sleep"]
            controller.request("shutdown")
            controller.confirm()
            tryCompare(controller, "phase", "failed")
            compare(controller.dialogTitle, "Couldn't shut down")
            compare(controller.message, mock.failureMessage)
            compare(controller.confirmText, "OK")
            verify(controller.cancel(), "Escape dismisses a notice too")
            tryVerify(() => !controller.busy, 1000)
            controller.request("sleep")
            tryCompare(controller, "phase", "failed")
            compare(controller.dialogTitle, "Couldn't go to sleep")
            controller.confirm()
        }

        function test_realAdapter() {
            controller.adapter = realish
            controller.apps = null
            compare(controller.request("lock"), "started")
            compare(controller.phase, "idle", "Lock returns at once")
            verify(controller.busy, "with a cooldown")
            tryVerify(() => !controller.busy, 1000)
            compare(controller.request("restart"), "confirming")
            controller.confirm()
            compare(controller.phase, "done", "the system is going down")
            verify(!controller.dialogVisible)
            verify(controller.busy)
            compare(controller.request("logout"), "busy")
            compare(realish.requests, ["lock", "restart"])
            // Not cancellable once accepted.
            verify(!controller.cancel())
            compare(controller.phase, "done")
            controller.phase = "idle"
        }
    }
}
