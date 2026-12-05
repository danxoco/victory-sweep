## victory-sweep results

- **CPU:** AMD Ryzen 5 5600X 6-Core Processor
- **GPU:** AMD Radeon RX 9070 XT (RADV GFX1201), 16 GB
- **RAM:** 31 GB
- **OS:** Nobara, kernel 7.3.7-201.nobara.fc44.x86_64
- **VIctory-xmem:** b581f7e (2026-12-04)

| # | Settings | RT | Render -> output | Frame gen | Avg FPS | 1% low | VRAM |
|---|---|---|---|---|---|---|---|
| 1 | full detail, no upscaler (before) | on | - | off | 27.5 | 14.0 | 8.9 GB |
| 2 | medium detail, FSR balanced | on | 1505x847 -> 2560x1440 (balanced) | off | 28.8 | 15.6 | 9.0 GB |
| 3 | medium detail, FSR balanced (repeat) | on | 1505x847 -> 2560x1440 (balanced) | off | **29.0** | 16.0 | 8.8 GB |
| 4 | medium detail, FSR balanced, frame generation | on | 1505x847 -> 2560x1440 (balanced) | FSR 3.1 | 16.2 | 9.7 | 9.0 GB |

**Best on this PC: #3 medium detail, FSR balanced (repeat)** - 29.0 FPS average, 16.0 FPS 1% low.

To keep it, put these lines in `run.conf`:

```
VICTORY_OUTPUT=2560x1440
VICTORY_FULLSCREEN_RES=2560x1440
VICTORY_PRESET=medium
VICTORY_FSR_4K=balanced
VICTORY_BVH_BUILDER=1
```

Avg FPS and 1% low are the game's own benchmark figures (first 60 s left out). Measured with [victory-sweep](https://github.com/danxoco/victory-sweep).
