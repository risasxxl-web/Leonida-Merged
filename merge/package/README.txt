LEONIDA, MERGED BUILD (Windows, 64-bit)
=======================================

What this is
  Leonida's Direct3D 12 runtime (source of 1 December 2026, GPL-3.0-or-later) with one change: it gives memory back
  to the PC when the PC runs low (see CHANGES.md in the repository). Built from the source in the repository this
  package came from. It contains no game files. You need your own copy of the game.

Start here
  1. Unpack this folder anywhere OUTSIDE a synced folder (OneDrive, Dropbox): its cache grows to about 2 GB,
     but that goes to %LOCALAPPDATA%\leonida-merged, not here.
  2. Copy game-path.example.txt to game-path.txt and put the full path of the game's .exe on its first line.
  3. Windows 10 only: start "Get D3D12 (Windows 10 only).cmd" once.
  4. Start "Prepare shaders (once, before the first play).cmd". It takes minutes.
  5. Start "Play.cmd". The first visit to each place stutters while pipelines are made.
  6. After that first session, with the game closed, start "Warm up (after playing a new area).cmd".
     Sessions after that are smooth in the places you have been.

Which settings file
  settings-seriesx-1440p-24gb-card.txt       a card with 24 GB (measured on an RTX 3090). Play.cmd uses this one.
  settings-seriesx-1440p-8-to-16gb-card.txt  the original project's own values, for cards with 8 to 16 GB.
  To use the second one: rename it over the first, or set LM_SETTINGS to its full path before starting Play.cmd.
  The two differ in three lines (LEONIDA_CARD_ALL, LEONIDA_CARD_BUFFERS_MB, LEONIDA_CARD_WINDOWS_MB): they decide
  how much of the game's memory gets a copy in the card's own memory. Too little on a big card and the card reads
  the rest over the bus, which is slow; too much on a small card and it runs out.

Things to know
  - Both files ask for the console's Series X profile at 2560x1440, full screen, no DLSS, no frame generation.
    For another screen change LEONIDA_OUTPUT (and LEONIDA_FULLSCREEN=0 for a window).
  - F1 opens the runtime's own menu, F3 its numbers panel.
  - Saves and settings are kept in %LOCALAPPDATA%\leonida-merged\data, apart from any other build you have.
  - Close animated wallpapers and desktop pets before playing: on the test PC they took about a quarter of the card.
  - LEONIDA_HOST_RELIEF_MB=0 in the settings file turns the memory step off; a number sets its threshold in MB.
  - LEONIDA_WINDOWS_BAR_MB is 0 here and was never run on the test PC. Leave it at 0 unless you know your PC.

The full guide, the measurements and the source are in the repository.
Licence: GPL-3.0-or-later (LICENSE). Microsoft's D3D12 runtime is Microsoft's, under its own licence.
