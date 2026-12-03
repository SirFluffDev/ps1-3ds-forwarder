@echo off
setlocal EnableExtensions
chcp 65001>nul
mode con: cols=190 lines=36 >nul 2>&1
title Windows PlayStation Forwarder
if exist "%~dp0BootSplash.ps1" (
  powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0BootSplash.ps1"
)
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0portable.ps1"
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" (
  echo.
  echo PlayStation Injector exited with an error.
  pause
)
exit /b %RESULT%
