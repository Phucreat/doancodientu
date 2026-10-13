@echo off
call "%~dp0run_game.bat" --verbose %*
exit /b %ERRORLEVEL%
