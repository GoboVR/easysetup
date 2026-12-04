@echo off
rem EasySetup bootstrap launcher: double-click it. Asks for admin, then runs bootstrap.ps1 (same folder).
rem Extra arguments are passed on, e.g.  bootstrap.bat -DryRun   or   bootstrap.bat -Offline
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
  exit /b
)
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bootstrap.ps1" %*
echo.
echo Finished (exit code %errorlevel%). Summary is on the desktop. Press any key to close.
pause >nul
