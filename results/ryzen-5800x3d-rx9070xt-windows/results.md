# Ryzen 7 5800X3D + RX 9070 XT, Windows 11

- **CPU:** AMD Ryzen 7 5800X3D
- **GPU:** AMD Radeon RX 9070 XT 16 GB (driver 32.0.32029.2010)
- **RAM:** 32 GB
- **OS:** Windows 11 Pro
- **Build:** larp v1.1.2-amd
- **Script:** `windows\larp-sweep.ps1`, default list, 2 minutes in the world per run

| # | Settings | Console | In world after | Avg FPS | Lowest 5 s | 99% frame | Longest frame | Draws |
|---|---|---|---|---|---|---|---|---|
| 1 | your settings as they are | series-x | 46 s | **34.3** | 23.3 | 31.7 ms | 101.3 ms | 6182 |
| 2 | upscaler off (the game's own scaling) | series-x | 60 s | 33.8 | 22.3 | 31.6 ms | 87.9 ms | 5517 |
| 3 | 1080p output | series-x | 60 s | 33.7 | 25.0 | 32.8 ms | 276.5 ms | 5762 |
| 4 | FSR performance | series-x | 45 s | 33.2 | **26.2** | 33.8 ms | 544.9 ms | 5206 |
| 5 | FSR quality | series-x | 60 s | 26.6 | 4.8 | 64.1 ms | 1217.7 ms | 6275 |
| 6 | low detail | series-x | 45 s | 32.4 | 22.4 | 34.7 ms | 167.4 ms | 6708 |

Runs 7 to 9 of the list (low detail + FSR performance, frame generation, Series S) were not measured: the sweep was stopped during run 7.

## What it says

- Five of the six runs average within two frames of each other (32.4 to 34.3). Detail level and output resolution barely move the average on this PC.
- FSR performance has the best worst moment (26.2 in its lowest 5 seconds). FSR quality is the one to avoid: 26.6 average with a 1.2 second freeze.
- An earlier pass by hand on the same PC, same day, put frame generation at 30.3 average against 36.6 without it. It costs real frames here too.

Raw numbers: [`results.csv`](results.csv).
