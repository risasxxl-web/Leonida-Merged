LEONIDA, MERGED BUILD (Windows, 64-bit)
=======================================

What this is
  Leonida's Direct3D 12 runtime (source of 1 December 2026, GPL-3.0-or-later) with one change: it gives memory back
  to the PC when the PC runs low (see CHANGES.md in the repository). Built from the source in the repository this
  package came from. It contains no game files. You need your own copy of the game.
  Since v2026.12.03.3 it also holds darner.exe, a build of Darner (GPL-3.0-or-later, the same family), for ray
  tracing on the card's ray tracing hardware, DLSS and frame generation (see "Two programs" below).

Two programs: which one runs
  leonida.exe   ray tracing, DLSS and frame generation all off. The faster one without them.
  darner.exe    any of the three on (launcher SETTINGS page, or the F1 menu).
  Measured on the test PC (RTX 3090, Series X detail, 2560x1440, same save and place, 3 December 2026):
                                 leonida.exe    darner.exe
    no ray tracing               22.4 fps       18.3 fps
    ray tracing                   9.3 fps       17.6 fps (on the card's ray tracing hardware)
    textures still loading       about 25,000   about 230
  - DLSS needs an NVIDIA RTX card. Frame generation (twice the frames shown) is AMD's FSR 3 on RTX 20 and 30
    cards, NVIDIA's on RTX 40 and later; it runs with DLSS on, DLAA (native resolution) at least.
  - Frame generation stays off while ray tracing is on: the two together lost the graphics card in 2 of 3 runs.
  - NVIDIA's and AMD's files for these are not in this package: darner.exe fetches them once from NVIDIA's and
    AMD's own GitHub the first time they are needed (about 70 and 30 MB, under their makers' licences).
  - Saves are shared. Darner keeps its own shader cache in the launcher's home folder, under rt\: its first
    start prepares its own shaders (long, once, like the other program's).

Start here
  1. Unpack this folder anywhere OUTSIDE a synced folder (OneDrive, Dropbox).
  2. Start "Leonida Launcher.exe". The first time it asks for the game's .exe (the large one in the game's
     folder). Then PLAY. Everything else is done by it:
       - Windows 10: it fetches Microsoft's newer Direct3D 12 files once.
       - It gets the game's shaders and pipelines ready before each start (minutes the very first time,
         seconds after), with the progress in its window.
       - SETTINGS page: the graphics choice for your card (Series X detail at 2560x1440 for big cards, Series S
         detail for 8 GB cards), render scale, frame rate limit, DLSS, frame generation, ray tracing, full
         screen, and so on. The game's F1 menu changes the same settings.
       - It looks for a newer version on GitHub each time it opens and puts it in place by itself (never while
         the game runs). Your game path and settings are kept.
  3. QUIT THE GAME WITH ALT+F4 IN THE GAME (see the next lines).
  4. Optional, once: SHADERS page, "Preload everything": makes every pipeline of the game ahead so new places
     do not stutter. It takes long.
  The .cmd files below still work and do the same; the launcher runs them.

How to quit (it matters)
  Press Alt+F4 in the game, or close the game's own window, and give it a few seconds. Only then does the game
  save the pipelines it compiled.
  Do NOT close the black Play.cmd window while the game runs. That cuts the game off before it saves, and then
  "SHADERS COMPILING" comes back every session for places you have already been.
  (Earlier downloads of this package said that closing the black window closes the game. It does, the wrong way.
  They also said that Alt+F4 makes the game write its settings file: it does not, see "Menus too big".)

Stutter: what is made before the game starts
  Play.cmd does all of it at every start, in one go:
    - Shaders. Every shader of the game is translated into the cache: minutes the first time on a PC (it uses
      the whole processor), seconds at later starts.
    - Pipelines. The game creates tens of thousands of them and draws with a few thousand. Which ones a place
      needs is known only once the game has drawn that place on your PC. The ones earlier sessions drew with
      are made before the game starts. So the first visit to a place stutters once, and later sessions do not
      in the places you have been. After a new graphics driver, or when the driver's shader cache was emptied,
      they are made again (minutes). After a long session in new places this part can take ten minutes.
    - This only works if the game was quit with Alt+F4 (see "How to quit"): a game that was cut off did not
      save what it compiled, nor the list of what it drew with.
    - The first-start list (first-start-pipelines.txt, 3,485 names of pipelines, nothing of the game's own):
      the ones the game drew with on the PC this package is made on (Series X profile, the hours played
      there). Play.cmd adds them to your PC's list. On a PC that never ran the game they are then compiled
      while the game LOADS the first time (minutes longer, the top line counts them down) instead of in the
      middle of play; from the second start on they are made before the game starts. Not tested on a second
      PC, and how many of them the Series S profile uses is not known. LM_NO_FIRST_LIST=1 leaves it out.

  ALL of them ahead: the launcher's PLAY does it, always
    The game knows about 88,600 pipelines. Before each start the launcher makes sure every one of them is in
    the game's own pipeline library (in the cache folder), so nothing is left to compile while you play.
    When they are all there this takes seconds. The first time on a computer (after one first session, which
    writes the game's list) and after a new graphics driver it takes long, with the count in the launcher's
    window; "PLAY NOW ANYWAY" starts the game without waiting, and the next PLAY goes on where it stopped.
    Updates of this package do not undo it. The library grows to about 9 GB.
    (Until 2 Dec 2026 it filled only the graphics driver's own cache, which belongs to the exact program file:
    every update of leonida.exe threw that away and the game compiled again while playing.)
    "Preload ALL shaders once (takes hours).cmd" does the same without the launcher.

  The line "SHADERS COMPILING: ... LEFT" at the top of the picture
    The game's graphics programs are written for the console's chip. Your graphics driver has to build each
    combination the game draws with (a "pipeline") for your card before the game can draw with it. The line
    shows while something the game is drawing is still being built, and the number is how many: those things
    are missing from the picture, or the frame waits for them, until then. It shows when you come to something
    the game has not drawn on your PC before, unless "Preload ALL shaders" has made it already.
    Since this version the count is only of those. Earlier versions also counted the saved pipelines being
    loaded in the background at every start and in every new area (nothing missing on screen), so the line
    showed far more often than anything was missing.
  NVIDIA cards: set "Shader Cache Size" to Unlimited in the NVIDIA Control Panel (Manage 3D settings). The
  driver keeps pipelines in files of at most that size (4 GB unless raised). A full one keeps nothing new, and
  the game then makes everything again while it runs. Play.cmd says so when it sees a full one.
  "Prepare only (without starting the game).cmd" does the same without starting the game, to get it done
  ahead of time. LM_NO_PREPARE=1 before Play.cmd leaves the step out (LM_NO_WARM=1: only the pipelines part).

Which settings file
  settings-seriesx-1440p-24gb-card.txt       Series X profile, 2560x1440, for a card with 24 GB (measured on an
                                             RTX 3090). Used when you choose nothing.
  settings-seriesx-1440p-8-to-16gb-card.txt  The same picture with the original project's own card values, for
                                             cards with 8 to 16 GB. On the test PC it used 10.8 GB of the card's
                                             memory: too much for a card with 8 GB.
  settings-seriess-720p-8gb-card.txt         LIGHTER: Series S profile (1920x1080 picture) drawn at 720 lines and
                                             enlarged by the game's own upscaler. For a card with 8 GB.
                                             NOT TESTED by the people who made this package.
  settings-seriess-1080p-8gb-card.txt        The same, drawn at 0.7 (756 lines): a little sharper. Series S cannot
                                             go higher: above 0.7 the game stops as it starts, so a render scale
                                             above 0.7 (also "Native") is started at 0.7 with Series S.

  How to choose one: copy it to a file named settings.txt in this folder. Every .cmd file here then uses it.
  Delete settings.txt to go back. "Choose settings - lighter, for an 8 GB card.cmd" does that copy for the
  720-line file. (Or set LM_SETTINGS to a file's full path before starting a .cmd file.)

  The two Series X files differ in three lines (LEONIDA_CARD_ALL, LEONIDA_CARD_BUFFERS_MB, LEONIDA_CARD_WINDOWS_MB):
  they decide how much of the game's memory gets a copy in the card's own memory. Too little on a big card and the
  card reads the rest over the bus, which is slow; too much on a small card and it runs out.
  The LEONIDA_MENU_CONSOLE line of the file in use (series-x or series-s) is the console profile Play.cmd starts.

Your saves
  The launchers use the saves you already have and say at each start which folder that is
  ("Saves are read from and written to: ..."). The order:
    1. the folder named on the first line of saves-path.txt in this folder, if you make that file
       (see saves-path.example.txt). Use it when your saves are somewhere else, for example with another
       build that keeps its own folder: name that build's data folder (the folder that holds one folder per
       game, with "saves" inside it; pointing at one of those two works too).
    2. the first of these that holds saves:
         %LOCALAPPDATA%\leonida\data          the runtime's standard place (the original build's saves)
         %LOCALAPPDATA%\victory\data          where builds of the VIctory family keep saves
         %LOCALAPPDATA%\leonida-merged\data   this package's own place in its first downloads
       and if none does, the runtime's standard place.
  The folder is used where it is, so the same saves show up in the build they come from. When the folder is
  another build's (the VIctory one, or one you named), Play.cmd first copies its saves once to
  %LOCALAPPDATA%\leonida-merged\saves-backup, as a way back. Whether a save written by this build still loads
  in another build was not tested.

Shaders of another build
  They cannot be used. Translated shaders and pipelines fit only the build that made them (the original
  project's own script keeps a cache of its own for that reason), so this build translates the game's shaders
  once, into %LOCALAPPDATA%\leonida-merged\cache. Your other build's cache is not touched.

Menus too big or too small
  The game lays out its menus for the size written in its own settings file. Play.cmd writes the size of the
  picture in use into that file before each start (the original project's script does the same; the first
  file is kept beside it as settings.xml.original), and prints one line that says what it did ("Menu size: ...").
  The game does NOT write that file when it is quit with Alt+F4 (measured), so a PC that never had one never
  got one, and its menus stayed laid out for 3840x2160: "all GUI/Menu are too big". Where the saves folder has
  none, Play.cmd now takes a copy of the one another build on the PC has, or else writes a small file with only
  the menu size in it ("A small one with only the menu size ... was written"). The game started with such a
  file and its menus came out the right size. Only on the very first start ever (the game has no folder on the
  PC yet) are the menus too big for that session: quit with Alt+F4 and start again.
  Still too big after that? Read the "Menu size:" line in the black window at the next start and send it along
  with the "Saves are read from and written to:" line.
  That file is in the saves folder, so a build that shares the folder sees the size too.
  LM_KEEP_MENU_SIZE=1 before Play.cmd leaves the file alone.

The F1 menu: what you choose there is kept now
  Every change in the F1 menu is saved the moment you make it, to
  %LOCALAPPDATA%\leonida-merged\leonida-settings.txt (the note at the bottom of the menu says SAVED). Before
  this version a change was written only when SAVE FOR NEXT START was chosen, and a change followed by Esc or
  Alt+F4 was lost. Lines marked LIVE act at once; the others from the next start (Play.cmd applies the file
  at every start, over the settings file, and prints "Settings saved in the F1 menu are applied: ...").
    - SAVE AND RESTART NOW starts the game again with the changes.
    - RESET ALL TO PLAY DEFAULTS drops everything saved there. LM_NO_MENU_FILE=1 before Play.cmd leaves the
      saved choices out for one start.
    - leonida.exe's F1 menu shows DLSS as not in this build: choose DLSS and frame generation on the launcher's
      SETTINGS page (they run with darner.exe, see "Two programs"). darner.exe's F1 menu has them too.
      SMOOTH MOTION does nothing here.
    - Series X with UPSCALE set to stretch is experimental in the runtime (the world comes out unlit).
  The menu's saving is tested by the runtime's own unit test; the start script's part with a stand-in for the
  runtime. Neither was seen in the game by us.

Things to know
  - No settings file here turns DLSS or frame generation on (the SETTINGS page does). All ask for full screen
    (LEONIDA_FULLSCREEN=0 for a window).
    The Series X files draw 2560x1440; for another screen change LEONIDA_OUTPUT.
  - A laptop with two graphics chips: add a line LEONIDA_ADAPTER=NVIDIA (any part of the card's name) to the
    settings file in use, so the runtime does not start on the built-in chip.
  - F1 opens the runtime's own menu (see above), F3 its numbers panel.
  - Close animated wallpapers and desktop pets before playing: on the test PC they took about a quarter of the card.
  - LEONIDA_HOST_RELIEF_MB=0 in the settings file turns the memory step off; a number sets its threshold in MB.
  - LEONIDA_WINDOWS_BAR_MB is 0 here and was never run on the test PC. Leave it at 0 unless you know your PC.

If something stops
  - "shaders.rpf is not beside the game's .exe": Play.cmd then searches the whole folder of the game for its
    shaders, at every start (slower). If it ends with "0 shaders in the cache", game-path.txt does not name the
    game's own .exe in the folder that holds the game's files. With LM_NO_PREPARE=1 the search is left out: the
    game then translates each shader when it first needs it, with more stutter.
  - "VCRUNTIME140.dll (or VCRUNTIME140_1.dll) was not found": install Microsoft's Visual C++ Redistributable
    for Visual Studio 2015-2022, x64, from Microsoft's site. Most PCs with games on them have it already.
  - "The game was not found": game-path.txt must hold one line, the full path of the game's .exe (or of the
    folder it is in).
  - To see what the runtime says: set LM_LOG=1 before Play.cmd, then read %LOCALAPPDATA%\leonida-merged\last-run.log.

The full guide, the measurements and the source are in the repository.
Licence: GPL-3.0-or-later (LICENSE). Microsoft's D3D12 runtime is Microsoft's, under its own licence.
