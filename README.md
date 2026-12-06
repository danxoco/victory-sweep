# victory-sweep

Find the best [VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) settings for **your** PC, without sitting there.

It starts the game once per line of a small list, lets each run play from your last save for a few minutes, measures the frame rate with the game's own benchmark, closes it, and moves to the next. At the end you get one table: which settings ran best on your hardware, and the lines to keep them.

Nothing in your saved settings is changed. Every run gets its settings for that run only.

## What comes out

Real result from the PC this was written on (Ryzen 5 5600X, RX 9070 XT, Nobara Linux), in [`results/ryzen-5600x-rx9070xt-nobara`](results/ryzen-5600x-rx9070xt-nobara/results.md):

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

Best here: **#7, low detail with FSR performance** - 29.9 FPS average and a 25.2 FPS 1% low. This is run 7 as it was measured:

![Run 7: low detail, FSR performance](results/ryzen-5600x-rx9070xt-nobara/best-run-7.jpg)

Two things you only find out by measuring:

- Frame generation looked like the obvious win and it cut the real frame rate by more than a third on this card (run 4: 18.5 against 29.4).
- Seven of the eight runs average within about one frame of 30, so the average alone tells you little. The 1% low is what separates them: 25.2 on low detail against 13.2 on high. That is the difference between smooth and stuttering.

The first four runs made on this PC (ray tracing on) are kept in [`first-4-runs`](results/ryzen-5600x-rx9070xt-nobara/first-4-runs/results.md).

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

There are two Windows builds around, and each has its own script. Run them from a normal PowerShell window (not as administrator) with the game closed.

### The "larp" build - tested on a real PC

Real result (Ryzen 7 5800X3D, RX 9070 XT, 32 GB, Windows 11), in [`results/ryzen-5800x3d-rx9070xt-windows`](results/ryzen-5800x3d-rx9070xt-windows/results.md):

| # | Settings | Avg FPS | Lowest 5 s | Longest frame |
|---|---|---|---|---|
| 1 | your settings as they are | **34.3** | 23.3 | 101 ms |
| 2 | upscaler off | 33.8 | 22.3 | 88 ms |
| 3 | 1080p output | 33.7 | 25.0 | 277 ms |
| 4 | FSR performance | 33.2 | **26.2** | 545 ms |
| 5 | FSR quality | 26.6 | 4.8 | 1218 ms |
| 6 | low detail | 32.4 | 22.4 | 167 ms |

You need Larp already working and started once, so its settings file exists. Then:

```
git clone https://github.com/danxoco/victory-sweep
cd victory-sweep
powershell -ExecutionPolicy Bypass -File windows\larp-sweep.ps1 -Larp C:\path\to\Larp
```

Nine runs of two minutes take about 35 minutes. The game window opens and closes by itself; leave the PC alone meanwhile.

| Option | What it does |
|---|---|
| `-Larp FOLDER` | the Larp folder (the one with `bin\larp.exe`) |
| `-Minutes N` | minutes measured in the world per run, 1 to 60 (default 2) |
| `-Matrix FILE` | your own list of runs (default `windows\larp-matrix.conf`) |
| `-WorldWait N` | minutes a run may take to reach the world (default 4; raise it right after an update, while shaders build) |
| `-DryRun` | show what would run, start nothing |

What it does that a test by hand usually gets wrong:

- **It really starts the game.** The title screen waits for a button. The script has Larp press it itself, so it does not matter which window is in front. Key presses sent from outside never reached the game here.
- **Only the open world counts.** A menu draws under 100 things a frame at 60 FPS, which flatters every setting. A sample is scored only when the frame has more than 2000 draws. A run that never gets there is reported as such, not scored.
- **Your settings come back.** Each run writes its values into the game's `settings.ini` and the file is restored after every run, also when you stop with Ctrl+C. If the window is killed outright, the original is still beside it as `settings.ini.sweep-backup`.

The list is `windows\larp-matrix.conf`, one run per line:

```
x|s | label shown in the table | settings for this run only, separated by ;
```

`x` shows the game an Xbox Series X, `s` a Series S (lighter). Any key of `settings.ini` works. `stream_budget=3000` sets the texture budget in MB.

Each run also saves a picture of the game window. Look at the pictures before you share them: on a scaled display they can catch part of your desktop.

### VIctory-xmem on Windows - not tested on a real PC

You need VIctory-xmem built for Windows (see its `docs/BUILD.md`) and your own copy's executable:

```
powershell -ExecutionPolicy Bypass -File windows\sweep.ps1 -Victory C:\VIctory-xmem -Exe D:\Game\game_scarlett_master.exe
```

Same list as Linux (`matrix.conf`), same table. Options: `-Minutes`, `-Matrix`, `-Output 2560x1440`, `-Build release`, `-DryRun`. Its logic is tested against a stand-in for the game only. If you run it, please open an issue with what happened, working or not.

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
