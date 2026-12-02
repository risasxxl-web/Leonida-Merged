@echo off
setlocal
rem Starts the game through the merged Leonida build in this folder. One go: it first gets the game's shaders and
rem pipelines ready (minutes the very first time, seconds after), then starts the game.
rem   Play.cmd                        the game named in game-path.txt
rem   Play.cmd "D:\games\...\x.exe"   or drag the game's .exe onto this file
rem   set LM_LOG=1 before starting    keeps what leonida.exe says in last-run.log (grows by megabytes a minute)
rem The settings file decides the rest (see _env.cmd): its LEONIDA_MENU_CONSOLE line is the console profile.
rem
rem HOW TO QUIT THE GAME: Alt+F4 in the game, or close the game's own window, and give it a few seconds.
rem The game then saves the pipelines it compiled (so the next start does not compile them again) and writes
rem its settings file (which the menu-size step below needs). Closing THIS window while the game runs cuts the
rem game off before it saves either.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
rem Before the game starts: a copy of the saves once if they are another build's, and the size of the game's menus
rem written to its settings for the picture size in use (see the first lines of before-play.ps1). It ends with 3
rem when the game has no settings file on this computer yet: the start then waits for a key, further down.
set "LM_FIRST="
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%before-play.ps1"
if errorlevel 3 goto :first
if errorlevel 1 goto :stop
goto :prepare
:first
set "LM_FIRST=1"
:prepare
rem Then everything that can be made ahead is made, in this one go: every shader of the game is translated (minutes
rem the first time, seconds after) and the pipelines earlier sessions drew with are made, so the game does not
rem have to while you play (see the first lines of prepare.ps1). set LM_NO_PREPARE=1 before starting leaves it out.
title Leonida merged build: getting shaders and pipelines ready, then the game starts
if not "%LM_NO_PREPARE%"=="1" powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%prepare.ps1"
echo.
echo   TO QUIT THE GAME: press Alt+F4 in the game, or close the game's own window, and give it a few seconds.
echo   Do NOT close this black window while the game runs. The game is then cut off before it saves the
echo   shaders it compiled and its settings: the next start compiles them again, and menus stay the wrong size.
echo.
if defined LM_FIRST echo   First start on this computer: read the lines about the menu size above, then
if defined LM_FIRST pause
echo Starting the game ...
title Leonida merged build: quit with Alt+F4 in the game, do NOT close this window
pushd "%LM_HOME%"
if defined LM_LOG goto :withlog
"%EXE%" run "%GAME%" --execute --console %LM_CONSOLE% 2>nul
goto :done
:withlog
"%EXE%" run "%GAME%" --execute --console %LM_CONSOLE% 2>"%LM_HOME%\last-run.log"
:done
popd
exit /b 0
:stop
echo.
pause
exit /b 1
