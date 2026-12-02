// Commands the system session adapter runs, and how their output is read. Pure functions, so
// unit tests can check them without running anything. Every command is an argument list (no
// shell); the session id is the only value from outside, passed as one argument.
.pragma library

const login1 = ["busctl", "--system", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
    "org.freedesktop.login1.Manager"]

// logind's Can* answer per action (read-only queries).
const queries = { sleep: "CanSuspend", restart: "CanReboot", shutdown: "CanPowerOff" }
// logind's methods; "interactive" true lets PolicyKit ask the user when needed.
const methods = { sleep: "Suspend", restart: "Reboot", shutdown: "PowerOff" }

function queryCommand(action) {
    return queries[action] ? login1.concat([queries[action]]) : null
}

// busctl prints e.g. `s "yes"`. yes and challenge (PolicyKit will ask) are available.
function parseCan(output) {
    const m = /^s\s+"([a-z-]+)"/.exec(String(output).trim())
    return m ? m[1] : ""
}
function canIsAvailable(answer) {
    return answer === "yes" || answer === "challenge"
}

// The command for an action, or null when it isn't a command (logout ends the shell instead).
function actionCommand(action, sessionId) {
    if (methods[action])
        return login1.concat([methods[action], "b", "true"])
    if (action === "lock")
        return sessionId ? ["loginctl", "lock-session", String(sessionId)] : null
    return null
}

// A short, readable reason from a failed command's error output.
function failureMessage(stderr, code) {
    const text = String(stderr || "").trim()
    if (/Interactive authentication required|Access denied|not authorized|Permission denied/i.test(text))
        return qsTr("You aren't allowed to do this, or authentication was cancelled.")
    if (/inhibit/i.test(text))
        return qsTr("An app or service is preventing it right now.")
    const firstLine = text.split("\n")[0]
    if (firstLine.length > 0)
        return firstLine.length > 160 ? firstLine.slice(0, 157) + "…" : firstLine
    return qsTr("The system reported an error (%1).").arg(code)
}
