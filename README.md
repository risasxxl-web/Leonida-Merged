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

## How to run it

1. Download the zip above and unpack it anywhere outside a synced folder (OneDrive, Dropbox).
2. Copy `game-path.example.txt` to `game-path.txt` and put the full path of your game's `.exe` on its first line.
3. **Windows 10 only:** start `Get D3D12 (Windows 10 only).cmd` once. It fetches Microsoft's newer Direct3D 12
   runtime (about 22 MB, from Microsoft's package on nuget.org, checked against a known hash and Microsoft's
   signature). Windows 11 has it already.
4. Start `Prepare shaders (once, before the first play).cmd`. It translates the game's shaders into a cache; it
   takes minutes and uses the whole processor.
5. Start `Play.cmd`. The first visit to each place stutters while pipelines are made.
6. After that first session, with the game closed, start `Warm up (after playing a new area).cmd`. Later sessions
   are smooth in the places you have been.

Saves, the runtime's own settings and the cache (about 2 GB) live in `%LOCALAPPDATA%\leonida-merged`, apart from
any other build you have. `F1` opens the runtime's menu, `F3` its numbers panel.

## Which settings file

Everything is set through `LEONIDA_*` environment variables; a settings file is one `NAME=VALUE` per line and
`Play.cmd` reads it.

| File | For |
|---|---|
| `settings-seriesx-1440p-24gb-card.txt` | a card with 24 GB (measured on an RTX 3090). `Play.cmd` uses this one. |
| `settings-seriesx-1440p-8-to-16gb-card.txt` | the original project's own values, for cards with 8 to 16 GB. |

To use the second: rename it over the first, or set `LM_SETTINGS` to its full path before starting `Play.cmd`.
The two differ only in `LEONIDA_CARD_ALL`, `LEONIDA_CARD_BUFFERS_MB` and `LEONIDA_CARD_WINDOWS_MB`. Too little on a
big card and the card reads the game's memory over the bus, which is slow. Too much on a small card and the card
runs out of memory. Nothing between 16 and 24 GB was measured.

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

Licence: GPL-3.0-or-later, as the original ([LICENSE](LICENSE)). Microsoft's Direct3D 12 runtime is Microsoft's,
under its own licence, and is not carried here: the package downloads it from Microsoft on your PC.

Nothing from the game is stored here, in any form. See the original project's rule,
[d3d12/docs/asset-policy.md](d3d12/docs/asset-policy.md), which this repository follows.
