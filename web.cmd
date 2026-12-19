@echo off
cd /d "%~dp0"
python -X utf8 tools\web_game.py %*
if not errorlevel 1 exit /b 0
pause
exit /b 1
