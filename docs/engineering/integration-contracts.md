# Integration contract workflow
Status: initial design, not a running IPC service. First used in Phase 3 (T3.1). Contract changes always need cross-review ([workflow.md](workflow.md)). Prefer typed interfaces and versioned fixtures to tightly coupled source changes. Contract PR is merged before dependent backend/UI work; UI can use mock responses while backend is built. Codex writes contracts by default; Claude cross-reviews; owner approves.

## Spotlight search (Phase 3)
General search interface proposed org.jadroos.Search1 on session bus. Request: query string, generation unsigned integer, limit bounded 1..50. Response: same generation, ordered records with stable id, kind, title, subtitle, icon identifier and opaque action token. Errors: INVALID_QUERY, NOT_AVAILABLE, CANCELLED, STALE_GENERATION, INTERNAL. No shell string returned or executed. Token must be resolved and validated server-side against current app index. Exact interface signatures, introspection XML and fixtures are T3.1 deliverables and require review before integration; this prose is not frozen ABI.

Provider route: see protocols/agent-request.v1.schema.json and docs/design/spotlight.md. General never calls network. ChatGPT Instant official handoff only, no automatic fallback. Unavailable advanced native capability produces explicit unavailable or user-selected official UI path. Agent never trusts UI-supplied authorization fields. Result events include request ID, generation, status, optional text; no sensitive data in status log.

## Session control (system menu)
Owner of the UI: Claude (`desktop/shell`). Owner of the session: Codex (`platform/session`).

**The shell.** It decides how to end, suspend or restart the session through one switch, `JADRO_SESSION_CONTROL`, read once at start:
- `mock`: everything is simulated. This is the default when `XDG_SESSION_DESKTOP` isn't `JadroOS`.
- `exit`: Log Out only. This is the default in a JadroOS login.
- `logind`: Log Out, plus Sleep, Restart, Shut Down and Lock Screen.

Unknown values log a warning and use the default. Mock behaviour is labelled in the UI.

**What the shell does.**
1. Before Log Out, Restart and Shut Down, it asks every app window to close through KDE's task model, and waits up to 10 s. If an app is still open, it cancels and names the app.
2. It then requests the action:
   - **Log Out:** the shell process exits (`Qt.quit`).
   - **Sleep, Restart, Shut Down:** it calls `busctl --system call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager Suspend|Reboot|PowerOff b true`. The interactive flag lets PolicyKit authorise or prompt.
   - **Lock Screen:** it runs `loginctl lock-session $XDG_SESSION_ID`.
3. It reads availability from `CanSuspend`, `CanReboot` and `CanPowerOff`. `yes` and `challenge` are available; anything else disables the item with a reason.

No privileged helper, no `sudo`, and no PolicyKit bypass. While a request runs, the shell's dialog is hidden, so a PolicyKit prompt can take the keyboard.

**What the session must provide.** For `exit`:
- KWin started with `--exit-with-session` around the shell, so that the shell's exit ends KWin and the launcher's cleanup runs. The display manager then returns.
- The launcher must not restart the shell.

For `logind`, additionally:
- A PolicyKit agent in the session (already started: `plasma-polkit-agent.service`).
- `XDG_SESSION_ID` in the shell's environment.
- A screen locker that handles logind's Lock signal. KWin's built-in locker does this unless KWin runs with `--no-lockscreen`; the lock screen's look is T4.3.
- `busctl` and `loginctl` (systemd).

**Validation before enabling `logind`** (Codex, in the dev VM, with the owner for anything that powers off or needs a password):
- In a real login, confirm that Log Out returns to the display manager with Plasma still starting.
- Confirm that Lock Screen locks and unlocks with the user's password.
- Confirm that Sleep and Restart work, and that a PolicyKit denial reaches the shell as a failure notice.
- Then enable `logind` by default in the launcher.

Until then, the default is `exit`. An owner test profile can set
`[JadroOS] SessionControl=logind`. The launcher verifies the inherited logind
session, service availability and PolicyKit agent before exposing the actions.
Automated tests use `mock` and nested `exit`.

## Shared fixtures and compatibility
Author defines types, validation, error paths, max sizes, ownership, caller identity and cancellation. Both agents agree on example success/error/cancel/stale fixtures and contract tests. UI handles empty and failure states; backend rejects invalid input and old generation. Add fields compatibly; breaking change increments protocol version and migration plan. Mock behavior clearly labeled in UI and tests.

## Integration handoff
Backend PR includes interface spec, runnable test harness, invocation instructions and sample results. UI PR includes mock adapter, component tests and screenshot evidence. Integration ticket switches mock to real adapter in dedicated branch; validate on Arch Wayland session with real and failure cases. Run both suites and trace request IDs across UI/service, no tokens in logs.
