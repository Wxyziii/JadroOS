# JadroOS application decoration and web compatibility spike

This directory is an isolated experiment. It does not change the JadroOS
launcher, profile, shell, KWin defaults, or application catalog.

**Recommendation.** Keep the existing KDecoration3 plugin and prefer a
third-party app's supported native title-bar setting. Use narrow, opt-in
KWin rules only for known window identities and versions. Offer browser-owned
PWAs for web-first apps. Keep the ordinary browser available for sites that
need a browser-managed authentication or permission flow. Hold Qt WebEngine
for controlled-origin first-party surfaces. Defer Tauri/WebKitGTK pending an
owner-provisioned build and measured compatibility.

## What the windowing tests show

| Approach | Traffic lights and resize | Identity and integration | Evidence and limits |
|---|---|---|---|
| KWin SSD / rules | Normal Qt windows got JadroOS traffic lights. An opt-in rule added an SSD frame to the synthetic frameless Wayland client, leaving its application-drawn header underneath. The same experiment did not add a usable second frame to the XWayland fixture. | Rules can target a window class. Existing native app identity, window-management behavior and security models remain in the application. | This is a synthetic Qt client matrix, including native, frameless and forced captures. It does not certify vendor classes, Motif hints, Electron title-bar styles or GTK header-bar behavior. |
| Chromium standalone / PWA | Chromium `--app` windows reported a frame and resizability. Captures show the KDecoration3 buttons. The Chrome for Testing banner is test-build chrome. Chromium can also install an actual local manifest app. | Seven `--app` launches advertised distinct URI-derived KWin IDs. The [local PWA install](evidence/pwa-observation.txt) produced a Chrome-owned app desktop entry in scratch data. Today's JadroOS Dock showed generic Chrome attribution for the anonymous smoke. Installed PWA pin, relaunch, and task grouping still need a production-browser check. | Browser mode and app mode benchmark the same binary. PWA install/launch/uninstall succeeded via a private debugger pipe restricted to a local fixture. Standalone mode and installed PWAs are distinct cases. |
| Qt6 WebEngine | Native Qt frame showed all three buttons. Local page callbacks and video playback counters ran. Default GPU settings left the page black in clean Qt Quick and Qt Widgets windows. A Qt Quick run with GPU acceleration disabled painted the local fixture. | All seven QML-runner windows shared `org.qt-project.qml`. A real wrapper would need an explicit desktop-file name per app, profile policy and a compatibility lifecycle. | Offscreen and benchmark page events measure the engine. Software-mode tests covered the local fixture. Vendor site rendering, hardware acceleration and account compatibility remain open. |
| Tauri / WebKitGTK | The source requests an ordinary decorated window and does not provide remote capabilities. Layout, resize, scaling and actual sandbox behavior remain unverified. | Proposed desktop identity is `org.jadroos.spike.webkit`. | `pkg-config` could not find GTK 3, WebKitGTK 4.1 or JavaScriptCoreGTK 4.1 in this VM. `cargo check --offline` also found no cached Tauri crate. The source is a build-blocked prototype. |

[Wayland native fixture](evidence/default-wayland-native.png) ·
[Wayland frameless fixture](evidence/default-wayland-embedded.png) ·
[Forced Wayland duplicate header](evidence/forced-wayland-embedded.png) ·
[Forced XWayland fixture](evidence/forced-xcb-embedded.png) ·
[Spotify Chromium frame](evidence/spotify-chromium.png) ·
[YouTube Chromium consent page](evidence/youtube-chromium.png) ·
[Qt title bar with stale compositor pixels](evidence/youtube-qt.png) ·
[Qt Widgets with a black page](evidence/qt-widgets-blank.png) ·
[Qt Quick with software rendering](evidence/qt-software-workload.png)

KWin manages a frame around the client surface. It has no reliable way to
remove controls authored inside that surface. Prefer an app's own title-bar
setting over blanket forcing. Do not strip UI through CSS injection, preload
hooks, binary changes, or X11-wide rules. [Wayland decoration protocol](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/blob/main/unstable/xdg-decoration/xdg-decoration-unstable-v1.xml) · [KWin window rules](https://docs.kde.org/stable_kf6/en/kwin-x11/kcontrol/windowspecific-x11/windowspecific-x11.pdf)

## Anonymous application matrix

Single probe per site and engine, sampled after five seconds. Titles can
arrive before content. All fourteen probes reported a resizable framed
window. A site title or consent page does not establish authenticated
functionality. Native builds for these vendors were absent. Tauri could
not run. Raw titles and identities are in
[public-windows.json](evidence/public-windows.json).

| App | Chromium standalone | Qt WebEngine | Owner/account tests still needed |
|---|---|---|---|
| Discord | Window opened for the login URL. Page was blank at capture. | Discord title, page paint inconclusive. | Login, desktop notifications, voice/video, share chooser, Discord native CSD and XWayland behavior. |
| Spotify | Anonymous catalog and consent UI visible. | Spotify title, page paint inconclusive. | Login, protected playback, media keys, and native app comparison. |
| WhatsApp | Hostname title, linked-device UI unverified. | Hostname title, linked-device UI unverified. | QR pairing, relaunch, notifications, call capabilities and upload/download. |
| Microsoft Teams | Microsoft sign-in title. | Teams title, cross-origin sign-in unverified. | Organization policy, calendar/login, device selection, meetings and PipeWire sharing. |
| YouTube | Consent UI visible. | YouTube title, visible surface included stale Chromium pixels. | Ordinary and protected video, fullscreen and hardware decode on suitable hardware. |
| Notion | Log-in title. | Generic wrapper title after five seconds. | Redirect and popup login, persistent workspace, downloads and accessible editing. |
| Gmail | Gmail title. | Generic wrapper title after five seconds. | Google login, relaunch, mail notifications, attachments and external links. |

## Feature and security assessment

- **Resize, snap, Alt+Tab and Dock.** KWin saw resizable windows and distinct
  Chromium app IDs during the smoke. The frames are ordinary compositor
  windows. The snapshots showed generic Chrome and QML Dock icons. Verified
  independent identity is a prerequisite for pinning and relaunch. A synthetic Chromium window snapped to KWin's left work-area half
  (512×664 at 0,24). A nested Alt+Tab key sequence then activated the Qt
  window. The [switcher capture](evidence/interaction-alt-tab.png) records
  both windows. No drag-resize or alternate task switching was exercised
  for each individual vendor window. Use the Phase 4 acceptance ticket for those checks.
- **Profiles, sign-in and links.** Chromium gets ordinary browser navigation,
  popups and per-profile state. The synthetic benchmark reused on-disk
  profiles without credentials. It did not validate an authenticated session.
  The Qt wrapper allows same-origin top-level navigation and declines external
  top-level links and new windows. That deliberately blocks cross-origin
  SSO, account popups and external link flows. A future wrapper needs an
  explicit, user-visible browser handoff. Never spoof a user agent or redirect
  OAuth to evade provider restrictions.
- **Notifications, camera, mic and screen sharing.** Browser-managed grants
  and the Wayland portal are the preferred path. Qt declines permission
  requests and leaves screen capture unconfigured. Tauri's prototype has no
  remote IPC capabilities, commands or plugins. No positive vendor
  notification, device-grant or capture test was performed. A consenting
  account and functioning portal/device VM are needed for acceptance.
- **Sandbox and IPC.** Neither measured runtime used a sandbox-disabling
  flag. Renderer process status is recorded in the raw runs. Seccomp and
  NoNewPrivs readings are partial evidence and do not establish the whole
  sandbox topology. Public sites had no debug listener or host-command
  bridge. The PWA test used a private child pipe with a loopback fixture and
  a scratch profile. Qt does not expose WebChannel or host objects. A real
  browser/webview needs timely security updates and per-origin storage and
  fetch permissions. Never grant a remote Tauri origin a native capability.
  [Tauri capability boundary](https://v2.tauri.app/security/capabilities/) ·
  [Chromium PWA test protocol](https://chromium.googlesource.com/chromium/src/+/refs/tags/141.0.7390.132/docs/webapps/cdp-integration.md)
- **Media and DRM.** The benchmark uses a synthetic non-DRM VP9 clip. Chrome
  reported VA-API initialization failures in the VMware guest. Video and
  scrolling counters are workload measurements with no claim of hardware
  decode, GPU utilization, or compositor presentation latency. Spotify
  documents Widevine for protected content. Qt WebEngine requires a
  compatible CDM and build configuration. No CDM was added, no protection
  was bypassed, and no protected playback was attempted.
  [Spotify protected content help](https://support.spotify.com/ws/article/web-player-help/) ·
  [Qt WebEngine media and sandbox features](https://doc.qt.io/qt-6/qtwebengine-features.html)
- **Appearance, fractional scale and accessibility.** The light captures used scale 1.
  A second run on the experimental virtual backend from PR #28 recorded
  scale 1.5 in KScreen. Chromium drew the local workload and a dark frame.
  Qt drew the dark frame and the correct title but the content area was
  black on a clean compositor, which reproduces the paint limitation
  without prior Chrome content.
  [Chromium at 1.5×](evidence/chromium-dark-150.png) ·
  [Qt at 1.5×](evidence/qt-dark-150-blank.png) KWin chooses the frame palette;
  site dark mode is independent. Browser/WebEngine accessibility trees,
  screen reader interactions, and mixed-output scale changes need focused
  testing. Neither an accessible compositor frame nor a page title is
  proof of accessible content.

## Reproduce

On Arch Wayland, build the decoration without installing it. Use an existing
decoration build with `JADRO_DECORATION_BUILD` if available.

```sh
cmake -S desktop/compositor/decoration -B build/decoration -G Ninja
cmake --build build/decoration
export JADRO_DECORATION_BUILD="$PWD/build/decoration"
tools/spikes/webapp/native-smoke.sh out/webapp/native
QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES=kwin_scripting=true \
  desktop/compositor/decoration/dev/run-nested.sh
```

Use the nested session directory printed by that launcher. Use Chrome for
Testing only in the isolated research profile and download the official
archive into ignored `out/`. This run used 158.0.8127.88 on x86-64. The normal
browser tab in that same binary is the benchmark baseline.
[Chrome for Testing downloads](https://googlechromelabs.github.io/chrome-for-testing/)

```sh
ffmpeg -v error -f lavfi -i testsrc2=size=640x360:rate=30 -t 8 \
  -c:v libvpx-vp9 -deadline realtime -cpu-used 6 -pix_fmt yuv420p out/webapp/clip.webm
session=/run/user/UID/jadro.SESSION
export WAYLAND_DISPLAY="$session/wayland"
export DBUS_SESSION_BUS_ADDRESS="$(cat "$session/bus")"
chrome="$PWD/out/webapp/bin/chrome-linux64/chrome"
tools/spikes/webapp/public-smoke.sh "$session" "$chrome" out/webapp/public
python3 tools/spikes/webapp/bench.py --chrome "$chrome" --clip out/webapp/clip.webm \
  --output out/webapp/fresh-measure > out/webapp/results.jsonl
python3 tools/spikes/webapp/summarize.py out/webapp/results.jsonl
```

For the Qt software-rendering diagnostic, repeat the benchmark with
`QTWEBENGINE_CHROMIUM_FLAGS=--disable-gpu` in that command's environment,
`--engine qt`, and a new output directory. The flag leaves Chromium's
sandbox enabled. To compare the Qt Widgets view, start the loopback fixture
with `--serve-only` and run this in the nested environment.

```sh
g++ -std=c++20 tools/spikes/webapp/WidgetsProbe.cpp \
  $(pkg-config --cflags --libs Qt6WebEngineWidgets) -o out/webapp/qt-widgets
out/webapp/qt-widgets http://127.0.0.1:8765/
```

For Chromium PWA testing, run the benchmark script above with `--serve-only`
in one terminal, then run `node tools/spikes/webapp/pwa-smoke.mjs "$chrome"
http://127.0.0.1:8765` with the companion nested environment. This installs,
launches and removes the local manifest app in a disposable profile. It
does not register the test app in the host application catalog.

For Tauri, the owner needs system build dependencies for Arch, including
`webkit2gtk-4.1` and a working Rust dependency cache or registry. Then run
`cargo run --manifest-path tools/spikes/webapp/tauri/Cargo.toml` against
the same loopback server and nested display. Verify the capability and
sandbox behavior before entering any external origin.
[Tauri Arch prerequisites](https://v2.tauri.app/start/prerequisites/)

See [benchmark methodology](benchmark.md) and [proposed ADR and tickets](proposal.md).
