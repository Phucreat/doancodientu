@echo off
setlocal
cd /d "%~dp0"
set "GODOT_EXE=%~dp0..\tools\Godot_v4.3-stable_win64_console.exe"
if not exist "%GODOT_EXE%" (
    echo [LOI] Can Godot 4.3 stable trong tools. Xem README.md o thu muc goc.
    exit /b 1
)
"%GODOT_EXE%" --path "%~dp0." %*
exit /b %ERRORLEVEL%
