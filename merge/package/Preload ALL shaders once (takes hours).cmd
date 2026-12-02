@echo off
setlocal
rem Makes EVERY pipeline the game knows (about 88,600) ahead, once, so that nothing is left to compile while you
rem play ("SHADERS COMPILING" and the stutter that comes with it). Play.cmd only makes the ones earlier sessions
rem drew with. Start the game once with Play.cmd first (that is when the game's list is written).
rem About two hours on a fast processor, longer on a slow one, at low priority. Close the window whenever you like
rem and start this file again later: it goes on where it was. It waits while the game runs.
rem   Preload ALL shaders once (takes hours).cmd                        the game named in game-path.txt
rem   Preload ALL shaders once (takes hours).cmd "D:\games\...\x.exe"   or drag the game's .exe onto this file
rem It uses the same settings file as Play.cmd: run it again after choosing other settings.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
set "LM_PACKAGE=1"
title Preload ALL shaders (once, hours) - closing this window only pauses it
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%preload-all.ps1"
:stop
echo.
pause
