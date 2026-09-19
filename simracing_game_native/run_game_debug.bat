@echo off
title Simracing Pro 3D - Native Desktop Edition [CONSOLE & TELEMETRY DEBUG]
cd /d "%~dp0"

set "GODOT_EXE=d:\project\simracing\tools\Godot_v4.3-stable_win64_console.exe"

if not exist "%GODOT_EXE%" (
    echo =====================================================================
    echo [LOI] Khong tim thay file thuc thi Godot Console tai:
    echo %GODOT_EXE%
    echo =====================================================================
    pause
    exit /b 1
)

echo =====================================================================
echo    SIMRACING PRO 3D - FORZA EDITION (DEBUG TELEMETRY & UDP CONSOLE)
echo =====================================================================
echo.
echo [*] Dang khoi chay Game 3D Native kem Cua so Console giam sat...
echo [*] Thu muc: %CD%
echo [*] Theo doi UDP Port 9999 va Force Feedback tai day.
echo.

"%GODOT_EXE%" --path .

pause
