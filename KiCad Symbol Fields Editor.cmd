@echo off
rem KiCad Symbol Fields Editor - spust dvojklikem. Aplikace je ve slozce "app" vedle tohoto souboru.
set "KSFE_SELF=%~f0"
if exist "%~dp0app\server.ps1" goto run
echo Chybi slozka "app" se soubory aplikace vedle tohoto souboru.
pause
exit /b 1
:run
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app\server.ps1"
