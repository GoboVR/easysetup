@echo off
rem Runs at first logon (from the install media). Copies the bootstrap to disk, adds the password shortcut, runs the bootstrap.
set SRC=%~dp0
set DST=%ProgramData%\EasySetup
mkdir "%DST%" 2>nul
xcopy /E /I /Y "%SRC%bootstrap" "%DST%\bootstrap" >nul
copy /Y "%SRC%Set-My-Password.cmd" "%PUBLIC%\Desktop\Set-My-Password.cmd" >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%DST%\bootstrap\bootstrap.ps1" > "%DST%\first-logon.out" 2>&1
