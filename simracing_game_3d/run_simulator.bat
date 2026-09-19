@echo off
title Simracing 3D Game Simulator & Ethernet Hardware Server
color 0B
cls

echo =====================================================================
echo           SIMRACING PRO 3D - HE THONG MO PHONG LAI XE VAT LY
echo         Tich hop Ethernet W5500, ESP32-S3 va Buong Lai Vat Ly
echo =====================================================================
echo.

cd /d "%~dp0"

echo [1/3] Kiem tra Node.js...
where node >nul 2>nul
if %errorlevel% neq 0 (
    echo [LOI] Khong tim thay Node.js. Vui long cai dat Node.js tu https://nodejs.org/
    pause
    exit /b 1
)

if not exist "node_modules\" (
    echo [2/3] Dang cai dat thu vien NPM...
    call npm install
) else (
    echo [2/3] Thu vien NPM da san sang!
)

echo [3/3] Dang khoi chay Server Simracing va mo trinh duyet...
start http://localhost:8080
node server.js

pause
