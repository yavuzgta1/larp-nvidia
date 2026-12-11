@echo off
if "%~1"=="" if exist "%~dp0launcher-settings.json" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Play.ps1" -SettingsFile "%~dp0launcher-settings.json"
    goto finish
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Play.ps1" %*
:finish
if errorlevel 1 pause
