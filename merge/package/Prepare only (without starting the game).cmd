@echo off
setlocal
rem Does what Play.cmd does before it starts the game, without starting it: every shader of the game is translated
rem into the cache, and the pipelines earlier sessions drew with are made (see the first lines of prepare.ps1).
rem Play.cmd does this by itself at every start, so this file is only for getting it done ahead of time, for
rem example right after the download (minutes the first time; it uses the processor fully). The game must be closed.
rem   Prepare only (without starting the game).cmd                        the game named in game-path.txt
rem   Prepare only (without starting the game).cmd "D:\games\...\x.exe"   or drag the game's .exe onto this file
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
title Leonida merged build: getting shaders and pipelines ready
set "LM_NO_PREPARE="
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%prepare.ps1"
echo.
echo Done. Play.cmd starts the game.
pause
exit /b 0
:stop
echo.
pause
exit /b 1
