# Leonida, merged build

Leonida's Direct3D 12 runtime (its source of 1 December 2026) with one addition, **host memory relief**, plus
settings sized for a 24 GB graphics card and a launcher. GPL-3.0-or-later. **No game files are here; you need your
own copy of the game.**

This is not the Leonida project and does not speak for it. It is a modified copy, published as the licence asks,
with every change listed in [CHANGES.md](CHANGES.md).

## Download

- **Ready to run (Windows, 64-bit):**
  https://github.com/risasxxl-web/Leonida-Merged/releases/latest/download/leonida-merged-win64.zip
- **Source of exactly that build:** this repository at the release's tag
  (https://github.com/risasxxl-web/Leonida-Merged/releases/latest).

## What you get, in numbers

Measured on one PC (i9-12900K, 32 GB RAM, RTX 3090 24 GB, Windows 10) at the console's Series X profile, native
2560x1440, **no DLSS, no frame generation, no dynamic resolution**. One run each; details, method and what is not
tested are in [merge/MEASUREMENTS.md](merge/MEASUREMENTS.md).

| Test scene: standing at the cell window in the prologue | Frame rate | RAM left free |
|---|---|---|
| The original build with its own script's card settings (sized for 8-16 GB cards) | 21.8 fps | 1.5-1.8 GB |
| The original build with the 24 GB card settings from this repository | 27.2-27.5 fps | 1.1-1.3 GB |
| **This merged build with the 24 GB card settings** | **27.3 fps** | **5.0-5.2 GB** |

Read it plainly:

- On a 24 GB card the gain in frame rate comes from **three settings lines**, not from new code: they put the game's
  memory in the card's own memory, where the original script (written for smaller cards) leaves it in the PC's
  memory for the card to read over the bus.
- The **code change** does not make it faster. It gives memory back to the PC, so a 32 GB PC keeps about 5 GB free
  where it had about 1 GB. With the original script's settings the original build ran out of RAM in a second test
  scene (a house in free roam) on this PC.
- It is not a big jump in speed. The graphics card is 93 to 100 % busy in the test scene in every build measured.
- The second scene's frame rate with the merged build is **not measured yet** (the PC was in use during that run).

## Ray tracing, DLSS and frame generation: the second program (since v2026.12.03.3)

The package also holds `darner.exe`, a build of **Darner** (GPL-3.0-or-later, the same family of runtimes; its full
source with our changes is in [darner/](darner/)). The launcher starts the game with it when ray tracing, DLSS or
frame generation is on (its SETTINGS page, or F1), and with `leonida.exe` when all three are off.

Same PC, Series X profile, native 2560x1440, same save and place, 90 s standing, 3 December 2026:

| | leonida.exe, no ray tracing | darner.exe, no ray tracing | leonida.exe, ray tracing | darner.exe, ray tracing |
|---|---|---|---|---|
| Frame rate (median) | **22.4 fps** | 18.3 fps | 9.3 fps | **17.6 fps** |
| Graphics card memory used | 11.8 GB | 15.9 GB | 12.6 GB | 16.5 GB |
| PC memory used | 17.7 GB | 20.1 GB | 16.5 GB | 20.7 GB |
| Textures still waiting to load | about 25,000 | about 230 | about 27,000 | about 230 |

- `leonida.exe` does ray tracing in software (the game's own traversal, translated); `darner.exe` hands it to the
  card's ray tracing hardware (DXR 1.1).
- **Fixed here: Darner's hardware ray tracing lost the graphics card on an RTX 3090**, within seconds, in every run
  (6 of 6). Two of its speed steps clashed with ray tracing on that card: the title's buffer copies done on the card,
  and fetches on the card's separate copy queue. With ray tracing on, both now go the safe way (stage 1, drawing
  queue); with it off nothing changes. Afterwards 9 of 9 runs held (205 s walking each). The change is in
  [CHANGES.md](CHANGES.md).
- **DLSS** needs an NVIDIA RTX card (`leonida.exe`'s own DLSS does not work with the Series X profile).
  **Frame generation** (twice the frames shown) is AMD's FSR 3 on RTX 20 and 30 cards, NVIDIA's on RTX 40 and later,
  and runs with DLSS on (DLAA, native resolution, at least). Without ray tracing: 16.9 game frames a second, 31.6
  shown, at DLAA. **With ray tracing it lost the card in 2 of 3 runs, so it stays off with ray tracing.**
- NVIDIA's and AMD's files for these are not in this repository or the download: `darner.exe` fetches them once from
  their makers' own GitHub when they are first needed.

## How to run it

A graphics card with less than 24 GB: read [Which settings file](#which-settings-file) before step 4.

1. Download the zip above and unpack it anywhere outside a synced folder (OneDrive, Dropbox).
2. Copy `game-path.example.txt` to `game-path.txt` and put the full path of your game's `.exe` on its first line
   (the full path of the folder that holds it works too).
3. **Windows 10 only:** start `Get D3D12 (Windows 10 only).cmd` once. It fetches Microsoft's newer Direct3D 12
   runtime (about 22 MB, from Microsoft's package on nuget.org, checked against a known hash and Microsoft's
   signature). Windows 11 has it already.
4. Start `Play.cmd`. That is the only button you need: before the game starts it gets the game's shaders and
   pipelines ready by itself (minutes the very first time, seconds after), then starts the game.
5. **Quit with Alt+F4 in the game.** Do not close the black window (next section).

`F1` opens the runtime's menu (what you choose there is kept: see below), `F3` its numbers panel.

## How to quit (it matters)

Press **Alt+F4 in the game**, or close the game's own window, and give it a few seconds. Only then does the game
save the pipelines it compiled.

Do **not** close the black `Play.cmd` window while the game runs. That cuts the game off before it saves, and
then "SHADERS COMPILING" comes back every session for places you have already been. (Earlier versions of this
guide said Alt+F4 also makes the game write its settings file. It does not: see "Menus too big or too small".)

Earlier downloads of this package said that closing the black window closes the game. It does, the wrong way.

## Stutter: what is made before the game starts

`Play.cmd` does all of it at every start, in one go (it is the precompile step of the original project's
`scripts/play-nvidia.ps1`):

- **Shaders.** Every shader of the game is translated into the cache: minutes the first time on a PC (it uses the
  whole processor), seconds at later starts. It reads `shaders.rpf` beside the game's `.exe`; without that file
  the whole folder of the game is searched at every start, which is slower.
- **Pipelines.** The game creates tens of thousands of them and draws with a few thousand. Which ones a place
  needs is known only once the game has drawn that place on your PC. The ones earlier sessions drew with are made
  before the game starts. So the first visit to a place stutters once, and later sessions do not in the places
  you have been. After a new graphics driver, or when the driver's shader cache was emptied, they are made again
  (minutes). After a long session in new places this part can take ten minutes (on the test PC: 2,004 pipelines
  in 6 minutes, then 4 more to store them).
- This only works if the game was quit with Alt+F4 ([How to quit](#how-to-quit-it-matters)): a game that was
  cut off did not save what it compiled, nor the list of what it drew with.

NVIDIA cards: set **Shader Cache Size** to **Unlimited** in the NVIDIA Control Panel (Manage 3D settings). The
driver keeps pipelines in files of at most that size (4 GB unless raised). A full one keeps nothing new, and the
game then makes everything again while it runs. `Play.cmd` says so when it sees a full one.

`Prepare only (without starting the game).cmd` does the same without starting the game, to get it done ahead of
time. `LM_NO_PREPARE=1` before `Play.cmd` leaves the step out (`LM_NO_WARM=1`: only the pipelines part).

### The line "SHADERS COMPILING: ... LEFT"

The game's graphics programs are written for the console's chip. Your graphics driver has to build each
combination the game draws with (a "pipeline") for your card before the game can draw with it. The line at the top
of the picture shows while something the game is drawing is still being built, and the number is how many (since
the third version of 2 December only those; before, it also counted the saved pipelines loaded in the background
at every start and in every new area, with nothing missing on screen). It shows when you come to something the
game has not drawn on your PC before, unless the preload below has made it already.

### All of them ahead, once: `Preload ALL shaders once (takes hours).cmd`

The game knows about 88,600 pipelines; `Play.cmd` makes the ones earlier sessions drew with. This file makes every
one of them, once, into your graphics driver's cache (`leonida warm` without `--used`, in rounds of 800, on a copy
of the cache; the game's own cache is only read). Start the game once with `Play.cmd` first (that is when the
game's list is written), quit with Alt+F4, then start it. It shows how many are made and how many are
left (no time forecast: rounds differ a lot in length). Low priority; it waits while the game runs; close it
whenever you like and it goes on where it was. Run it again after a new graphics driver.

**The first-start list** (`first-start-pipelines.txt`): the names of the 3,485 pipelines the game drew with on the
PC this package is made on (Series X profile, the hours played there; names only, nothing of the game's own).
`Play.cmd` adds them to your PC's list. On a PC that never ran the game they are then compiled while the game
loads the first time (minutes longer, the top line counts them down) instead of in the middle of play; from the
second start on they are made before the game starts. Not tested on a second PC, and how many of them the
Series S profile uses is not known. `LM_NO_FIRST_LIST=1` before `Play.cmd` leaves it out.

## The F1 menu: what you choose there is kept now

Every change in the F1 menu is saved the moment it is made, to
`%LOCALAPPDATA%\leonida-merged\leonida-settings.txt` (the menu's bottom line says SAVED). The original menu wrote
that file only when `SAVE FOR NEXT START` was chosen, so a change followed by Esc or Alt+F4 was lost; and earlier
downloads of this package never applied the file at all. `Play.cmd` applies it at every start, over the settings
file (`menu-settings.ps1`, taken from the original project's start script), and prints
`Settings saved in the F1 menu are applied: ...`. Lines marked LIVE act at once, the others from the next start.

- `SAVE AND RESTART NOW` starts the game again with the changes.
- `RESET ALL TO PLAY DEFAULTS` drops everything saved there. `LM_NO_MENU_FILE=1` before `Play.cmd` leaves the
  saved choices out for one start.
- Not in this build: DLSS and DLSS frame generation (a choice of them is left off, and the window says so).
  FSR 3 frame generation needs AMD's two FidelityFX DLLs in `amd-sdk\FidelityFX\bin` in the package folder.
  `SMOOTH MOTION` does nothing here.
- Series X with `UPSCALE` set to stretch is experimental in the runtime (the world comes out unlit).

Tested with a stand-in for the runtime, not in the game.

## Your saves

The launchers use the saves you already have, where they are, and say at each start which folder that is. The
order:

1. the folder named on the first line of `saves-path.txt` beside `Play.cmd`, if you make that file (see
   `saves-path.example.txt`). Use it when your saves are somewhere else, for example with another build that
   keeps its own folder: name that build's data folder (the folder that holds one folder per game, with `saves`
   inside it; pointing at one of those two works too);
2. the first of these that holds saves: `%LOCALAPPDATA%\leonida\data` (the runtime's standard place, the
   original build's saves), `%LOCALAPPDATA%\victory\data` (where builds of the VIctory family keep saves),
   `%LOCALAPPDATA%\leonida-merged\data` (this package's own place in its first downloads); and if none does,
   the runtime's standard place.

The folder is used where it is, so the same saves show up in the build they come from. When the folder is another
build's (the VIctory one, or one you named), `Play.cmd` first copies its saves once to
`%LOCALAPPDATA%\leonida-merged\saves-backup`, as a way back. Whether a save written by this build still loads in
another build was not tested.

**Shaders of another build cannot be used.** Translated shaders and pipelines fit only the build that made them
(the original project's own script keeps a cache of its own for that reason), so this build translates the game's
shaders once, into `%LOCALAPPDATA%\leonida-merged\cache` (about 2 GB). Your other build's cache is not touched.

## Menus too big or too small

The game lays out its menus for the size written in its own settings file (`storage\settings\settings.xml` in
the saves folder). `Play.cmd` writes the size of the picture in use into that file before each start, as the
original project's script does; the first file is kept beside it as `settings.xml.original`. The first downloads
of this package left that step out, and every menu came out half again too big at 2560x1440.

The game does **not** write that file when it is quit with Alt+F4 (measured on 2 December 2026: a file kept its
time through an Alt+F4 quit, and a PC without one still had none afterwards). So a PC that never had the file
never got one, and its menus stayed laid out for 3840x2160 ("all GUI/Menu are too big"). Where the saves folder
has none, `Play.cmd` now takes a copy of the one another build on the PC has (same console profile), or else
writes a small file with only the menu size in it. The game started with such a file (Series S profile,
1920x1080) and its menus came out the size of the picture. Only on the very first start ever, before the game
has made its folder on the PC, are the menus too big for that session. `Play.cmd` prints one line
at every start that says what it did (`Menu size: ...`); if menus are still too big, that line and the
`Saves are read from and written to:` line say why.

A build that shares the saves folder sees the size too. `LM_KEEP_MENU_SIZE=1` before `Play.cmd` leaves the file
alone.

## Which settings file

Everything is set through `LEONIDA_*` environment variables; a settings file is one `NAME=VALUE` per line and
`Play.cmd` reads it.

| File | For |
|---|---|
| `settings-seriesx-1440p-24gb-card.txt` | Series X profile, 2560x1440, a card with 24 GB (measured on an RTX 3090). Used when you choose nothing. |
| `settings-seriesx-1440p-8-to-16gb-card.txt` | the same picture with the original project's own card values, for cards with 8 to 16 GB. On the test PC it used 10.8 GB of the card's memory, so it is too much for a card with 8 GB. |
| `settings-seriess-720p-8gb-card.txt` | **lighter**: Series S profile (a 1920x1080 picture) drawn at 720 lines and enlarged by the game's own upscaler, motion blur left out. For a card with 8 GB. **Not tested here.** |
| `settings-seriess-1080p-8gb-card.txt` | the same drawn at all 1080 lines: sharper, heavier. **Not tested here.** |

**To choose one,** copy it to a file named `settings.txt` beside `Play.cmd`: every `.cmd` file then uses it (delete
`settings.txt` to go back). `Choose settings - lighter, for an 8 GB card.cmd` does that copy for the 720-line
file. Setting `LM_SETTINGS` to a file's full path before starting a `.cmd` file works too. The file's
`LEONIDA_MENU_CONSOLE` line (`series-x` or `series-s`) is the console profile `Play.cmd` starts the game with.

The two Series X files differ only in `LEONIDA_CARD_ALL`, `LEONIDA_CARD_BUFFERS_MB` and `LEONIDA_CARD_WINDOWS_MB`.
Too little on a big card and the card reads the game's memory over the bus, which is slow. Too much on a small
card and the card runs out of memory. Nothing between 16 and 24 GB was measured.

The two lighter files hold the values the original project's own script (`d3d12/scripts/play-nvidia.ps1`) prints
for `-Resolution 720` and `-Resolution 1080` without DLSS and frame generation. They were written without running
them: no frame rate, no memory figure and no picture check exists for them. On a laptop with two graphics chips add
the line `LEONIDA_ADAPTER=NVIDIA` (any part of the card's name) so the runtime does not start on the built-in chip.

Other lines you may want to change:

| Setting | Meaning |
|---|---|
| `LEONIDA_OUTPUT=2560x1440` | the size of the picture; set it to your screen |
| `LEONIDA_FULLSCREEN=1` | `0` for a window |
| `LEONIDA_HOST_RELIEF_MB` | not in the files (default: 3072 on a PC of 32 GB or less, off on a larger one). The free memory, in MB, under which the runtime gives memory back. `0` turns the step off and you have the original build's behaviour. |
| `LEONIDA_WINDOWS_BAR_MB=0` | leave at 0 unless you know your PC: never run on the test PC, see the measurements file |

The original project documents every other switch in [d3d12/docs/switches.md](d3d12/docs/switches.md) and
[d3d12/README.md](d3d12/README.md). Its scripts for DLSS and frame generation are in `d3d12/scripts`; nothing here
was measured with them.

## Known problems

- `leonida.exe` needs Microsoft's Visual C++ Redistributable (2015-2022, x64). Most PCs with games on them have
  it; if Windows says `VCRUNTIME140.dll` or `VCRUNTIME140_1.dll` was not found, install it from Microsoft's site.
- For a moment while a save loads, the PC can still run nearly out of free memory before the memory step acts.
  Close browsers and other large programs before a session on a 32 GB PC.
- Each time the memory step acts, the game pauses for one to two seconds. It acts at most once a minute.
- Animated wallpapers and desktop pets cost real frame rate (about a quarter of the card on the test PC). Close them.
- Only two scenes were tested, for minutes, not hours. The city, driving and long sessions are untested.
- Everything the original project lists as wrong in the picture still applies; see its README.

## Build it yourself

You need Rust (the version in `d3d12/rust-toolchain.toml`) and the Visual Studio C++ build tools.

```powershell
cd d3d12
cargo build --profile diag --locked -p leonida --features diagnostics,mimalloc
```

The result is `d3d12\target\diag\leonida.exe`: put it in place of the one in the package. This is the build the
original project's `scripts\build-nvidia.ps1` makes when DLSS is left out, and it is how the release here was made.

## What is in this repository

| Path | What |
|---|---|
| `d3d12/` | the runtime's full source: the original of 1 December 2026 with the one change |
| `darner/` | the full source of the package's `darner.exe`: Darner as of its commit `28ef3dd`, with two changes of ours (textures, ray tracing on an RTX 3090; [CHANGES.md](CHANGES.md)) |
| `CHANGES.md` | the change, in words |
| `merge/patches/` | the change as a patch against the original file |
| `merge/package/` | the launchers, settings files and notes that go into the download beside `leonida.exe` |
| `merge/MEASUREMENTS.md` | every number above, how it was taken, what was tried and dropped, what is untested |
| `merge/tools/RunFps.py` | reads the frame-rate lines from a log (`set LM_LOG=1` before `Play.cmd` to get one) |

## Credits and licence

All of the runtime is the work of the Leonida project and of the projects it grew from. Its own README names them:
Marvisak/VIctory (the original), trustno1-coder/VIctory-NVIDIA and the forks credited in
[d3d12/README.md](d3d12/README.md), which is kept here unchanged. The memory step added here was first written for
a VIctory-Neo-based tree (https://github.com/risasxxl-web/VIctory-RT); it and this repository's notes and
launchers were written with AI assistance (Claude Code) and measured on the PC described above.
The interface layer at 1440p (menus the right size) is ported from SlaktarnVI
(https://github.com/Slaktarn700/SlaktarnVI, GPL-3.0-or-later), where it is Timmybread22's work.
`darner.exe` and [darner/](darner/) are Darner, the work of everyone in [darner/CREDITS.md](darner/CREDITS.md) and the
projects its README names; its three texture steps (grey stand-in, blank recheck, held-copy fingerprint) follow
SlaktarnVI.

Licence: GPL-3.0-or-later, as the original ([LICENSE](LICENSE)). Microsoft's Direct3D 12 runtime is Microsoft's,
under its own licence, and is not carried here: the package downloads it from Microsoft on your PC. NVIDIA's DLSS
files and AMD's FSR 3 files are theirs, under their licences, and are not carried here either: `darner.exe` fetches
them from NVIDIA's and AMD's own GitHub on your PC.

Nothing from the game is stored here, in any form. See the original project's rule,
[d3d12/docs/asset-policy.md](d3d12/docs/asset-policy.md), which this repository follows.
