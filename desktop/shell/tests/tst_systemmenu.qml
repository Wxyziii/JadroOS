import QtQuick
import QtTest
import ".."
import "../sessioncommands.js" as Commands

Item {
    SystemMenuModel {
        id: model
        userName: "ada"
        available: ({ settings: false, sleep: true, restart: true, shutdown: false, lock: true, logout: true })
        reasons: ({ settings: "Not available yet", shutdown: "Not set up yet" })
    }

    TestCase {
        name: "SystemMenu"

        function init() {
            model.busy = false
            model.simulated = false
            model.userName = "ada"
        }
        function item(action: string): var {
            return model.items.find(i => i.action === action)
        }

        function test_itemsInOrder() {
            compare(model.items.map(i => i.action), ["about", "settings", "sleep", "restart", "shutdown", "lock", "logout"])
            compare(item("about").text, "About JadroOS")
            compare(item("restart").text, "Restart…", "confirmed actions end with an ellipsis")
            compare(item("shutdown").text, "Shut Down…")
            compare(item("logout").text, "Log Out ada…")
            compare(item("sleep").text, "Sleep")
            compare(item("lock").text, "Lock Screen")
            for (const a of ["settings", "sleep", "lock"])
                verify(item(a).separatorBefore, a + " starts a group")
        }

        function test_unavailableItemsSayWhy() {
            verify(!item("settings").enabled)
            compare(item("settings").detail, "Not available yet")
            verify(!item("shutdown").enabled)
            compare(item("shutdown").detail, "Not set up yet")
            verify(item("restart").enabled)
            compare(item("restart").detail, "")
            model.available = { sleep: false }
            compare(item("sleep").detail, "Unavailable", "a default reason")
            model.available = { settings: false, sleep: true, restart: true, shutdown: false, lock: true, logout: true }
        }

        function test_busyDisablesSessionItems() {
            model.busy = true
            for (const a of ["sleep", "restart", "lock", "logout"])
                verify(!item(a).enabled, a)
            verify(item("about").enabled, "About still works")
        }

        function test_simulatedSaysSo() {
            model.simulated = true
            const last = model.items[model.items.length - 1]
            compare(last.action, "simulated")
            verify(!last.enabled)
            verify(last.text.indexOf("simulated") >= 0)
        }

        function test_noUserName() {
            model.userName = ""
            compare(item("logout").text, "Log Out…")
        }

        function test_commands() {
            compare(Commands.queryCommand("sleep").slice(-1)[0], "CanSuspend")
            compare(Commands.queryCommand("logout"), null)
            compare(Commands.actionCommand("shutdown", "3").slice(-3), ["PowerOff", "b", "true"])
            compare(Commands.actionCommand("restart", "3").slice(-3), ["Reboot", "b", "true"])
            compare(Commands.actionCommand("sleep", "3").slice(-3), ["Suspend", "b", "true"])
            verify(Commands.actionCommand("sleep", "3").indexOf("--system") >= 0)
            compare(Commands.actionCommand("lock", "c2"), ["loginctl", "lock-session", "c2"])
            compare(Commands.actionCommand("lock", ""), null, "no session id: nothing to lock")
            compare(Commands.actionCommand("logout", "3"), null, "logout isn't a command")
            compare(Commands.parseCan('s "yes"\n'), "yes")
            compare(Commands.parseCan('s "challenge"'), "challenge")
            compare(Commands.parseCan("garbage"), "")
            verify(Commands.canIsAvailable("yes") && Commands.canIsAvailable("challenge"))
            verify(!Commands.canIsAvailable("na") && !Commands.canIsAvailable("no") && !Commands.canIsAvailable(""))
            verify(Commands.failureMessage("Call failed: Interactive authentication required.", 1).indexOf("allowed") >= 0)
            compare(Commands.failureMessage("Something odd\nmore", 1), "Something odd")
            verify(Commands.failureMessage("", 4).indexOf("4") >= 0)
        }
    }
}
