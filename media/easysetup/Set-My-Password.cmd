@echo off
rem Set the password for this account. You type it (hidden); it is never stored in a file or shown to anyone else.
net session >nul 2>&1 || (powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs" & exit /b)
echo Setting the password for %USERNAME%. Type it twice (nothing is shown as you type).
net user "%USERNAME%" *
echo.
echo Done (or see the error above). Press any key to close.
pause >nul
