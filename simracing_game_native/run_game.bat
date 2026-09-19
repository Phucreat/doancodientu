@echo off
title Simracing Pro 3D - Native Desktop Edition (5-Speed Manual)
cd /d "%~dp0"

set "GODOT_EXE=d:\project\simracing\tools\Godot_v4.3-stable_win64_console.exe"

if not exist "%GODOT_EXE%" (
    set "GODOT_EXE=d:\project\simracing\tools\Godot_v4.3-stable_win64.exe"
)

if not exist "%GODOT_EXE%" (
    echo =====================================================================
    echo [LOI] Khong tim thay engine tai: %GODOT_EXE%
    echo =====================================================================
    pause
    exit /b 1
)

echo =====================================================================
echo         SIMRACING PRO 3D - FORZA EDITION (NATIVE DESKTOP)
echo     Mo phong lai xe 3D Native - 5 So San tich hop Ethernet W5500
echo =====================================================================
echo.
echo [*] Dang khoi chay Game 3D Native tren Card do hoa NVIDIA RTX...
echo [*] Thu muc lam viec: %CD%
echo [*] UDP Port: 9999 (San sang ket noi ESP32-S3 W5500)
echo.

"%GODOT_EXE%" --path "%~dp0."

if %ERRORLEVEL% NEQ 0 (
    echo.
    echo [THONG BAO] Game da dong voi ma loi: %ERRORLEVEL%
    pause
)
