@echo off
REM ============================================================
REM  Antigravity CLI One-Click Kit (unofficial) - launcher
REM  ASCII only. The Korean menu lives in menu.ps1.
REM ============================================================
title Antigravity CLI One-Click Kit (unofficial)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0menu.ps1"
if errorlevel 1 (
    echo.
    echo  Could not run the menu.
    echo  1. If you downloaded a ZIP file, extract it first.
    echo  2. Keep this .bat file and menu.ps1 in the same folder.
    echo  3. Korean help: open TROUBLESHOOT_KO.txt in this folder.
    echo.
    pause
)
