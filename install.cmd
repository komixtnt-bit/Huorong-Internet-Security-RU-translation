@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Huorong RU - install
echo.
echo  Huorong RU - Russian interface installation
echo  Run this in Safe Mode. A UAC prompt will appear.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
echo.
echo  ---------------------------------------------
echo  Done. If something failed, copy the text above.
echo  Press any key to close this window.
pause >nul
