@echo off
powershell.exe -NoProfile -File "%~dp0Play.ps1" %*
if errorlevel 1 pause
