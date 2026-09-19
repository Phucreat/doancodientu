@echo off
chcp 65001 > nul
title Sim Racing - Phần Mềm Mô Phỏng Lái Xe (Python 3D Engine)
echo ===================================================
echo   SIM RACING - PYTHON 3D ENGINE (PyVista + PyBullet)
echo   Tham khao kien truc GCS-ROV
echo ===================================================
echo.
cd /d "%~dp0\software\sim_racing"

echo Dang khoi dong game...
python main.py

if %ERRORLEVEL% NEQ 0 (
    echo.
    echo Co loi xay ra khi chay game. Ma loi: %ERRORLEVEL%
    pause
)
