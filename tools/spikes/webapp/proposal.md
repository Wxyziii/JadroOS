# Proposed ADR: native frames and browser-owned web apps

**Status:** proposed, research only.

## Decision

Use KWin SSD as the normal desktop decoration. Prefer supported app settings
and opt-in per-app exceptions where a compatible native frame is possible.
For web-first apps, recommend desktop entries created by the user's supported
browser/PWA facility, with that browser managing sandboxing, login, updates,
storage, downloads, permissions and protected media. Keep basic opening in
the standard browser available. Revisit a first-party embedded runtime when
there is a requirement browser workflows cannot meet.

## Consequences

JadroOS owns window presentation and stable desktop-entry/Wayland-ID matching.
It does not own vendor auth, codec distribution, or Widevine availability.
An app with application-drawn controls may keep those controls to avoid
duplicating them. Native Wayland and XWayland are separate compatibility
targets. Profile boundaries and end-user expectations should stay visible.

| Approach | Estimated ongoing burden after initial work | Drivers |
|---|---|---|
| KWin SSD with small opt-in rule catalog | Low, about 0.5–1 engineer-day/month for a small catalog | KWin updates, toolkit class changes, duplicates and window hints. Global forcing would increase support sharply. |
| Browser-owned PWA recommendations | Low to medium, about 1–2 days/month | Browser-package releases, task-manager identity, portal integration, launch instructions, provider changes. |
| JadroOS Qt WebEngine wrapper | High, about 3–6 days/month before app support escalations | Qt/Chromium updates, user data and permission broker, OAuth handoffs, display/capture/media compatibility, content rendering defects. |
| Tauri/WebKitGTK wrapper | High and uncertain, about 3–6 days/month before app support escalations | WebKitGTK/GStreamer ABI and security updates, engine-specific app behavior, Rust/native security and portal plumbing. Requires measured runtime evidence first. |

These are planning ranges for a small supported catalog. They exclude upstream
browser maintenance, first implementation and major incident response.

## Proposed Phase 4 ticket: Window-decoration compatibility and opt-in rules

Depends on the Phase 2 window-management gate. Inventory Wayland and
XWayland behavior for representative Qt, GTK and Electron applications.
Publish supported title-bar settings and provide app/version-scoped opt-in
rules only where a repeatable fixture passes. Verify keyboard and pointer
controls, resize and snap, MRU switching, release/cancel paths, normal and
fractional scale, appearance, and the stock Plasma fallback. Acceptance
requires an owner-verified screenshot and rollback procedure for each rule.

## Proposed Phase 6 ticket: Browser-managed web app catalog

Depends on Phase 4 decoration compatibility and the Phase 6 launcher/App
Center surface. Surface browser-owned install/open flows and detect the
resulting desktop ID and running window without reading browser cookies or
internal profile files. Verify separate running state, pin/relaunch, logged-out
fallback, normal external links and uninstall behavior with supported browsers.

Owner-assisted acceptance covers vendor login and persistent sessions, test
notifications, camera/mic, PipeWire screen sharing, accessibility, codec/DRM
checks through normal browser facilities, and native/browser resource budgets
on representative hardware. Any dedicated WebEngine or WebKitGTK runtime
requires a separate decision and an independent security review.
