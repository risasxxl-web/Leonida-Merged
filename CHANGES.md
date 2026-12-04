# Changes made to the original source

This repository carries a modified copy of Leonida's Direct3D 12 runtime (the `d3d12` folder of the Leonida
source as downloaded on 1 December 2026, GPL-3.0-or-later). This file is the notice of modification that
section 5 of the GPL asks for.

## 2 December 2026

**Changed file:** `d3d12/crates/leonida-gpu/src/residency.rs` (the exact change is
`merge/patches/merge-01-host-relief.patch`).

**What it does:** host memory relief. When the PC's free memory falls under a threshold (3 GiB by default on a PC
of 32 GiB or less, never on a larger one; `LEONIDA_HOST_RELIEF_MB` sets it in megabytes, `0` turns it off), the
runtime empties its own working set once the scene's load has settled. What is in use comes straight back from
memory; what was written once and never read again goes to the page file and stays there.

**Why:** with the card settings of a 24 GB card, the original build left a 32 GB PC with about 1 GB of free memory
and spent three quarters of a run "under memory pressure", which throttles its own texture work. The numbers
are in `merge/MEASUREMENTS.md`.

**Where it comes from:** the same step has run since 29 November 2026 in a VIctory-Neo-based tree
(https://github.com/risasxxl-web/VIctory-RT is that line of work); it is brought over unchanged apart from the
setting's name. Its two unit tests came with it.

## 2 December 2026, later the same day (package only; `leonida.exe` and `d3d12/` are unchanged)

- Two lighter settings files for a card with 8 GB, `settings-seriess-720p-8gb-card.txt` and
  `settings-seriess-1080p-8gb-card.txt`: the values the original project's `scripts/play-nvidia.ps1` prints for
  the Series S profile with `-Resolution 720` / `-Resolution 1080 -NoFrameGen -NoSmoothMotion -Fullscreen
  -WindowsBarMB 0`. Not run by us.
- `Play.cmd` starts the console profile the settings file names (`LEONIDA_MENU_CONSOLE`); it was fixed to Series X.
- A file named `settings.txt` beside the launchers is used by all of them; `Choose settings - lighter, for an
  8 GB card.cmd` makes one.
- `Prepare shaders (once, before the first play).cmd` no longer stops when `shaders.rpf` is not beside the game's
  `.exe`: it then searches the game's folder, as the original project's script does. A user reported the stop.
- `game-path.txt` may name the game's folder instead of its `.exe`: the launchers then start the largest `.exe`
  in that folder. Before, a folder was taken for the `.exe` and the folder above it for the game's folder (the
  cause of the report above).
- The guide names the Visual C++ runtime the program needs.
- **Saves:** the launchers no longer put saves in a folder of their own (`%LOCALAPPDATA%\leonida-merged\data`),
  where a player's existing saves were not found. They use the folder named in `saves-path.txt`, else the
  runtime's standard place (`%LOCALAPPDATA%\leonida\data`, as the original build), else the package's earlier
  folder when only that one holds saves; and they print which. A user reported it.
- Saves of a VIctory-family build (`%LOCALAPPDATA%\victory\data`) are found too and used where they are; saves
  of another build are copied once to `%LOCALAPPDATA%\leonida-merged\saves-backup` before the first start.
- **Menu size:** `Play.cmd` runs `before-play.ps1`, which writes the picture's size into the game's own settings
  file before each start (`uiResolution`, `resolutionFullscreen`), taken from the original project's
  `scripts/play-nvidia.ps1`. The package had left that step out and menus came out too big (a user's report).
  Added to it: without `LEONIDA_OUTPUT` the console profile's own size is written (not tested).
- **One go:** `Play.cmd` runs `prepare.ps1` before the game starts: every shader is translated, then the
  pipelines earlier sessions drew with are made (`leonida shaders`, `leonida warm --used`), with the check of
  NVIDIA's shader cache files that makes them again after the cache was emptied. It is the precompile step of the
  original project's `scripts/play-nvidia.ps1`; the package had it as two separate files to start by hand
  (`Prepare shaders ...cmd`, `Warm up ...cmd`), which are gone. `Prepare only (without starting the game).cmd`
  does the step alone. Added to it: the pipelines part is left out while no session has written the list of
  pipelines (`leonida warm` ends with an error there), and a note of driver cache files that none of them came
  back for is dropped, so that one emptied cache does not make every later start redo all pipelines.
- **How to quit:** the launchers and the guide told players that closing the launcher's window closes the game.
  That cuts the process off. The runtime saves its pipeline library and the list of pipelines drawn with at the
  end of a run only when the game's own window is closed (Alt+F4; `lifecycle.rs`, `end_title` suspends the game
  as the console does, then saves), and the game writes its settings file when it ends that way (the original
  script's note: "whenever it exits by itself"). This is the likely cause of users' reports of "SHADERS
  COMPILING" every session and of menus that stayed too big; it was not confirmed with them. `Play.cmd` now
  says how to quit, in its window and in its title.
- **Menu size without a settings file:** where the saves folder has no settings file of the game yet,
  `before-play.ps1` puts in a copy of the one another build's folder on the PC has, then writes the size. Where
  there is none anywhere it says so and `Play.cmd` waits for a key. Every start prints what was done.

- **F1 menu:** the menu writes what is chosen in it to a file and expects the start script to apply that file at
  the next start. The launchers never did, so nothing chosen in F1 was kept (reported by two players).
  `_env.cmd` now runs `menu-settings.ps1`, which applies the file over the settings file as the original
  project's `scripts/play-nvidia.ps1` does, with the checks that follow it there (DLSS and DLSS frame generation
  are not in this build and are left off; FSR 3 frame generation only with AMD's DLLs in place). It also clears
  settings left over in the window and names `Play.cmd` as what the menu's "SAVE AND RESTART NOW" starts.
  Tested with a stand-in for the runtime, not in the game.
- **First-start list:** `first-start-pipelines.txt` holds the names (32 hex digits each) of the 3,485 pipelines
  the game drew with on the build PC. `prepare.ps1` adds them to the PC's own list of pipelines to make early, so
  a first session compiles them while the game loads instead of in play. Names only: the files that hold the
  game's own shader and pipeline data stay on the PC that made them. Not tested on a second PC.

## 2 December 2026, the F1 menu saves at once; the compiling count (a new `leonida.exe`)

**Changed files:** `d3d12/crates/leonida-gpu/src/host/menu.rs`, `d3d12/crates/leonida-gpu/src/pipeline/make.rs`,
`d3d12/crates/leonida-gpu/src/pipeline.rs` (the exact change is `merge/patches/merge-02-menu-and-count.patch`;
every changed place is marked `MERGE` in the source).

- **The F1 menu keeps every change at once.** The original menu wrote its file only when SAVE FOR NEXT START or
  SAVE AND RESTART NOW was chosen; a change followed by Esc, F1 or Alt+F4 was lost, which is what two players
  reported as "it doesn't save any settings". Each change is now written to the file as it is made. The marks
  in the menu still show what differs from the start of the run. RESET still empties the file. A unit test
  (`a_change_is_kept_without_save`) checks the file after changes, after RESET and in a run that starts with the
  file applied.
- **"SHADERS COMPILING: n LEFT" counts only what a draw asked for.** The line counted every pipeline queued and
  not made yet, including the ones started at their creation because an earlier session drew with them: hundreds
  at every start and in every newly loaded area, loaded from the pipeline library in the background with nothing
  missing on screen. It now counts the pipelines a draw or dispatch asked for that are not made yet (what the
  picture lacks or waits for). Nothing else about how pipelines are made or waited for changed.
- Not run in the game by us when this was written.

**Package:** `preload-all.ps1` and `Preload ALL shaders once (takes hours).cmd`: every pipeline the game knows is
made once into the graphics driver's cache (`leonida warm` without `--used`, in rounds of 800, on a copy of the
cache, waiting while the game runs). Measured on the build PC: 800 in about 40 s.

## 2 December 2026, the menu only offers what the build does; menus the right size without a settings file

**Changed file:** `d3d12/crates/leonida-gpu/src/host/menu.rs` (in `merge/patches/merge-02-menu-and-count.patch`).

- **F1 menu:** a build without the `dlss` feature (this one) has no DLSS and no DLSS frame generation, and these
  launchers have no Smooth Motion step. The start script drops such a choice, so the menu showed a value that never
  applied, which read as "the menu does not save" (a player chose DLSS, restarted, and the menu showed the game's
  own upscaler again). Those lines now show NOT IN THIS BUILD and do not change; the upscaler skips DLSS. Unit
  test `what_this_build_cannot_do_is_not_offered`. Seen in the game: the lines show so, and a change of the frame
  rate cap made without SAVE was there after Alt+F4 and a new start (Series X profile, and the Series S profile).
- **Package, menu size:** measured on 2 December, the game does NOT write its settings file when it is quit with
  Alt+F4, so a PC that never had one never got one and its menus stayed laid out for 3840x2160. `before-play.ps1`
  now writes a small file with only the menu size where there is none (`LM_NO_SETTINGS_MAKE=1`: not). The game
  started with such a file (Series S profile, 1920x1080) and its menus came out the size of the picture. The
  guides and `Play.cmd` no longer say that Alt+F4 writes the file.
- **Package, F1 step:** `menu-settings.ps1` reports what the game is started with after its checks (it used to
  list the file's values before them, so a dropped DLSS choice read as applied).
- Measured with the Series S profile on the build PC with nothing made yet: the first session compiled about
  1,100 pipelines in its first 2 minutes 40 seconds in the world at 0 to 5 frames a second; the second start
  made about 3,000 before the game (about 10 minutes) and then had none to compile. "Preload ALL shaders" does
  all of them once, ahead.

## 2 December 2026, evening (package only; `leonida.exe` is the same as in `v2026.12.02.9`)

- `preload-all.ps1` ended in a loop: a few pipelines cannot be made on a given card at all ("have no host
  pipeline"; the game leaves them out too), are never counted as made, and were tried again every few seconds.
  A round that tries only those now ends the tool with DONE. Seen on the build PC: 88,569 of 88,576 made, 7 that
  cannot be, DONE in 7 seconds.

## 2 December 2026, evening: upscaler OFF and native render scale in F1

**Changed file:** `d3d12/crates/leonida-gpu/src/host/menu.rs` (in `merge/patches/merge-02-menu-and-count.patch`).

- The render scale line offered only the game's default and lower scales with DLSS-style names ("RENDER SCALE
  (DLSS MODE)", QUALITY, BALANCED, ...), and no way back to 1: a player who picked one could not get native
  resolution back from the menu ("i CANT turn off dlss and i WANT IT OFF"). It is now "RENDER SCALE" with
  "1 = NATIVE (SHARPEST)" first. With the Series X profile the upscaler shows OFF (the game's own upscaling at
  scale 1 does nothing), and STRETCH is not offered there: that experimental path stayed on the loading
  picture with ray tracing on. Unit test `series_x_offers_the_upscaler_off_only`. Seen in the game: OFF and
  1 = NATIVE chosen, Alt+F4, new start, both still shown.
- Package: `menu-settings.ps1` drops a saved STRETCH with the Series X profile and says so. `preload-all.ps1`
  no longer prints a time forecast (one taken from the rounds so far was far off); it shows how many are left.

## 2 December 2026, late (package only; `leonida.exe` as in `v2026.12.02.11`)

- **Crash when switching to Series S in F1:** the Series X settings files set `LEONIDA_OUTPUT=2560x1440`, which
  patches the title's output modes and the memory it reserves for the Series X picture. With the Series S profile
  the title then stops at one of its own checks while starting (int3 at image+0x2219650, "Game Init"), at every
  start, until the F1 file is changed. `menu-settings.ps1` now leaves `LEONIDA_OUTPUT` (and `LEONIDA_OUTPUT_1440`)
  out with the Series S profile and says so. Reproduced on the build PC (crash about 20 s after the first screen),
  and with the change the same start ran into the world at 1920x1080.
- **Very first start:** where the game has no folder in the saves folder yet, `before-play.ps1` makes it (the
  title's ID, 7952987A; `LM_TITLE_ID` names another) and puts the small settings file with the menu size in it,
  instead of telling the player to quit and start again.
- Not established: what makes players' menus too big. On the build PC one of the game's first menu screens looked
  the same with the menu size in its settings file at 2560x1440 and at 3840x2160, and the same again with the
  program made DPI-aware (that change was not kept).

## 2 December 2026, night: Leonida Launcher (package; `leonida.exe` as in `v2026.12.02.11`)

- **`Leonida Launcher.exe`** (source `merge/launcher/LeonidaLauncher.cs`, built with `merge/launcher/build-launcher.cmd`
  by the C# compiler that comes with Windows): one window with PLAY, a SETTINGS page (graphics choice for the card,
  render scale, frame rate limit, frame rate line, full screen, NVIDIA card, ray tracing), a SHADERS page and HELP.
  It runs the package's own scripts (`Play.cmd` and what it calls) with their output in its window; on Windows 10
  it fetches the Direct3D 12 files once by itself. Settings go to the same file the in-game F1 menu writes.
  At every opening it asks GitHub for the latest release; a newer one is downloaded, checked against the SHA-256 in
  its release notes, and put in place (never while the game runs; `game-path.txt`, `saves-path.txt`,
  `settings.txt`, `launcher.ini` are kept). `version.txt` names the version installed. Optional `launcher.ini`:
  `home=` (LM_HOME), `game=`, `close=` (programs closed while the game runs and started again after),
  `waitfor=` (the preload waits while these run), `adapter=`, `name=`, `update=off`.
- Tested on the build PC: the update into a copy of an older install (4 files replaced, the player's files kept),
  and PLAY through to the game with the Series X settings (closing and reopening two programs).

## 2 December 2026, night: everything compiled before the game, in the game's own library (package)

- `preload-all.ps1` filled the graphics driver's own cache from a copy of the cache folder. That cache belongs to
  the exact program file: after an update of `leonida.exe` it was of no use, and the game compiled while playing
  again (measured: 38 of 40 pipelines that compiled slowly in a session after an update had been made by the
  preload). It now puts every pipeline into the game's own pipeline library (`host-pipelines.bin` in the cache
  folder), which the game loads from without compiling and which stays valid across updates of this package
  (a new graphics driver needs it again). Rounds of 8,000; progress inside a round is printed. About 9 GB.
- The launcher's PLAY runs it before every start (seconds when everything is there), with its count in the
  window and a PLAY NOW ANYWAY button; one preload at a time.
- Not yet seen in a game session after a complete run when this was written.
- Then (v2026.12.02.15): PLAY starts the game only when the preload reports everything made (no PLAY NOW ANYWAY);
  a preload running in its own window is ended and goes on in the launcher's. Only a computer where the game has
  never run is let through (the game's list of its pipelines is written by its first run).

## 2 December 2026, night: the launcher checks for updates while it is open (package)

- Every 15 minutes while it is open (`checkminutes=` in `launcher.ini`) the launcher asks GitHub for the latest
  release; a newer one shows a green UPDATE TO vX button (and "update: vX" under the version). It cannot be used
  while the game or the preparation runs. At opening, a newer version is still put in place by itself. "Check for
  updates now" under the version checks at once. Seen on the build PC: the button appeared for an install marked
  one version older.

## 2 December 2026, night: menus the right size on Series X at 1440p; nothing compiled in the game (a new `leonida.exe`)

**Changed files:** `d3d12/crates/leonida-loader/src/hooks.rs` and `d3d12/crates/leonida-gpu/src/pipeline/make.rs`
(the exact change is `merge/patches/merge-03-interface-plane-and-variants.patch`).

- **Menus and HUD the right size at 1440p (Series X).** The game lays its interface out for a 3840x2160 screen; drawn
  into a 2560x1440 picture it came out half again too large. The game has a separate interface layer of its own (the
  one the Series S profile uses, which is why that profile was right). With an output below 4K the runtime now turns
  that layer on at 3840x2160 and the present shrinks it over the picture; the picture itself stays at 2560x1440.
  `LEONIDA_UI_PLANE=0` turns it off. Ported from SlaktarnVI (https://github.com/Slaktarn700/SlaktarnVI,
  GPL-3.0-or-later, `VICTORY_UI_PLANE`, "the HUD at its 4K size below 4K", by Timmybread22); every changed byte is
  checked against the 1.0.2.1 executable before it is written. Seen in the game on the build PC: the game's size
  values read 3840x2160 for the interface and 2560x1440 for the picture; pause menu and Settings screen fit the
  screen.
- **Pipelines made for another screen format are prepared too.** The runtime makes some pipelines again for the
  screen formats a draw actually uses; the game never creates those itself, so they were missing from the list
  the preparation reads and were compiled during play (6 in a 3-minute test, each under a second). They are now
  written to that list, so the preparation before the next start makes them.
- `preload-all.ps1`: DONE only when everything made is also in the game's pipeline library (one run had left
  4,978 made but not stored), and pipelines marked bad only because their process was stopped from outside are
  tried again.

## 3 December 2026: nothing compiled while the game runs (a new `leonida.exe`)

**Changed files:** `d3d12/crates/leonida-gpu/src/pipeline/known.rs`, `pipeline/library.rs`, `pipeline/make.rs`
and `pipeline.rs` (the exact change is `merge/patches/merge-04-no-compiling-in-play.patch`).

- **Pipelines for fading objects are prepared too.** For a draw under the console's sample mask (objects that fade
  in and out with distance) the runtime makes a second form of the title's pipeline, with a pixel shader that
  leaves out the masked pixels. These were never written down, so the preparation before PLAY never made them,
  and every one met in a run was compiled on the drawing thread, one to three seconds each: 26 in three minutes of
  a player's run right after the full preparation ("it STILL compiles"). They are now written down with their
  form, and the preparation makes them and puts them into the game's pipeline library.
- **Nothing the runtime makes for itself is compiled during play any more.** Such a pipeline (the form above, or a
  pipeline made again for another screen format) is loaded from the pipeline library when the preparation made
  it. When it did not (a place never seen before), the draw goes out with the title's own pipeline until the next
  PLAY has made it: for fading objects both levels of detail are then drawn whole while they cross-fade, for a few
  moments, the first time only. `LEONIDA_PLAY_COMPILE=1` compiles them at the draw, as before.
- The "SHADERS COMPILING" count leaves out pipelines that are being loaded from the library (at every start some
  hundreds wait two to three seconds together while the library's file is opened): they are not compiled.
- The log has a line for every pipeline the driver compiled in 50 ms or more, and for every pipeline that took
  300 ms or more to make, so what is compiled during play can be read there.
- Tested on the build PC at the place of the player's save, three runs: the first met 43 such pipelines and
  compiled none of them; the next PLAY made them in 43 s; the third run compiled nothing (no driver compile line,
  the library file not rewritten at its end) and had no frame over 100 ms while walking.

## 3 December 2026, later: Series S above render scale 0.7 (package; `leonida.exe` as in `v2026.12.03.1`)

**Changed files:** `merge/package/menu-settings.ps1`, `merge/package/settings-seriess-1080p-8gb-card.txt`,
`merge/package/README.txt`, `merge/launcher/LeonidaLauncher.cs`.

- **Crash at every start with the Series S profile and a render scale above 0.7.** A player's laptop had render
  scale "Native" (1) saved, and the game stopped at its own check about 6 s after every start (an `int3` in the
  title at image+0x2219650, the same check as the Series S / `LEONIDA_OUTPUT` crash of 2 December). Reproduced on
  the build PC with that laptop's settings: 1, 0.9, 0.8 and 0.75 stopped the game, 0.7 and 0.6667 ran (0.7 with
  the laptop's 16:10 window shape into the opening scene). The Series X profile takes 1 as before. The start
  scripts now start Series S at 0.7 when a higher render scale is chosen (in the settings file, the launcher or
  F1) and say so in the window.
- `settings-seriess-1080p-8gb-card.txt` asked for all 1080 lines (1), which can never have started: it now asks for
  0.7. The launcher's choices say which ones Series S turns into 0.7 and offer 0.7.

## 3 December 2026, night: Darner for ray tracing, DLSS and frame generation; a sharp launcher (package; `leonida.exe` as in `v2026.12.03.1`)

**Added:** `darner/`, the full source of Darner (GPL-3.0-or-later) at its commit `28ef3dd`, with two commits of ours,
and `darner.exe` built from it in the package. This is the notice of modification for it. Changed files:

- **Textures** (`darner/crates/darner-gpu/src/descriptor/host.rs`, `draw.rs`, `host.rs`, `resource.rs`,
  `texture.rs`, `README.md`), after SlaktarnVI (GPL-3.0-or-later): `DARNER_NEUTRAL_ALPHA` (default 127: the grey
  stand-in shown while a texture loads is just under half opaque, so cut-out materials drop it instead of showing
  grey squares); `DARNER_BLANK_RECHECK` (on: a texture still all zeros after its upload is looked at again sooner);
  `DARNER_HELD_PRINT` (on: a host copy filled from other bytes than the title's is uploaded again).
- **Ray tracing on an RTX 3090** (`darner/crates/darner-gpu/src/host.rs` `relay_copy`,
  `darner/crates/darner-gpu/src/host/card_steps.rs` `stage`). With hardware ray tracing on, Darner lost the graphics
  card (device removed, a fault in the commands sent) within seconds in every run on an RTX 3090. Measured on a 205 s
  walk: its launcher's defaults (card steps stage 2, relay fetches on the copy queue) were lost nearly every time;
  either one alone about one run in four to six; stage 1 on the drawing queue held 9 of 9. Now, with ray tracing on
  (`DARNER_HW_RT=1` or `DARNER_BVH_BUILDER=1`), the relay's fetches go to the drawing queue and the card steps are
  held at stage 1. `DARNER_RELAY_COPY_RT=1` and `DARNER_CARD_STEPS_RT=1` give the old behaviour back. Ray tracing
  off: unchanged. Also in these commits: diagnostics only (`DARNER_LAUNCHER` in `play.rs`, host-memory figures in
  `residency.rs`, skip switches in `hwrt.rs`, a kernel device-state watch in `crash.rs` and `host.rs`).

**Package:**

- `Play.cmd`, `Preload ALL shaders once (takes hours).cmd`: with ray tracing, DLSS or frame generation on, the game
  is started with `darner.exe` (`rt-engine.ps1`), else with `leonida.exe` as before.
- `rt-engine.ps1`, `rt-sync.ps1` (new): start `darner.exe` with the shared saves and its own cache under
  `<home>\rt`, carry the shared choices both ways between the two programs' F1 files, fetch NVIDIA's / AMD's files
  through `darner.exe get-dlss` / `get-fsr` when first needed, keep frame generation off with ray tracing (2 of 3
  runs lost the card), and turn FSR 3 on at DLAA on RTX 20 and 30 cards (`DARNER_FSR_FRAMEGEN=1`, as measured).
- `menu-settings.ps1`: carries what was chosen in `darner.exe`'s F1 menu back first.
- `README.txt`: the two programs, their numbers, where the files come from.

**Launcher** (`merge/launcher/LeonidaLauncher.cs`):

- **Sharp at any Windows display scaling.** It told Windows nothing about scaling, so Windows drew it at 100 % and
  stretched the picture (blurry at the default 125 % of a 2560x1440 screen). Now it declares itself DPI-aware and
  scales its layout (`AutoScaleMode.Dpi`).
- SETTINGS: **DLSS** (off, DLAA, Quality, Balanced, Performance, Ultra Performance) and **Frame generation** (off,
  2x), with a line saying which program the next start uses. Saved as `LEONIDA_MENU_DLSS` / `LEONIDA_MENU_FRAMEGEN`
  in the F1 file.
- It counts `darner.exe` as the game running (no update under it), and its preload as a preload.
- Test switch `--snapshot <file.png> [page]`: draws the window off the screen into a picture.

## 4 December 2026: the game did not start with DLSS, frame generation or ray tracing (package; programs unchanged)

- `merge/package/rt-engine.ps1`: Windows PowerShell gives no exit code for a program started with
  `Start-Process -PassThru` unless its handle is taken while it runs. A finished `darner.exe preload` therefore read
  as failed ("ended with code ."), and PLAY stopped with "Not everything is prepared yet, so the game was not
  started" every time, on every PC. The handle is now taken at the start. A player reported it on a laptop.

## 4 December 2026, later: `leonida.exe` rebuilt without the build PC's folder names (source unchanged)

- `leonida.exe` is built again from the unchanged `d3d12/` with the same command, now with `--remap-path-prefix`
  for the build PC's folders (as `darner.exe` already was). The earlier builds carried those folder paths in their
  error and source locations. The shader translator's fingerprint is the same, so what a PC has already prepared
  is kept.

## Added files (not part of the original source)

- `README.md`, `CHANGES.md` (this file), `LICENSE` (a copy of `d3d12/LICENSE`)
- `merge/patches/`: the changes above as patches against the original files
- `merge/launcher/`: the launcher's source and build script
- `merge/package/`: what the download package holds beside `leonida.exe`: launchers, four settings files, the
  original project's `get-d3d12.ps1` (unchanged)
- `merge/MEASUREMENTS.md`: what was measured, and how
- `merge/tools/RunFps.py`: reads the frame-rate lines out of a run's log
- `darner/`: Darner's source with the two changes above (its own README, CREDITS and LICENSE inside)

Nothing else in `d3d12/` was changed, added or removed: only `residency.rs`, `host/menu.rs`, `pipeline/make.rs`,
`pipeline/known.rs`, `pipeline/library.rs` and `pipeline.rs` of `d3d12/crates/leonida-gpu/src/`, and `hooks.rs` of
`d3d12/crates/leonida-loader/src/`.
