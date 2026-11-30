# Local benchmark medians

RSS and PSS are MiB. CPU percentages are relative to one logical CPU.
Startup is milliseconds to the page's two-frame ready marker.

| Engine | Trial | n | Startup ms | Idle RSS | Idle PSS | Idle CPU % | Active CPU % | Video dropped/total | Scroll rAF p95 ms |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| qt | fresh | 3 | 223.1 | 488.9 | 235.6 | 0.0 | 16.9 | 18.0/124.0 | 50.1 |
| qt | reused | 3 | 225.6 | 488.4 | 237.9 | 1.0 | 16.6 | 21.0/124.0 | 50.0 |
| qt | multi | 3 | — | 1459.2 | 447.0 | 2.5 | 55.0 | 10.0/124.0 | 33.4 |
