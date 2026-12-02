@echo off
rem Shared by the .cmd files in this folder (do not start it by itself). It finds leonida.exe and the game, reads the
rem settings file into the environment (leonida.exe takes every setting as a LEONIDA_* environment variable) and
rem names the folders for saves and for the shader cache.
rem   The game:      the first line of game-path.txt in this folder (the full path of the game's .exe, or of the
rem                  folder it is in), or the .exe dragged onto the .cmd file, or given as its first argument.
rem   The settings:  the file named in LM_SETTINGS before starting, else settings.txt in this folder if there is
rem                  one, else settings-seriesx-1440p-24gb-card.txt.
rem   Saves, cache:  %LOCALAPPDATA%\leonida-merged, or the folder named in LM_HOME before starting.
set "HERE=%~dp0"
set "EXE=%HERE%leonida.exe"
if not exist "%EXE%" goto :noexe
set "GAME=%~1"
if not defined GAME if exist "%HERE%game-path.txt" set /p GAME=<"%HERE%game-path.txt"
if not defined GAME goto :nogame
set "GAME=%GAME:"=%"
if "%GAME:~-1%"=="\" set "GAME=%GAME:~0,-1%"
if not exist "%GAME%" goto :nogame
rem The path may be the game's folder instead of its .exe: the game is then the largest .exe in that folder.
if not exist "%GAME%\*" goto :gamefile
set "GAMEEXE="
for /f "delims=" %%F in ('dir /b /a-d /o-s "%GAME%\*.exe" 2^>nul') do if not defined GAMEEXE set "GAMEEXE=%%F"
if not defined GAMEEXE goto :noexeinfolder
echo %GAME% is a folder: the game is started from the largest .exe in it, %GAMEEXE%
set "GAME=%GAME%\%GAMEEXE%"
:gamefile
if not defined LM_SETTINGS if exist "%HERE%settings.txt" set "LM_SETTINGS=%HERE%settings.txt"
if not defined LM_SETTINGS set "LM_SETTINGS=%HERE%settings-seriesx-1440p-24gb-card.txt"
if not exist "%LM_SETTINGS%" goto :nosettings
for /f "usebackq eol=# tokens=1* delims==" %%A in ("%LM_SETTINGS%") do set "%%A=%%B"
rem The console profile the game is started with: LM_CONSOLE if it was set before starting, else the settings
rem file's LEONIDA_MENU_CONSOLE line, else series-x.
if not defined LM_CONSOLE set "LM_CONSOLE=%LEONIDA_MENU_CONSOLE%"
if not defined LM_CONSOLE set "LM_CONSOLE=series-x"
if /i not "%LM_CONSOLE%"=="series-x" if /i not "%LM_CONSOLE%"=="series-s" goto :badconsole
if not defined LM_HOME set "LM_HOME=%LOCALAPPDATA%\leonida-merged"
if not exist "%LM_HOME%\data" mkdir "%LM_HOME%\data"
if not exist "%LM_HOME%\cache" mkdir "%LM_HOME%\cache"
set "LEONIDA_DATA_DIR=%LM_HOME%\data"
set "LEONIDA_CACHE_DIR=%LM_HOME%\cache"
set "LEONIDA_MENU_FILE=%LM_HOME%\leonida-settings.txt"
rem Windows 10 needs Microsoft's newer Direct3D 12 runtime in a D3D12 folder beside leonida.exe (Windows 11 does not).
set "WINBUILD=0"
for /f "tokens=2 delims=[]" %%a in ('ver') do for /f "tokens=4 delims=. " %%b in ("%%a") do set "WINBUILD=%%b"
if %WINBUILD% GEQ 22000 exit /b 0
if exist "%HERE%D3D12\D3D12Core.dll" exit /b 0
echo This is Windows 10 and Microsoft's Direct3D 12 runtime is not here yet.
echo Start "Get D3D12 (Windows 10 only).cmd" in this folder once, then try again.
exit /b 1
:noexe
echo leonida.exe is not in this folder: %HERE%
exit /b 1
:nogame
echo The game was not found: %GAME%
echo Put the full path of the game's .exe (or of the folder it is in) on the first line of game-path.txt in this
echo folder (see game-path.example.txt), or drag the game's .exe onto this file.
exit /b 1
:noexeinfolder
echo %GAME% is a folder with no .exe in it.
echo game-path.txt must name the game's .exe, or the folder that holds it together with the game's other files.
exit /b 1
:nosettings
echo The settings file was not found: %LM_SETTINGS%
exit /b 1
:badconsole
echo The console profile must be series-x or series-s, not "%LM_CONSOLE%"
echo (the LEONIDA_MENU_CONSOLE line of %LM_SETTINGS%).
exit /b 1
