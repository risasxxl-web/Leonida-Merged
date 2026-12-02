@echo off
setlocal
rem Translates every shader of the game into the cache (%LOCALAPPDATA%\leonida-merged\cache), so the game does not
rem have to do it while you play. Once per PC; it takes minutes and uses the processor fully.
rem It reads the file shaders.rpf beside the game's .exe.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
for %%G in ("%GAME%") do set "GAMEDIR=%%~dpG"
set "FROM=%GAMEDIR%shaders.rpf"
if exist "%FROM%" goto :go
rem No shaders.rpf beside the .exe: every file of the game's folder is searched for shaders instead, as the
rem original project's own script does.
set "FROM=%GAMEDIR%."
echo shaders.rpf is not beside the game's .exe in %GAMEDIR%
echo Every file in that folder and below it is searched for the game's shaders instead. That reads a lot more
echo and takes longer. If the last line below says "0 shaders in the cache", game-path.txt does not name the
echo game's own .exe in the folder that holds the game's files.
echo This step can also be skipped: Play.cmd then translates each shader when the game first needs it.
echo.
:go
pushd "%LM_HOME%"
"%EXE%" shaders "%FROM%" 2>"%LM_HOME%\prepare-shaders.log"
popd
echo.
echo Done. What it said is in %LM_HOME%\prepare-shaders.log
pause
exit /b 0
:stop
echo.
pause
exit /b 1
