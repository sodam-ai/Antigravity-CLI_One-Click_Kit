@echo off
REM ============================================================
REM  Antigravity CLI One-Click Kit (unofficial) - launcher
REM  ASCII only. The Korean menu lives in menu.ps1.
REM  This file may be renamed. menu.ps1 must keep its name.
REM  No ( ) blocks around paths: a ")" in a folder name would end them.
REM ============================================================
title Antigravity CLI One-Click Kit (unofficial)
if not exist "%~dp0menu.ps1" goto no_menu
REM Full path, so a broken PATH or a stray file named powershell cannot get in the way.
set "AGYKIT_POWERSHELL=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%AGYKIT_POWERSHELL%" goto no_powershell
"%AGYKIT_POWERSHELL%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0menu.ps1" -KitBat "%~f0"
REM Compare with 0: PowerShell can return negative codes, which "if errorlevel 1" misses.
if not "%errorlevel%"=="0" goto failed
exit /b 0

:no_menu
echo.
echo  menu.ps1 was not found next to this file.
echo  1. If you opened this from inside a ZIP file, extract the whole ZIP first.
echo  2. Keep menu.ps1 in the same folder and do not rename it.
goto help

:no_powershell
echo.
echo  Windows PowerShell 5.1 was not found on this PC.
echo  This kit needs Windows with Windows PowerShell.
goto help

:failed
echo.
echo  Could not run the menu, or it stopped before it finished.
echo  1. If you downloaded a ZIP file, extract it first.
echo  2. Keep menu.ps1 in the same folder as this file.

:help
echo  Korean help: open TROUBLESHOOT_KO.txt from the kit folder.
echo.
pause
exit /b 1
