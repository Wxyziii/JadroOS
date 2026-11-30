#!/usr/bin/env python3
import json
from pathlib import Path
from statistics import median
import sys

records = [json.loads(line) for line in Path(sys.argv[1]).read_text().splitlines()]
print("# Local benchmark medians\n")
print("RSS and PSS are MiB. CPU percentages are relative to one logical CPU.")
print("Startup is milliseconds to the page's two-frame ready marker.\n")
print("| Engine | Trial | n | Startup ms | Idle RSS | Idle PSS | Idle CPU % | Active CPU % | Video dropped/total | Scroll rAF p95 ms |")
print("|---|---|---:|---:|---:|---:|---:|---:|---:|---:|")
for engine in ("browser", "app", "qt"):
    for label in ("fresh", "reused", "multi"):
        rows = [r for r in records if r["engine"] == engine and label in r["label"]]
        if not rows:
            continue
        def mid(values):
            return f"{median(values):.1f}"
        groups = [r["windows"] for r in rows]
        page = [group[-1]["page"] for group in groups if group[-1]["page"]]
        startup = mid(g[0]["startup_ms"] for g in groups) if label != "multi" else "—"
        pss = mid(sum(w["idle"]["pss_kib"] for w in g) / 1024 for g in groups)
        rss = mid(sum(w["idle"]["rss_kib"] for w in g) / 1024 for g in groups)
        idle = mid(sum(w["cpu_idle_pct"] for w in g) for g in groups)
        active = mid(sum(w["cpu_active_pct"] for w in g) for g in groups)
        video = f"{mid(p['dropped'] for p in page)}/{mid(p['frames'] for p in page)}"
        scroll = mid(p["rafP95ms"] for p in page if p["rafP95ms"] is not None)
        print(f"| {engine} | {label} | {len(rows)} | {startup} | {rss} | {pss} | {idle} | {active} | {video} | {scroll} |")
