# ADR-0008: Application decoration and browser-managed web apps

**Status:** accepted

## Context

The [compatibility spike](../../tools/spikes/webapp/README.md) tested
KWin window decorations, Chromium app mode and a local PWA, and Qt WebEngine
in an Arch VM. Forcing a frame left a duplicate header in a Wayland fixture.
The XWayland frameless fixture gained no usable frame. Chromium installed and
launched a local PWA with a browser-owned desktop entry. Qt WebEngine had
rendering failures with its default GPU settings, and the Tauri/WebKitGTK
prototype was build-blocked. Vendor authentication and hardware-dependent
features remain unverified.

## Decision

- Keep the JadroOS KDecoration3 plugin as the default decoration in the
  JadroOS session. Use supported native app settings first when an app offers
  a choice of title bar.
- Allow verified, opt-in KWin rules scoped to an app's window identity and
  tested versions. Check Wayland and XWayland separately and supply a
  rollback. Leave the stock Plasma session and unrelated windows alone.
- Prefer browser-managed PWAs for web-first apps. Keep opening the site in a
  regular browser available. The browser retains responsibility for its
  sandbox, updates, profiles, sign-in, notifications, permissions, downloads
  and protected media. JadroOS uses desktop-entry and window identities for
  launch and task integration. It reads no browser credentials or private
  profile files and exposes no privileged native IPC to web content.
- Defer production Qt WebEngine and Tauri/WebKitGTK runtimes. Reconsider an
  embedded runtime only after physical hardware testing identifies a user
  requirement that the browser-managed path cannot meet. Any such proposal
  needs a separate compatibility and security review.

## Alternatives considered

- **Global decoration forcing.** KWin adds an outer frame and cannot remove
  application-drawn controls. The spike reproduced a duplicate header.
- **JadroOS-owned web runtime.** This would add ownership of embedded-engine
  updates, profiles and permissions. The spike leaves rendering, vendor
  support and hardware behavior unresolved.

## Consequences

Some apps will retain their own title bars. JadroOS owns frame presentation,
window identity matching and the opt-in rule lifecycle. The supported
browser and site determine which authenticated and media features are
available. Record the tested app and browser versions and the remaining
limitations for each catalog entry.

## Validation

[T4.9 and the Phase 4 gate](../planning/roadmap.md#phase-4-system-surfaces-and-polish)
cover native decoration behavior and rollback.
[T6.9 and the Phase 6 gate](../planning/roadmap.md#phase-6-system-apps)
cover browser-owned installs, authenticated workflows, portals, media,
accessibility and physical GPU evidence. The anonymous spike does not
satisfy those gates.
