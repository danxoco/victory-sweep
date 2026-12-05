## victory-sweep results

- **CPU:** AMD Ryzen 5 5600X 6-Core Processor
- **GPU:** AMD Radeon RX 9070 XT (RADV GFX1201), 16 GB
- **RAM:** 31 GB
- **OS:** Nobara, kernel 7.3.7-201.nobara.fc44.x86_64
- **VIctory-xmem:** b581f7e (2026-12-04)

| # | Settings | RT | Render -> output | Frame gen | Avg FPS | 1% low | VRAM |
|---|---|---|---|---|---|---|---|
| 1 | your settings as they are | off | 1505x847 -> 2560x1440 (balanced) | off | 29.1 | 16.3 | 9.0 GB |
| 2 | medium detail, FSR balanced | off | 1505x847 -> 2560x1440 (balanced) | off | 29.4 | 18.2 | 8.7 GB |
| 3 | medium detail, FSR balanced, RT | on | 1505x847 -> 2560x1440 (balanced) | off | 27.3 | 14.3 | 9.1 GB |
| 4 | medium detail, frame generation | off | 1505x847 -> 2560x1440 (balanced) | FSR 3.1 | 18.5 | 10.1 | 9.1 GB |
| 5 | high detail, FSR quality | off | 1706x960 -> 2560x1440 (quality) | off | 29.2 | 16.2 | 9.8 GB |
| 6 | high detail, FSR balanced | off | 1505x847 -> 2560x1440 (balanced) | off | 28.8 | 13.2 | 9.5 GB |
| 7 | low detail, FSR performance | off | 1280x720 -> 2560x1440 (performance) | off | **29.9** | 25.2 | 7.8 GB |
| 8 | potato detail, FSR performance | off | 1280x720 -> 2560x1440 (performance) | off | 29.8 | 21.8 | 7.9 GB |

**Best on this PC: #7 low detail, FSR performance** - 29.9 FPS average, 25.2 FPS 1% low.

To keep it, put these lines in `run.conf`:

```
VICTORY_PRESET=low
VICTORY_FSR_4K=performance
VICTORY_LOD_SCALE=0.10
VICTORY_SMALL_CULL=12.0
VICTORY_VEHICLE_LOD_BIAS=2.5
VICTORY_LOW_SHADOWS=768
VICTORY_SHADOW_CASCADES=1
VICTORY_SHADOW_DIST=low
VICTORY_GRASS_SHADOWS=0
VICTORY_SHADOW_EXTRAS=0
VICTORY_LOW_VOLUMETRIC=1
VICTORY_VOLUMETRIC_QUALITY=1
VICTORY_TREE_QUALITY=1
VICTORY_TREE_TESS=0
VICTORY_FOLIAGE_TIER=0
VICTORY_TESS_LOW=1
VICTORY_ITER_TIER=0
VICTORY_WORLD_DIST_SCALE=0.35
VICTORY_FSR_4K=performance
VICTORY_FIDELITYFX_FRAMEGEN=0
VICTORY_BVH_BUILDER=0
```

Avg FPS and 1% low are the game's own benchmark figures (first 60 s left out). Measured with [victory-sweep](https://github.com/danxoco/victory-sweep).
