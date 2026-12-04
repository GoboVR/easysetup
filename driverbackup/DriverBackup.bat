@echo off
rem Double-click to back up drivers. Needs admin; it asks.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0DriverBackup.ps1" %*
pause
