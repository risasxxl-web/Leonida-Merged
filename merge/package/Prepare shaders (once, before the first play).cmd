@echo off
setlocal
rem Translates every shader of the game into the cache (%LOCALAPPDATA%\leonida-merged\cache), so the game does not
rem have to do it while you play. Once per PC; it takes minutes and uses the processor fully.
rem It reads the file shaders.rpf beside the game's .exe.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
for %%G in ("%GAME%") do set "GAMEDIR=%%~dpG"
if not exist "%GAMEDIR%shaders.rpf" goto :norpf
pushd "%LM_HOME%"
"%EXE%" shaders "%GAMEDIR%shaders.rpf" 2>"%LM_HOME%\prepare-shaders.log"
popd
echo.
echo Done. What it said is in %LM_HOME%\prepare-shaders.log
pause
exit /b 0
:norpf
echo shaders.rpf was not found beside the game: %GAMEDIR%
:stop
echo.
pause
exit /b 1
