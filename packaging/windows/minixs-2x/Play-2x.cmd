@echo off
powershell.exe -NoProfile -File "%~dp0Play-2x.ps1" %*
if errorlevel 1 pause
