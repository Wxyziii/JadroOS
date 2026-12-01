# Phase 2 visual and interaction audit

Date: 2026-12-01, against `main` at 070ab37 (after #36 and #37). Environment: Arch dev VM, KWin 6.8.3, Qt 6.12.1, Quickshell 0.3.2, nested session at 1024×768.

**Scope:** Mission Control, Magic Lamp, Dock, menu bar, Alt+Tab, snapping, window decorations, workspaces, light/dark appearance, Reduce motion.

**Method:**
- **Automated:** every unit and nested suite.
- **By eye:** a scripted visual walk-through, `desktop/tests/visual-audit.sh [--dark]`, which puts every surface in a known state in one session and screenshots it.

Screenshots: branch `claude/phase2-audit-screenshots`, commit 07774ec.

## Results

### Unit and static checks (offscreen)

| Suite | Result |
|---|---|
| Shell (`desktop/shell/tests`) | 93 passed |
| Design system (QML / Python), `generate_tokens.py --check` | 9 / 24 passed, up to date |
| Minimize effect (`effects/tests`) | 20 passed |
| Mission Control (`effects/missioncontrol-tests`) | 34 passed |
| Window switcher (`tabbox/tests`) | 15 passed |
| Edge-drag preview (`outline/tests`) | 7 passed |
| Decoration `ctest` | 100% |
| `scripts/lint_shell.sh`, `scripts/check_repo.py` | clean |

### Nested KWin

| Suite | Light | Dark |
|---|---|---|
| Menu bar (`menubar-test.sh`) | 21/21 | (no dark mode in the script) |
| Dock (`dock-test.sh`) | 21/21 | (no dark mode in the script) |
| Window decoration (`interaction-test.sh`) | 12/12 | 12/12 |
| Snap popup and edge drag (`snap-test.sh`) | 17/17 | 17/17 |
| Minimize, Magic Lamp (`minimize-test.sh`) | 24/24 | 24/24 |
| Mission Control (`missioncontrol-test.sh`) | 17/17 | 17/17 |
| Alt+Tab (`switcher-test.sh`) as on main | **5/11**: Alt+Tab never fires (finding 4) | not run |
| Alt+Tab with global shortcuts actually on, opacity check fixed (finding 5) | 11/11 | 11/11 |
| Session smoke (`platform/session/tests/nested-smoke.sh`, Codex) | passed | |

## Findings

| # | Severity | Area | What | Owner |
|---|---|---|---|---|
| 1 | High (visual consistency) | Appearance | The shell's light/dark setting and the system color scheme are independent. Setting the shell dark on a light system gives a dark menu bar, Dock and wallpaper. The windows, their title bars, Alt+Tab and Mission Control's window pictures stay light, and the reverse happens on a dark system. On the reference, one switch changes everything. Screenshots: `light-10-shell-dark-system-light.png`, `dark-10-shell-light-system-dark.png` | Decision needed: the shell's setting would have to apply the KDE color scheme (desktop) through a session-side scheme file (Codex) |
| 2 | Medium (visual) | Menus | Menus show the windows behind them. The popover material is 88% opaque and meant to sit on blur, but the session turns blur off (`blurEnabled=false`). The Notes window's traffic lights show through the app menu: `finding-menu-see-through.png`. Alt+Tab already draws the material opaque for this reason; menus, the Dock's name label and Mission Control's caption don't | Claude |
| 3 | Medium (accessibility) | Reduce motion | Reduce motion reaches the minimize effect (cross-fade swapped in for Magic Lamp) and Mission Control (cross-fade); both checked. **Alt+Tab** (KWin's fade) and the **edge-drag preview** (grows from the window) follow only KDE's animation speed, which the shell's Reduce motion doesn't change. And with a configured duration, Magic Lamp ignores KDE's speed, even "instant" | Claude (preview, switcher); the KDE speed question, together with finding 1 |
| 4 | Medium (test infrastructure) | Dev launcher | `tools/dev-nested.sh` ignores `JADRO_NESTED_GLOBAL_SHORTCUTS`: it sets `shortcut_flags` but still passes `--no-global-shortcuts` itself (line 89). #22 was closed without the fix. The switcher test on main depends on that variable, so it can't press Alt+Tab (5/11). Mission Control's test and this audit use a copy of the launcher without the flag | Codex |
| 5 | Low (test) | Alt+Tab test | The "panel is opaque" check read a frame taken 0.9 s in, while KWin was still fading the switcher in (`switcher-mid-fade-0.9s.png`). The nested session advances the fade only as frames come. The panel itself is opaque once shown (`switcher-settled-*.png`). **Fixed in this change:** the check now measures a switcher held 2.2 s | Claude (done) |
| 6 | Low (known) | Mission Control | The Dock is shown but doesn't take clicks inside Mission Control; a click there closes it. Already listed in #36 | Claude |
| 7 | Low (environment) | Smoothness | Animations stutter or run slow in the nested VM session: KWin draws only when the host asks for frames, and there's no GPU. Real-hardware smoothness is unverified for every animation | Owner (real session) |

### Follow-up (fixes)

| # | Status |
|---|---|
| 1 | **Fixed:** an explicit light or dark choice in the shell applies the matching KDE color scheme, generated from the tokens (`desktop/design-system/kde/`, Breeze as the fallback). Apps, title bars, Alt+Tab and Mission Control follow; `auto` follows the system scheme. The production session still has to install the schemes (Codex) |
| 2 | **Fixed:** floating materials (`popover`: menus, the Dock's name label, Mission Control's caption, the switcher) are opaque unless `Tokens.blurBehind` is set, which the JadroOS session never does |
| 3 | **Fixed:** Reduce motion also sets KDE's animation speed to instant (and restores it), which the Alt+Tab fade and the edge-drag preview follow; the minimize and Mission Control cross-fades keep 150 ms. The shell scales Magic Lamp's duration by KDE's speed, so "instant" turns it off. The edge-drag preview's grow scales with the speed too |
| 4 | **Fixed by Codex** in #38 (`JADRO_NESTED_GLOBAL_SHORTCUTS` works); the audit script uses it now |
| 5 | Fixed in the audit itself |
| 6 | **Fixed:** clicking a running app's Dock icon inside Mission Control opens its top window (restoring it if minimized). Pinned apps that aren't running still just close Mission Control: KWin has no rectangle for them |
| 7 | Open: needs the real session on hardware (owner) |

Earlier suspicions checked and **not reproduced**:
- **Menu bar text ghosting:** an app name drawn over a faint "JadroOS" (seen once during T2.4). The shot right after opening windows, `01a-just-opened`, is clean in both modes.
- **See-through Alt+Tab panel:** only mid-fade (finding 5).
- **Edge-drag preview over the menu bar:** it starts below the menu bar.

## Looked at and consistent (light and dark)

- **Window decorations:** active and inactive, with the traffic lights greyed when inactive (`01b`).
- **Menu bar and app menu:** highlight in the accent color (`02`). The see-through issue is finding 2.
- **Dock:** magnification and name label (`03`).
- **Snap layout popup:** on the green button (`04`).
- **Edge-drag preview:** tinted with the accent and rounded (`05`).
- **Alt+Tab panel:** selection ring, name and app badges (`06`).
- **Mission Control:** layout, hover ring and caption, spaces bar with a second space (`07a`–`07c`).
- **Magic Lamp:** Genie into the right Dock icon (`08`).
- **About window:** (`09`).
- **Dark mode:** every surface follows the dark scheme when the system and the shell agree.

## Not covered

- **Real session and hardware:** the login session on real hardware, its smoothness, and the three-finger swipe (no touchpad gestures in KWin's fake input).
- **Multi-monitor and fractional scaling.**
- **The Mission Control session install (#35):** not delivered yet, so not cross-reviewed. Codex merged only its CI step (#37).
