@echo off
cd /d "%~dp0"
if not exist "build\SimRacingRig-0.3.5-hardware-only\SimRacingRig.exe" (
  echo Chay tools\build_rig_game.ps1 de tao ban game ho tro phan cung.
  pause
  exit /b 1
)
start "" "build\SimRacingRig-0.3.5-hardware-only\SimRacingRig.exe"
