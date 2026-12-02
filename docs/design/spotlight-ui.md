# Spotlight UI design (for T3.3)

**Status: look and shortcut chosen by the owner; the rest is a proposal.** Nothing here is built. T3.3 starts after the search contract (T3.1) is approved. The product rules are in the [Spotlight specification](spotlight.md); this page says how the UI follows them. Visual reference: the Spotlight entries in [references](references.md).

The pictures are static concepts with sample data, made by [render.sh](spotlight-concepts/render.sh). They are not screenshots of a working feature. They have no shadow or blur.

## Look

**Chosen: one panel.** The search field, tabs and results share one surface, so the eye moves straight down.

| Light | Dark |
|---|---|
| ![One panel, light](spotlight-concepts/results-light.png) | ![One panel, dark](spotlight-concepts/results-dark.png) |

**Not chosen: separate pieces.** Lighter, but the gaps show windows behind, which is harder to read without blur.

![Separate pieces](spotlight-concepts/split-light.png)

| State | Picture |
|---|---|
| Just opened | ![Empty](spotlight-concepts/empty-light.png) |
| No results | ![No results](spotlight-concepts/none-light.png) |
| Search service not running | ![Service unavailable](spotlight-concepts/error-light.png) |
| High contrast | ![High contrast](spotlight-concepts/contrast-light.png) |
| ChatGPT tab (T3.5) | ![ChatGPT, light](spotlight-concepts/handoff-light.png) ![ChatGPT, dark](spotlight-concepts/handoff-dark.png) |

- **Size:** 680 px wide, never wider than the screen minus 32 px on each side. The field is 56 px high, result rows 40 px. These sizes become tokens in T3.3.
- **Place:** centered, with its top about one fifth down the screen. The top never moves; the panel grows downward, then scrolls at 60% of the screen height.
- **Screen:** the one with the active window, or the one with the pointer if there is none.
- **Surface:** `material.popover`, `radius.large`, `shadow.window`. Opaque while the session has blur off.
- **Motion:** fade in over `motion.fast`; no resizing animation while typing. With Reduce motion it appears at once.
- **To fix in T3.3:** `selection` has no high-contrast value yet.

## Keys

Focus stays in the text field. The arrow keys move the highlighted result, and screen readers are told which one it is.

| Key | What happens |
|---|---|
| Alt+Space | Open on General with an empty field. Press again to close |
| Typing | Search again. The first result is highlighted |
| Down, Up | Next or previous result. Stops at the ends; skips headings |
| Page Down, Page Up | Move by one visible page |
| Left, Right, Home, End | Move the text cursor |
| Enter | Open the highlighted result |
| Ctrl+Enter | Submit the prompt in an AI tab |
| Shift+Enter | New line in an AI tab |
| Escape | Close |
| Ctrl+Tab, Ctrl+Shift+Tab | Next or previous tab, wrapping around |
| Ctrl+1 … Ctrl+6 | Go to that tab |
| Tab, Shift+Tab | Move focus between field, tabs, mode menu and buttons, with a visible focus ring |
| Alt+Tab | Not ours: KWin switches windows and Spotlight closes |

Details that are easy to get wrong:
- **Held keys:** Enter and Alt+Space ignore key repeat. (The session dialog had this bug.)
- **Input methods:** while a Japanese or Chinese word is being composed, Enter, Escape and the arrows belong to the input method.
- **Alt+Space:** the launcher settings already leave it free, but nothing binds it. Codex needs to register it as a global shortcut that calls the shell.

## Behavior

- **Closed by:** Escape, Alt+Space, opening a result, clicking outside, switching windows or locking the screen. Closing gives focus back to the previous window, unless a result was opened.
- **Text:** the text in each tab is kept while Spotlight is open and forgotten on close. Nothing is written to disk. If an AI handoff fails, its prompt stays until the user dismisses it.
- **Old results:** each search has a rising number (generation). Answers with an older number are dropped. Old results may stay visible, dimmed, while new ones load, but **Enter never opens an old result**. It waits for the new ones.
- **Stable highlight:** once the user moves the highlight, late results for the same search don't move it.
- **Pointer:** hovering highlights only after the pointer really moves, as in the menus. One click opens.
- **Loading:** no spinner for the first 150 ms. After that, a thin line under the field.
- **Failure to open:** Spotlight stays open, keeps the text and shows why.
- **Privacy:** typing never uses the network. Queries are never logged, not even in debug output.
- **Text from results is plain text:** names and paths are never read as markup.

| Problem (contract error) | What the user sees |
|---|---|
| `NOT_AVAILABLE` | "Search isn't available right now", with Try Again |
| `INTERNAL` | "Search ran into a problem", with Try Again |
| `INVALID_QUERY` | "Try a shorter search" when it is too long, otherwise the no-results message |
| `CANCELLED`, `STALE_GENERATION` | Nothing: a newer search replaced it |

## AI tabs (T3.5)

General is always first. Each AI tab says what will open and that nothing is sent until the user sends it there. If there is no official way to hand over a prompt, the main button is "Copy and Open …". The copy happens only when the user presses a button. ChatGPT starts on Instant; other modes say "Choose in ChatGPT". Local says "Coming in Phase 7". Codex and Claude Code show the folder they will run in before starting.

## Accessibility

- Names: the field is "Spotlight search", the tabs are a tab list, the results a list with "Firefox, app, 1 of 5".
- The number of results is announced shortly after typing stops.
- The highlighted row differs by fill and by its "↵ Open" hint, not color alone.
- Checked in T3.3: 200% scaling, high contrast, Reduce motion, keyboard only.

## Building blocks for T3.3

`SpotlightWindow` (layer-shell overlay), `SpotlightView` (plain QML, unit-tested), `SpotlightController` (states and generations), `MockSearchAdapter` from the T3.1 fixtures, and later the D-Bus adapter (T3.7). The mock is labeled in the UI. The old `desktop/spotlight` prototype is replaced then.

Timing to measure: from Alt+Space to first paint (p95 under 100 ms), and from key press to app results (p95 under 150 ms).

## What the UI needs from the contract (T3.1 review list)

1. **Generation:** who picks it, how it restarts after a service restart, and whether two clients can clash.
2. **Cancel:** an explicit call, or is a newer search enough? What happens when the client disconnects?
3. **Partial results:** one answer, or apps first and files later? If later, how does the UI know it is complete?
4. **Order:** fixed for the same input, with a written tie-break. Exact names first (UX-03).
5. **Opening:** a call with the token and a result: opened, gone, not allowed, failed. How long does a token live, and is it bound to the client?
6. **Focus:** how the Wayland activation token reaches the opened app, so its window comes to the front.
7. **Kinds:** the full list, and what the UI does with an unknown kind.
8. **Text:** plain text, maximum lengths, and Unicode rules. Are match positions included, and in which unit?
9. **Icons:** a theme name only, never a path to load blindly, and a fallback.
10. **Limits:** query length, what an empty query returns, and result count.
11. **Privacy:** queries not logged; file search off until a folder is chosen; a way to show that it is off.
12. **Lifecycle:** D-Bus activation, time limit, and how the UI learns that the service came back.
13. **Fixtures:** success, empty, every error, stale, unknown kind, very long and right-to-left text.

## Owner decisions (2026-12-02)

1. One panel.
2. Alt+Space opens Spotlight.
