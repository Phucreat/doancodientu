@echo off
chcp 65001 >nul
title Đóng Gói SimRacing Pro 3D thành File .EXE
echo ================================================================
echo 🏎️ BẮT ĐẦU ĐÓNG GÓI SIMRACING PRO 3D THÀNH FILE .EXE ĐỘC LẬP
echo ================================================================
echo.
set GODOT=%~dp0tools\Godot_v4.3-stable_win64_console.exe
set PROJECT=%~dp0simracing_game_native
set OUTPUT_DIR=%~dp0build

if not exist %OUTPUT_DIR% mkdir %OUTPUT_DIR%

echo [1/2] Đang xuất bản Release Windows Desktop sang thư mục build/...
%GODOT% --headless --path %PROJECT% --export-release Windows Desktop %OUTPUT_DIR%\SimRacing.exe

if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ❌ [LỖI] Xuất bản game thất bại!
    pause
    exit /b %ERRORLEVEL%
)

echo.
echo [2/2] Hoàn tất xuất bản!
echo 📁 Thư mục thành phẩm: %OUTPUT_DIR%
echo    - SimRacing.exe (File chạy game)
echo    - SimRacing.pck (Dữ liệu 3D, âm thanh, vật lý xe)
echo.
echo ================================================================
echo 🎉 ĐÓNG GÓI THÀNH CÔNG! BẠN CÓ THỂ MỞ CHƠI NGAY TẠI build\SimRacing.exe
echo ================================================================
pause
