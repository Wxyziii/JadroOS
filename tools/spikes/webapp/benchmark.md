# Benchmark methodology

Arch Linux in VMware, 8 vCPUs on an Intel Core i9-14900KF host, about 11.6 GiB
guest memory, VMware SVGA II, Mesa 26.3.1, KWin 6.8.3, Qt 6.12.1,
Arch Qt WebEngine package 6.140.0-2 and Chrome for Testing
158.0.8127.88. The test used one 1024×768 nested Wayland output at scale 1,
with the JadroOS decoration and shell. Platform, browser and renderer
background activity were present. The normal Chrome tab and Chrome app mode
use the same binary and flags except the standalone launch flag. Qt uses
the installed WebEngine.

Each run loads the same loopback HTML, with a fixed 700×350 logical-pixel
scrolling area and 320 CSS-pixel video. Browser chrome leaves different
outer viewport dimensions, which are recorded. The clip is a generated
640×360, 30 fps VP9 test pattern. A callback after two animation frames
signals startup. The harness takes a two-second idle CPU sample and a
three-second CPU sample during four seconds of muted video and
programmatic scrolling. The page reports dropped frames and its 95th
percentile animation-frame interval. Those intervals do not measure
input-to-photon latency.

A fresh run starts a new process with a new profile, while a reused run
restarts with the same profile. Neither evicts the operating system cache.
Three pairs per runtime and three three-window trials per runtime were
scheduled. The multi trial uses separate profiles and trees for each
window. Multi-window CPU and memory sum those trees. Video and scrolling
reflect only the last launched window with a completed report. Shared
browser profile/tab reuse is outside this workload, and sum-of-RSS double
counts shared mappings.

The sampler walks `/proc` parent IDs and reads process `stat`, `status`
and `smaps_rollup` where available. The raw data includes process count,
PSS coverage and sandbox flags. Processes that disappear between CPU
snapshots may be undercounted. CPU is one logical CPU at 100%. GPU
utilization was unavailable for meaningful per-runtime comparison.
Chrome logged VA-API initialization failures on the guest. The test did
not compare native vendor binaries, installed PWA performance separately,
or Tauri performance. For this benchmark KWin SSD is common to all
runtimes, so its marginal rule/frame cost is not isolated.

The extracted Chrome for Testing directory measured 413 MiB with
`du -sm`; the downloaded ZIP was about 198 MiB. Arch reports 283.84 MiB
installed for qt6-webengine alone, excluding Qt and transitive dependencies.
These are different accounting boundaries and neither is the size of a
shipped JadroOS application. Tauri/WebKitGTK size remains unmeasured.

See [raw benchmark samples](evidence/benchmark.jsonl) and
[measured medians](evidence/benchmark-summary.md).


## Interpretation

Chrome app mode reduced idle memory relative to the normal Chrome tab in
this fixture. Three independent Chrome app profiles used about 813 MiB
median aggregate PSS versus 950 MiB for three browser profiles, but had
higher observed active CPU. Qt's lower measured PSS and startup marker
do not make the wrapper a viable substitute. The window's Qt WebEngine
content failed to paint reliably even while JavaScript and media counters
advanced. These figures are useful for scoping a follow-up on verified
rendering hardware, not as a claim that Qt presents frames faster.
