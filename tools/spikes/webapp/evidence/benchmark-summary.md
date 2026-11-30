# Local benchmark medians

RSS and PSS are MiB. CPU percentages are relative to one logical CPU.
Startup is milliseconds to the page's two-frame ready marker.

| Engine | Trial | n | Startup ms | Idle RSS | Idle PSS | Idle CPU % | Active CPU % | Video dropped/total | Scroll rAF p95 ms |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| browser | fresh | 3 | 299.9 | 1628.9 | 454.3 | 9.9 | 14.2 | 7.0/125.0 | 39.9 |
| browser | reused | 3 | 288.5 | 1414.9 | 430.8 | 8.3 | 22.1 | 0.0/125.0 | 16.6 |
| browser | multi | 3 | — | 4853.2 | 950.3 | 28.9 | 45.1 | 7.0/125.0 | 40.0 |
| app | fresh | 3 | 302.7 | 1435.6 | 400.2 | 6.4 | 20.2 | 0.0/125.0 | 13.5 |
| app | reused | 3 | 241.6 | 1229.5 | 376.8 | 4.9 | 20.8 | 0.0/125.0 | 15.6 |
| app | multi | 3 | — | 4313.4 | 813.1 | 15.0 | 65.7 | 0.0/125.0 | 13.5 |
| qt | fresh | 3 | 230.3 | 506.4 | 249.2 | 1.0 | 18.6 | 3.0/125.0 | 33.4 |
| qt | reused | 3 | 222.7 | 502.0 | 247.8 | 0.5 | 20.9 | 1.0/125.0 | 33.3 |
| qt | multi | 3 | — | 1500.8 | 471.2 | 1.0 | 38.9 | 35.0/125.0 | 66.6 |
