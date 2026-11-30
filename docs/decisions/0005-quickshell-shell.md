# ADR-0005: Quickshell hosts the desktop shell

**Status:** accepted (T0.5 verified KDE TasksModel under KWin)

## Context
The menu bar, Dock, Spotlight overlay, Control Center and notifications must be Wayland **layer-shell** surfaces: anchored to screen edges, reserving space, staying above windows. A normal Qt window can't do this reliably. Plasma's own shell (plasmashell) is not used (ADR-0001, ADR-0004), so JadroOS needs its own shell host.

## Decision
The shell is written in QML and hosted by **Quickshell**, running on KWin (Wayland). Quickshell provides layer-shell windows, per-monitor instancing, a notification server, system tray, PipeWire/MPRIS/UPower integration, a session lock surface and live reload, all usable from QML. Shell code lives in `desktop/shell/`.

- Spotlight's UI is part of the shell (an overlay), talking to the search service over D-Bus.
- Apps (Settings, Files…) are **not** Quickshell; they are normal Qt Quick applications in `apps/`, sharing the design-system components.
- KWin handles windows, effects and decorations (`desktop/compositor/`).

## Spike result (T0.5)

Use `org.kde.taskmanager.TasksModel` in the Quickshell shell. Install
`plasma-workspace` for the QML module. Nested KWin supplied window state and
handled requests with no nested `plasmashell` process running.

Use a session-wide ungrouped model (`GroupDisabled`) as the source for focus
and individual window actions. The menu bar can read `activeTask`, then
`AppId` and `AppName` from that row, and show its no-app state when the index is
invalid. The Dock can group matching app IDs for display while retaining each
window's model row. Issue actions through current model indexes because model
rows can move on activation or disappear when a window closes. Use
`filterByScreen` with the screen's logical geometry for views that need a
per-output list.

The spike ran on 2026-11-30 in the Arch VMware Wayland dev VM with
KWin 6.8.3, Plasma Workspace 6.8.3, Quickshell 0.3.2, and Qt 6.12.1.
The [probe, reproduction commands, and screenshot](../../tools/spikes/window-list/README.md)
use two independent Qt Wayland client windows on two nested 1024 × 768 outputs.

| Capability | Observed result |
|---|---|
| Enumerate and identify | Alpha and Beta had distinct rows with the same `AppId`, `org.qt-project.qml`, and `AppName` of `qml`. |
| Focus and MRU | Opening Beta made it active. `requestActivate` on Alpha changed both `activeTask` and `IsActive`; with `SortLastActivated`, the first row changed from Beta to Alpha. |
| Minimize and restore | `requestToggleMinimized` set `IsMinimized` and cleared Alpha's focus. With both windows on the same output KWin focused Beta. With the windows on separate outputs KWin left `activeTask` empty. `requestActivate` restored and refocused Alpha. |
| Close | `requestClose` removed the row. After closing both windows, the task list was empty and there was no active task. |
| Per-output filtering | Moving Beta to WL-1 updated its `ScreenGeometry` to `(1024, 0, 1024, 768)`. The filter for WL-0 returned only Alpha and the filter for WL-1 returned only Beta. |

`wayland-info` showed `org_kde_plasma_window_management` v21. The
`zwlr_foreign_toplevel_management_v1` global used by Quickshell's
`ToplevelManager` was absent, and that model stayed empty with both clients
open. The KWin scripting fixture only moved Beta for the per-output test.
A KWin script that publishes window state over D-Bus remains a fallback if
KDE's model stops meeting the shell's needs. See the
[Quickshell protocol documentation](https://quickshell.org/docs/v0.3.0/types/Quickshell.Wayland/ToplevelManager/)
and [KWin scripting API](https://develop.kde.org/docs/plasma/kwin/api/).

Quickshell warned that its build used Qt 6.12.0 while the installed runtime was
6.12.1. The probe loaded and completed on that combination. XWayland,
mixed-DPI displays, and output hotplug were outside this probe.

## Fallback
If none of the options work well enough, the shell host changes to **our own Qt/C++ application using LayerShellQt** plus KDE's task manager library. The QML components stay the same; only the host process and some services change. This fallback would be a new ADR.

## Alternatives considered
- **Theming plasmashell:** rejected; the Plasma look and layout keep showing through (ADR-0004).
- **Own C++ shell from day one:** valid, but weeks of plumbing that Quickshell already provides. Kept as fallback.
- **Hyprland + Quickshell:** tiling-first window management fights the macOS floating-window model; KWin's snapping, effects and NVIDIA support are stronger for this project.

## Consequences
Dependency on Quickshell's release cadence and its compatibility with KWin; versions are pinned and tested together. Global menu needs a separate helper (T4.4) because Quickshell doesn't read KWin's app-menu information directly.
