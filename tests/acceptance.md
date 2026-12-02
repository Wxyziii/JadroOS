# Acceptance checklists by phase

Manual checks that back each phase's exit gate in the [roadmap](../docs/planning/roadmap.md). Tick an item only with recorded evidence (commit, date, environment, screenshot or log).

## Phase 0: Foundation
- [ ] Repo check, CMake build and `cargo test` pass in CI
- [ ] `tools/dev-nested.sh` starts KWin in a window with the shell skeleton; screenshot taken with `tools/screenshot-nested.sh`
- [ ] T0.5 spike result recorded in ADR-0005

## Phase 1: Desktop core
- [x] JadroOS starts from the display manager in the dev VM and Plasma starts afterward.
- [x] Menu bar shows the focused app and clock, with working About, Hide and Quit.
- [x] Dock launches pinned apps, shows running dots and focuses running apps.
- [x] Standard server-decorated windows have working traffic lights in light and dark.
- [x] Menu bar and Dock show keyboard focus and respect reduced motion.

On 2026-12-02 the owner confirmed the updated production desktop at
`2373e02` worked with the new window animations. Plasma Login Manager
started JadroOS session 6 at 09:21:39 UTC. The launcher reached readiness at
09:21:40 and exited with status 0 at 09:22:11. The journal records JadroOS
service cleanup and a fresh Plasma Wayland login at 09:22:17. The menu bar,
Dock, decoration, focus and reduced-motion checks also have nested test
evidence in PRs #38, #43, #46 and #47.

### Session controls (issue #45)

- [x] Nested Log Out, application close refusal, and simulated action denial.
- [x] Logind capability queries and the guarded fallback to Log Out.
- [ ] Confirm that the observed real logout was initiated by the graphical menu and compare Plasma config using a same-run baseline.
- [ ] Owner verifies real lock/unlock with a password and interactive PolicyKit denial or cancellation.
- [ ] Owner-approved real Sleep, Restart and Shut Down.

No installed JadroOS Quickshell or session data directory remained. Logind
still listed session 6 as closing with only the PAM-started KDE Wallet
process. Plasma ran in active session 8. The available checksum baseline
predates the current deployment so it cannot establish byte-identical
fallback settings. The deployment receipt verified managed runtime files,
the launcher link, and the per-user decoration against `2373e02`.
The JadroOS KDE PolicyKit agent reached “Listener online”. Its host-portal
registration logged an error, and the agent stopped when KWin's Wayland
connection closed. Leave interactive PolicyKit validation open.
Real power actions were not executed.

## Phase 2: Window management
- [ ] Alt+Tab: individual windows in MRU order, Shift reverses, Escape cancels and restores focus, no key-grab leaks (UX-02)
- [ ] Snapping by edge drag, keyboard, and the green-button layout popup
- [ ] Minimize-to-Dock animation; Mission Control by keyboard and touchpad; windows dragged between workspaces

### Window-management regression checks (T2.6)

Use a fresh JadroOS profile in the Arch Wayland dev VM. Use two windows
from one app and a third window from another app. Record the commit, window
titles, output layout/scale, and actual result for each check. Keep checks
pending if their feature has not landed.

| Check | Steps and expected result | Evidence |
|---|---|---|
| Workspace defaults | Start JadroOS and open Mission Control with Ctrl+Up. Verify four workspaces in one row. Press Ctrl+F1 through Ctrl+F4 and confirm each workspace is selected. | Screenshot of Overview and shortcut or workspace-state log |
| Move a window | Focus a window on workspace 1, use Ctrl+Shift+F3, and switch to workspace 3 with Ctrl+F3. The window is present on 3 and absent on 1. Repeat with a different target. | Window/workspace IDs or screenshots before and after |
| Individual-window MRU | Focus all three windows in a known order. Alt+Tab walks the recent individual windows, including both windows of the same app. Shift reverses the order. Escape restores the original focus; typing in the focused client still works. | Activation order and Escape result |
| Snap and restore | Drag to an output edge, quick-tile with Meta+Arrow, and use a quarter and third shortcut from [JadroOS Snap](../desktop/compositor/scripts/snap/README.md). Keep windows inside the work area. Save with Meta+Alt+S, move/minimize the windows, and restore with Meta+Alt+R. Close one member and repeat. | Geometry, focus, and screenshot |
| Scope and dimensions | Repeat snap/group checks on another workspace and output, including fractional scaling if available. A restore must not pull in windows moved to another workspace/output. Check that snap bounds respect the panel and Dock. | Output geometry and window positions |
| Overview and popup integration | After T2.3 and T2.5 land, use the green-button popup to snap a window, open Mission Control by keyboard and touchpad, and drag a window between workspaces. After T2.4, minimize a window and restore it from the Dock. | Screenshot or trace per input path |
| Plasma fallback and user overrides | Reinstall defaults with an existing JadroOS profile and confirm custom workspace names/count and keybindings are preserved. Log out and verify Plasma still uses its original workspace settings and bindings. | Before/after checksums and login result |

Run [the nested session smoke check](../platform/session/README.md#nested-smoke-check)
for the automated startup and shortcut subset.

## Phase 3: Spotlight + AI handoff
- [ ] Alt+Space opens Spotlight on General every time; keyboard-only operation; screen-reader labels
- [ ] Exact app names rank first; stale queries cancelled; typing makes no network request
- [ ] ChatGPT tab defaults to Instant and opens only the official app/site; never a quota-consuming route
- [ ] Claude, Codex and Claude Code tabs are independent; prompt never placed in URLs, process arguments or logs; failed handoff keeps the prompt
- [ ] Warm first-paint and result timings recorded

## Phase 4: Surfaces and polish
- [ ] Control Center controls volume, output, brightness, Wi-Fi, Bluetooth, Do Not Disturb, power profile
- [ ] Notifications grouped by app; hidden on lock screen; Do Not Disturb works
- [ ] Lock screen passes security review
- [ ] Global menu for Qt, GTK3 and LibreOffice apps; fallback menu for others
- [ ] Glass solid fallback and reduced transparency work in the dev VM
- [ ] A full working day in the dev VM session without falling back to Plasma

### Native application decorations (T4.9)

Use unmodified Qt, GTK and Electron apps. Record the app version, window
identity, KWin version, Wayland/XWayland backend, and output scale. Start
with the app's native title-bar settings.

- [ ] Compare default and opt-in behavior for each proposed rule. Check for duplicate headers and confirm the rule only matches the intended app and window types.
- [ ] Verify close, minimize, maximize and restore with keyboard and pointer, drag-resize, edge snapping and individual-window Alt+Tab. Check visible focus and light/dark at normal and fractional scaling.
- [ ] Capture the rule result, disable the rule and confirm the original behavior returns. Verify saved JadroOS settings and the stock Plasma fallback stay intact.

## Phase 5: Distro platform
- [ ] All packages build in clean chroots; repo signed
- [ ] Live ISO boots in UEFI QEMU to the JadroOS desktop (automated screenshot check)
- [ ] SDDM theme and Plymouth splash shown
- [ ] Live ISO boots on the laptop from USB; glass frame times measured on its GPU; external monitor scaling and refresh rates; a day of use with issues filed

## Phase 6: System apps
- [ ] Files: views, Quick Look, tags, transfer queue with pause/retry/conflict prompt, no silent overwrite (FS-01)
- [ ] Settings, Activity, Devices core functions (SYS-01); critical-process termination asks for confirmation
- [ ] App Center installs pacman, Flatpak and AppImage apps; unsupported formats explained
- [ ] Remote access off after install; when on, reachable over Tailscale and closed on every other interface (port scan from LAN)
- [ ] Remote connection needs the remote password; attended mode asks the person at the PC; indicator and Disconnect work; start/end notifications and log entry
- [ ] Remote user reaching the lock screen must enter the password; agents cannot enable remote access
- [ ] Remote app lists tailnet devices and connects to another PC

### Browser-managed web applications (T6.9)

Test Discord, Spotify, WhatsApp, Microsoft Teams, YouTube, Notion and Gmail
through supported browsers with owner-provisioned test accounts and data.
Include the regular browser as a comparison. Record the browser build,
app, desktop ID and outcome per feature. Use supported, unsupported, or
blocked with the reason and evidence. Keep untested features open.

- [ ] Install through the browser. Verify separate Dock and Alt+Tab identity, pin/relaunch, external links, ordinary browser fallback, and uninstall.
- [ ] Follow the vendor's sign-in flow, restart the app and browser, verify the session persists, sign out, and verify logged-out fallback. Keep account details and session material out of evidence.
- [ ] Trigger a notification, verify its attribution and activation, then revoke the site's notification permission. Test camera and microphone grant, denial and revocation independently. Check device selection and release after use.
- [ ] Use the Wayland portal for screen sharing. Verify window/display selection, cancel or denial, the active sharing indicator, stopping the share, and release of the selected source.
- [ ] On physical hardware, record the GPU, driver, browser acceleration and decode diagnostics, sample video resolution/frame rate and dropped frames. Compare ordinary and DRM-protected playback through the browser's supported setup.
- [ ] Exercise the installed app and browser fallback with keyboard only, visible focus, a screen reader, and browser zoom. Include sign-in and a representative authenticated task.

## Phase 7: Native AI and agents
- [ ] Provider terms and eligibility verified with a test account; no secrets in logs; logout/revoke works
- [ ] Rate-limit and quota-exhaustion paths never fall back to a paid route silently
- [ ] Unknown or out-of-scope tool calls denied by the broker; approvals required for writes and admin actions
- [ ] Prompt injection, symlink escape, replay, privilege denial and kill-switch tests pass
- [ ] Screen capture and input only with visible consent and a stop button

## Phase 8: Windows and gaming
- [ ] Two-disk VM: restart into Windows sets BootNext, reads it back, leaves the unselected disk unchanged
- [ ] Physical dual boot: switch both ways on real firmware
- [ ] Native CS2 and representative Proton titles on NVIDIA; incompatible title offers the Windows restart
- [ ] Game Streaming via Moonlight over Tailscale with NVENC; pairing required; latency and FPS recorded

## Phase 9: Installer, updates, release
- [ ] Installer never touches unselected disks (two-disk VM, disk hash unchanged)
- [ ] Failed update recovers by snapshot rollback; independent backup restore tested
- [ ] Signed packages and ISO, SBOM, legal review, reproducible build inputs
