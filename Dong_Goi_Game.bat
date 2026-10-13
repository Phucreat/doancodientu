@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\build_rig_game.ps1"
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" echo [LOI] Dong goi that bai. Xem thong bao ben tren.
pause
exit /b %RESULT%
