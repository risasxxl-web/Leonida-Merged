@echo off
setlocal
rem Makes EVERY pipeline the game knows (about 88,600) ahead, once, so that nothing is left to compile while you
rem play ("SHADERS COMPILING" and the stutter that comes with it). Play.cmd only makes the ones earlier sessions
rem drew with. Start the game once with Play.cmd first (that is when the game's list is written).
rem It runs at low priority and shows how many are left. Close the window whenever you like
rem and start this file again later: it goes on where it was. It waits while the game runs.
rem   Preload ALL shaders once (takes hours).cmd                        the game named in game-path.txt
rem   Preload ALL shaders once (takes hours).cmd "D:\games\...\x.exe"   or drag the game's .exe onto this file
rem It uses the same settings file as Play.cmd: run it again after choosing other settings.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
set "LM_PACKAGE=1"
rem With ray tracing, DLSS or frame generation on, the game is run by the package's second program (darner.exe, see
rem rt-engine.ps1), which keeps its own shaders and pipelines: those are made instead. Run this once with them on
rem and once with all three off to have both ready.
if "%LM_NO_RT_ENGINE%"=="1" goto :ours
if not exist "%HERE%darner.exe" goto :ours
if not "%LEONIDA_BVH_BUILDER%"=="1" if "%LEONIDA_MENU_DLSS%"=="" if "%LEONIDA_MENU_FRAMEGEN%"=="" goto :ours
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%rt-engine.ps1" -Check
if errorlevel 1 goto :ours
title Preload ALL shaders for Darner (once) - closing this window only pauses it
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%rt-engine.ps1" -Preload
goto :stop
:ours
title Preload ALL shaders (once, hours) - closing this window only pauses it
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%preload-all.ps1"
:stop
echo.
pause
