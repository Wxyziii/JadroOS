# Setup-agent prompt (ticket T0.3)

Paste this into Claude Code **inside the dev VM**, after you have:
1. installed VMware and created the VM (vm-setup.md step 1)
2. installed Arch with KDE Plasma in the VM and logged into Plasma (Wayland) (step 2)
3. installed and signed into Claude Code (the "Shortcut" section in [vm-setup.md](vm-setup.md))
4. taken a VMware snapshot named "fresh Arch"

Claude does the rest with you: it never runs `sudo` itself, it writes the privileged steps into a script for you to read and run.

```text
You are setting up the JadroOS development VM (ticket T0.3). This machine is an Arch Linux VM
running KDE Plasma inside VMware on my Windows PC. The full guide is
https://github.com/Wxyziii/JadroOS/blob/main/docs/engineering/vm-setup.md — follow it, but do the
work for me. Rules: never run sudo yourself; never touch disks, partitions, boot entries or
firmware; never ask me to paste tokens or passwords into the chat; don't use approval-bypass flags.

STEP 1 — CHECK (read-only)
Report: Arch up to date or not, kernel, CPU cores, RAM, free disk, $XDG_SESSION_TYPE (must be
wayland), whether OpenGL is hardware-accelerated in VMware (glxinfo -B or eglinfo; install the
tool via the script below if missing), whether nested virtualization is available
(grep -c -E 'vmx|svm' /proc/cpuinfo, ls /dev/kvm), and which of these are installed: git, gh,
cmake, ninja, clang, qt6 (base, declarative, wayland, shadertools, tools), extra-cmake-modules,
kwin, kdecoration, layer-shell-qt, plasma-workspace, rust, python, nodejs, npm, open-vm-tools,
quickshell, qemu, edk2-ovmf, mesa-utils.

STEP 2 — PRIVILEGED SCRIPT (I run it)
Write ~/jadro-setup/01-system.sh that: does a full system upgrade (pacman -Syu, never partial),
installs everything missing from the list above with --needed, enables vmtoolsd, and installs
quickshell from the official repos if `pacman -Si quickshell` finds it. If quickshell is only in
the AUR, don't install it in the script: tell me, show me the AUR PKGBUILD summary, and give me
the exact commands to build it myself. Show me the script, explain each part in one line, and
wait while I run `sudo bash ~/jadro-setup/01-system.sh`. Then re-run the STEP 1 checks.

STEP 3 — USER-LEVEL SETUP (you do it)
- npm user prefix in ~/.local/npm, PATH in ~/.bashrc, install @openai/codex with npm (no sudo).
- git config: ask me for the name and email to use.
- Ask me to run `gh auth login` and `gh auth setup-git` myself (browser sign-in), then verify
  with `gh auth status`.
- Ask me to run `codex` once and sign in through the browser, then verify `codex --version`.

STEP 4 — REPO AND WORKTREES
- Clone https://github.com/Wxyziii/JadroOS.git into ~/src/JadroOS, switch to main, pull.
- Check the foundation is merged: AGENTS.md and docs/planning/roadmap.md must exist on main.
  If not, stop and tell me (the foundation PR must be merged first).
- Create the worktrees from vm-setup.md step 6:
  ../jadro-codex on branch codex/T0.4-dev-nested, ../jadro-claude on branch claude/T0.7-design-tokens.

STEP 5 — SMOKE TESTS
- In ~/src/JadroOS: python3 scripts/check_repo.py, the CMake build of the Spotlight prototype,
  cargo test for services/policy. Report exact commands and results.
- Start `kwin_wayland --windowed` (with a terminal app inside it, e.g. konsole) for a few seconds
  and confirm a nested KWin window appears without errors. If it fails, show the error and
  suggest fixes (VMware 3D acceleration, Mesa drivers).
- Run `quickshell --version`.

STEP 6 — REPORT
Give me a checklist: each step as done / failed (with the error) / needs me. Remind me to take a
VMware snapshot named "dev tools ready", then to open the T0.3 PR on the task board, and tell me
the next step: paste the kickoff prompts from docs/engineering/agent-kickoff-prompts.md into
Codex (in ~/src/jadro-codex) and Claude Code (in ~/src/jadro-claude).

If anything in vm-setup.md turned out to be wrong (package names, commands), list the corrections
so I can include them in the T0.3 PR.
```
