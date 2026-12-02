// Items of the system menu (the JadroOS mark at the left of the menu bar).
// Plain Qt Quick (no Quickshell types) so it can be unit-tested; TopBar.qml shows it.
//
// Availability comes from the session adapter (see SessionController.qml): an item the
// adapter can't do is disabled and says why. While a session action is in progress the
// session items are disabled, so they can't be requested twice.
import QtQuick

QtObject {
    id: model

    // Shown in "Log Out <name>…" (empty: "Log Out…").
    property string userName: ""
    // From the adapter: { action: bool } and { action: "why it's unavailable" }.
    property var available: ({})
    property var reasons: ({})
    // The adapter only simulates (development and tests): said once at the bottom.
    property bool simulated: false
    // A session action is in progress (SessionController.busy).
    property bool busy: false

    readonly property list<string> sessionActions: ["sleep", "restart", "shutdown", "lock", "logout"]

    function canDo(action: string): bool {
        if (sessionActions.indexOf(action) >= 0 && busy)
            return false
        return available[action] === true
    }
    function detail(action: string): string {
        if (available[action] === true)
            return ""
        return reasons[action] ?? qsTr("Unavailable")
    }
    function entry(action: string, text: string, separatorBefore: bool): var {
        return { action: action, text: text, enabled: canDo(action), separatorBefore: separatorBefore,
                 detail: detail(action) }
    }

    // Menu entries: { action, text, enabled, separatorBefore, detail }
    readonly property var items: {
        const list = [
            { action: "about", text: qsTr("About JadroOS"), enabled: true, separatorBefore: false, detail: "" },
            entry("settings", qsTr("System Settings…"), true),
            entry("sleep", qsTr("Sleep"), true),
            entry("restart", qsTr("Restart…"), false),
            entry("shutdown", qsTr("Shut Down…"), false),
            entry("lock", qsTr("Lock Screen"), true),
            entry("logout", userName.length > 0 ? qsTr("Log Out %1…").arg(userName) : qsTr("Log Out…"), false)
        ]
        if (simulated)
            list.push({ action: "simulated", text: qsTr("Session actions are simulated"), enabled: false,
                        separatorBefore: true, detail: "" })
        return list
    }
}
