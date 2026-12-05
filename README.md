# victory-sweep

Find the best [VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) settings for **your** PC, without sitting there.

It starts the game once per line of a small list, lets each run play from your last save for a few minutes, measures the frame rate with the game's own benchmark, closes it, and moves to the next. At the end you get one table: which settings ran best on your hardware, and the lines to keep them.

Nothing in your saved settings is changed. Every run gets its settings for that run only.

## What comes out

Real result from the PC this was written on (Ryzen 5 5600X, RX 9070 XT, Nobara Linux), in [`results/ryzen-5600x-rx9070xt-nobara`](results/ryzen-5600x-rx9070xt-nobara/results.md):

| # | Settings | RT | Render -> output | Frame gen | Avg FPS | 1% low | VRAM |
|---|---|---|---|---|---|---|---|
| 1 | full detail, no upscaler (before) | on | - | off | 27.5 | 14.0 | 8.9 GB |
| 2 | medium detail, FSR balanced | on | 1505x847 -> 2560x1440 (balanced) | off | 28.8 | 15.6 | 9.0 GB |
| 3 | medium detail, FSR balanced (repeat) | on | 1505x847 -> 2560x1440 (balanced) | off | **29.0** | 16.0 | 8.8 GB |
| 4 | medium detail, FSR balanced, frame generation | on | 1505x847 -> 2560x1440 (balanced) | FSR 3.1 | 16.2 | 9.7 | 9.0 GB |

That last line is why this exists: frame generation looked like the obvious win and it cut the real frame rate almost in half on this card. You only find that out by measuring.

## Linux

You need VIctory-xmem already working (the game starts with `./run.sh play`), plus `python3`.

```
git clone https://github.com/danxoco/victory-sweep
cd victory-sweep
./linux/sweep.sh -r /path/to/VIctory-xmem
```

Close the game first; the sweep refuses to start while it is open. Eight runs of three minutes take about 40 minutes. Leave the PC alone while it works: you get a desktop notification at each run and at the end.

| Option | What it does |
|---|---|
| `-r FOLDER` | where VIctory-xmem lives |
| `-m MINUTES` | minutes measured per run, 2 to 240 (default 3) |
| `-f FILE` | your own list of runs (default `matrix.conf`) |
| `-o 2560x1440` | one output size for every run |
| `-n` | show what would run, start nothing |

Results land in `results/<date>/`: `results.md` (paste it anywhere), `results.csv`, and for each run the benchmark figures and a screenshot.

## Windows

You need VIctory-xmem built for Windows (see its `docs/BUILD.md`) and your own copy's executable. From a normal PowerShell window, not as administrator:

```
git clone https://github.com/danxoco/victory-sweep
cd victory-sweep
powershell -ExecutionPolicy Bypass -File windows\sweep.ps1 -Victory C:\VIctory-xmem -Exe D:\Game\game_scarlett_master.exe
```

Same list, same table. Options: `-Minutes`, `-Matrix`, `-Output 2560x1440`, `-Build release`, `-DryRun`.

**Status of the Windows script:** the logic is tested (settings per run, the score read back, the table, a run that crashes), but against a stand-in for the game, not on a real Windows gaming PC yet. If you run it, please open an issue with what happened, working or not.

## Choosing what to test

`matrix.conf` is the list. One run per line:

```
rt|nort | label shown in the table | settings for this run only
```

- `rt` turns ray tracing on for that run, `nort` turns it off.
- `PRESET=medium` loads `presets/medium.conf` from VIctory-xmem (`potato`, `low`, `medium`, `high`, `ultra`).
- Any setting from VIctory-xmem's `run.conf.default` works, for example `VICTORY_FSR_4K=performance`.
- A line with no settings measures the game exactly as you play it today. Keep one: it is your baseline.

Change one thing per line where you can. Two changes in one line tell you nothing about either.

## How it measures

- The score is the game's own benchmark (`VICTORY_BENCH`): average FPS, 1% low, lowest, highest, VRAM and RAM. The first 60 seconds of every run are left out, so loading does not count.
- Each run loads your last save, so every run sees the same place. Save somewhere busy (downtown, traffic) for honest numbers; an empty beach flatters everything.
- On Linux the table also reads the game's log for the size it really rendered at and whether frame generation really switched on, so a setting that silently did not apply shows up.
- The built-in benchmark normally forces 4K and FSR Quality. On Linux the sweep runs a copy of `run.sh` (`run-sweep.sh`, rebuilt each time from yours) with that one block removed so each run keeps the settings it is given. If a VIctory-xmem update changes `run.sh` in a way the sweep does not recognise, it stops and says so instead of measuring the wrong thing.

## Share your table

Open an issue or a pull request with your `results.md` in `results/<cpu>-<gpu>-<os>/`. The more hardware in here, the less everyone has to guess.

## Licence

MIT. Not affiliated with VIctory-xmem or with the game's publisher. Bring your own legally obtained copy.
