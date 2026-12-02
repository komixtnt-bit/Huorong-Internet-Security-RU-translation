@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Huorong RU - reboot to Safe Mode
echo.
echo  Huorong RU - reboot to Safe Mode
echo.
echo  Normal mode: sets one-time Safe Mode and restarts.
echo  Then run install.cmd.
echo.
echo  Safe Mode: offers to turn Safe Mode off and restart.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0reboot-safe.ps1"
echo.
echo  ----------------------------------------------
echo  Press any key to close this window.
pause >nul
