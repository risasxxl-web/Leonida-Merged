@echo off
setlocal
rem Makes the lighter settings (the console's Series S profile drawn at 720 lines, for a graphics card with 8 GB)
rem the ones every .cmd file in this folder uses, by copying them to settings.txt.
rem To go back to the 24 GB card settings: delete settings.txt.
rem These settings are the original project's own values and were NOT tested by the people who made this package.
set "HERE=%~dp0"
if not exist "%HERE%settings-seriess-720p-8gb-card.txt" goto :missing
copy /y "%HERE%settings-seriess-720p-8gb-card.txt" "%HERE%settings.txt" >nul
if errorlevel 1 goto :failed
echo The lighter settings are now in use: settings.txt in this folder.
echo.
echo   Sharper, heavier (1080 lines): open settings.txt and change LEONIDA_RENDER_SCALE=0.6667 to LEONIDA_RENDER_SCALE=1
echo   A laptop with two graphics chips: add a line LEONIDA_ADAPTER=NVIDIA to settings.txt
echo   Back to the 24 GB card settings: delete settings.txt
echo.
pause
exit /b 0
:missing
echo settings-seriess-720p-8gb-card.txt is not in this folder: %HERE%
pause
exit /b 1
:failed
echo settings.txt could not be written in %HERE%
pause
exit /b 1
