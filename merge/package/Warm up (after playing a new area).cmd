@echo off
setlocal
rem Makes, ahead of time, the pipelines that earlier play sessions drew with, so the next session does not stutter
rem while they are made. Run it after the first session and after visiting new areas. The game must be closed.
call "%~dp0_env.cmd" %1
if errorlevel 1 goto :stop
pushd "%LM_HOME%"
"%EXE%" warm --used 2>"%LM_HOME%\warm-up.log"
popd
echo.
echo Done. What it said is in %LM_HOME%\warm-up.log
pause
exit /b 0
:stop
echo.
pause
exit /b 1
