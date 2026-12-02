# What was measured, and how

## The test PC and the picture settings

- Intel Core i9-12900K, 32 GB of RAM, GeForce RTX 3090 (24 GB), Windows 10 (19045), a 2560x1440 screen.
- The console's Series X profile, drawn at 2560x1440 with the game's own upscaler and nothing lowered:
  **no DLSS, no frame generation, no dynamic resolution** (`LEONIDA_RENDER_SCALE=1`). The game's ray-tracing
  passes are left out (the runtime's default), motion blur is left in, full screen.
- Animated wallpaper and desktop pet closed for every run (together they took about a quarter of the card).
- Two scenes, loaded from saves: **"prison"** (the prologue, standing at the cell window: the picture does not
  move, the card is the limit) and **"house"** (a house in free roam: more work on the processor side).
- Frame rate = 1000 / the median of the runtime's own five-second lines ("NN.N fps, NN.N ms/frame (NN.N
  preparing ...)") over the stretch named. `merge/tools/RunFps.py` computes it from a log. "Preparing" is the
  processor-side part of a frame that the runtime itself counts. "RAM free" is what Windows reports as free
  physical memory while the scene is on screen.
- Each figure is **one run**. Runs of the same build differ by about half a frame a second.

## 1 December 2026: the original build against an older line, and why the card settings matter

"Neo-based build" is the VIctory-Neo-based tree this work used before (https://github.com/risasxxl-web/VIctory-RT
is that line). "Original" is Leonida's source of 1 December 2026, compiled unchanged.

| Scene | Build and card settings | Frame rate | Median frame | Preparing | Card busy | RAM free |
|---|---|---|---|---|---|---|
| prison | Neo-based build | 25.8 fps | 38.7 ms | 19.8 ms | 96-99 % | 6.8-7.3 GB |
| prison | Original, its own script's card sizes (8-16 GB cards) | 21.8 fps | 45.8 ms | 21.2 ms | 97-100 % | 1.5-1.8 GB |
| prison | Original, 24 GB card sizes | **27.5 fps** | 36.3 ms | 20.1 ms | 93-95 % | 1.1-1.3 GB |
| house | Neo-based build | 23.8 fps | 42.0 ms | 31.2 ms | 98-100 % | 3.6-5.3 GB |
| house | Original, its own script's card sizes | stopped after 270 s: under 1 GB of RAM free | | 27.7 ms | | under 1.5 GB |
| house | Original, 24 GB card sizes | **25.3 fps** | 39.5 ms | 24.5 ms | 54-93 % | 2.0-3.8 GB |

Stretch measured: 240 to 450 s after the start (prison), 240 to 470 s (house).

What the "24 GB card sizes" are: three settings.

```
LEONIDA_CARD_ALL=1
LEONIDA_CARD_BUFFERS_MB=8192
LEONIDA_CARD_WINDOWS_MB=8192
```

With the original script's sizes the runtime's log said it kept 1,606 windows of the game's memory (6,952 MB) "in the
PC's memory alone: the card reads those over the bus". With the three lines above they get a copy in the card's own
memory. That is the whole difference between 21.8 and 27.5 fps, and it is why the original script ran out of RAM in
the house on a 32 GB PC.

## 2 December 2026: the merged build (the original + host memory relief)

During these two runs the PC was being watched over a remote-desktop program, which took 6 to 25 % of the card.

**Prison, the same shot in every run (160 to 220 s after the start):**

| Build | Frame rate | Median frame | Preparing | RAM free at the window |
|---|---|---|---|---|
| Neo-based build | 25.6 fps | 39.0 ms | 19.6 ms | 6.8-7.3 GB |
| Original, 24 GB card sizes | 27.2 fps | 36.8 ms | 20.6 ms | 1.2-1.3 GB |
| **Merged, 24 GB card sizes** | **27.3 fps** | 36.7 ms | 20.8 ms | **5.0-5.2 GB** |

The picture of the merged build was put beside the original's at the same moment: the same.

The memory step ran three times in that run: 85 s after the start, during the load (0.26 GB free before, 3.7 GB
after, a pause of 1.8 s), at 147 s (2.4 to 3.5 GB, 1.4 s) and at 269 s when the scene moved on to new rooms (3.0 to
3.7 GB, 0.9 s). The runtime's own count of seconds "under memory pressure" (when it throttles its texture work)
fell from 248 of 324 to 196 of 325.

**House:** RAM free while playing was 3.7-5.3 GB (original: 2.0-3.8 GB); the memory step ran once, 83 s after
the start (0.8 GB free before, 5.3 GB after, a pause of 2.2 s). **The frame rate of this run is not a fair
measurement:** the PC was in use during it (another program in front for part of the time, the remote-desktop
program and the desktop drawing took up to a quarter of the card). It read 22.2 fps over 240 to 470 s against the
original's 25.3 on an idle PC. It has to be repeated on an idle PC before anything is said about the house.

## What this says

- The merged build is as fast as the original at the prison and leaves about 4 GB more RAM free there.
- It is **not** a large gain in frame rate. The card is 93 to 100 % busy in the prison in every build, so
  shortening the processor side does not show there.
- For a moment during the load of a save the PC still runs nearly out of free memory (0.1 GB in the prison run,
  0.4 GB in the house run) before the first relief; the step acts once the load has settled.
- Each relief is a pause of one to two seconds. It comes at most once a minute, and waits longer each time memory
  runs low again soon after.

## Also tried

- `LEONIDA_CARD_AWAKE=1` (the original's switch that keeps the card from idling), switched on and off every
  15 s inside one house run, 24 turns: worse when on (median frame 43.6-49.0 ms against 36.2-40.4 ms). Left at 0.
- Three other memory savers of the Neo-based build were looked at and not brought over: its split of one very wide
  lighting dispatch (the original already runs such dispatches whole on cards that take them, and said so of the
  RTX 3090), a packing of small per-list buffers (about 37 MB), and letting go of idle textures when the card's
  memory is over 85 % full (it was 65-68 % full here).

## Not tested

- The F1-menu step (`menu-settings.ps1`) and the first-start list: run against a stand-in for the runtime in a
  staged folder (the settings each start hands over, the restart from the menu, a folder name with spaces and
  brackets). Not run with the game.
- Long sessions, the city, driving. Only the two scenes above.
- `LEONIDA_WINDOWS_BAR_MB` (the game's memory in card memory the processor writes to directly). It is 0 in every
  settings file. On the test PC a different build that let worker threads write such memory froze the graphics
  driver; this one was never run.
- Any other card, Windows 11, or a PC with more or less than 32 GB of RAM.
- The Series S profile and the two lighter settings files (`settings-seriess-*-8gb-card.txt`, added later on
  2 December). Their values are what the original project's script prints for that case; nothing was run with
  them. How much memory of the card they need is not known. For scale: the Series X picture with the original
  project's card values used 10.8 GB of the card's memory on the test PC, and 15 to 18 GB with the 24 GB values.
- The prepare step's search of the game's folder when `shaders.rpf` is not beside the `.exe` (the launcher's
  steps were run with a stand-in program; the search itself is the original runtime's).
- `Play.cmd` preparing shaders and pipelines by itself before the game starts (`prepare.ps1`, added later on
  2 December). Its steps were run with a stand-in program, and the two commands were run for real only against
  empty folders. On the test PC the same two commands were run before the measured runs, outside this launcher:
  the shaders took 83 s the first time. How long the pipelines part takes after a session was not timed.
- The package's `Play.cmd` with the real game on a second PC (its steps were run with a stand-in program; the same
  `leonida.exe` and settings were run through a test harness).
- The two unit tests that came with the memory step were not run in this tree (they pass in the tree they come from).
