# Tools

Developer and VM scripts. Owner: Codex. Agents use these to see and check their own work.

| Script | What it does | Ticket | Phase |
|---|---|---|---|
| `dev-nested.sh` | Start windowed KWin with `desktop/shell` loaded in Quickshell | T0.4 | 0 |
| `screenshot-nested.sh` | Save a PNG of the nested session | T0.4 | 0 |
| `build-packages.sh` | Clean-chroot package builds in a container, signed local repo | T5.2 | 5 |
| `build-iso.sh` | Build the live ISO from `platform/archiso` | T5.3 | 5 |
| `run-vm.sh` | Boot the ISO in QEMU/OVMF with a QMP socket | T5.4 | 5 |
| `vm-screenshot.sh` | Screenshot the VM through QMP; "boots to desktop" check | T5.4 | 5 |

Rules: no `sudo` inside scripts agents run; anything needing root is printed as an instruction for the owner. Scripts fail loudly with clear messages.

## Nested desktop

Run these tools from a Plasma Wayland session in the dev VM. The launcher needs
`kwin_wayland`, `quickshell`, and `dbus-daemon`. Capturing requires
`spectacle`.

1. Run `tools/dev-nested.sh`. It opens a 1024 × 768 KWin window and loads
   `desktop/shell/shell.qml`. Before T0.8 lands, run
   `tools/dev-nested.sh tools/tests/nested-smoke.qml` to see the test surface.
2. Once Quickshell reports `Configuration Loaded`, run the capture command
   printed by the launcher in a second terminal. Pass a PNG path to choose
   where it goes, or omit the path to save to `out/nested.png`. Spectacle
   captures the nested output directly, even when the host window lacks focus.
3. Close the nested KWin window or press Ctrl+C in the launch terminal to stop
   the session. Each launch uses a temporary Wayland socket, private D-Bus
   session, and temporary configuration.

Run `tools/tests/nested-smoke.sh` in the dev VM to check launch, PNG capture,
cleanup, and failure handling. The test also needs `rg`.

Set `JADRO_NESTED_GLOBAL_SHORTCUTS=1` to enable KWin shortcuts on the
private nested session. Use this when testing the Alt+Tab switcher.
