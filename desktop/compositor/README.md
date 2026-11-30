# Compositor (KWin) integration

Code that runs inside or configures KWin. Owner: Claude, except KWin scripts that are pure window logic (Codex, e.g. T2.2).

| Part | Language | Ticket | Phase |
|---|---|---|---|
| [`decoration/`](decoration/README.md): traffic-light window decoration (KDecoration3 plugin) | C++ | T1.4 | 1 |
| [`tabbox/`](tabbox/README.md): Alt+Tab window switcher theme (individual windows, MRU, previews) | QML | T2.1 | 2 |
| `scripts/snap/`: snap layouts, keyboard snapping, group restore | JS (KWin script) | T2.2 | 2 |
| Snap-layout popup on the green button (in [`decoration/`](decoration/README.md)) | C++ | T2.3 | 2 |
| [`outline/`](outline/README.md): edge-drag snapping preview (KWin outline QML) | QML | T2.3 | 2 |
| [`effects/`](effects/README.md) `org.jadroos.minimize`: minimize-to-Dock animation | JS (KWin effect) | T2.4 | 2 |
| [`effects/`](effects/README.md) `org.jadroos.missioncontrol`: Mission Control (windows side by side, spaces bar, drag between spaces) | QML (KWin scene effect) | T2.5 | 2 |
| `effects/glass/`: blur/tint material for shell surfaces, solid fallback | KWin effect | T4.6 | 4 |

Use KWin's public script/effect/decoration APIs; no fork of KWin. Pin and test against specific KWin versions. Never sample the lock screen or protected content.
