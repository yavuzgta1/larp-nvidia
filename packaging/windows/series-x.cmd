@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bin\launch.ps1" %*
if errorlevel 1 pause
