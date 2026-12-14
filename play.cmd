@echo off
cd /d "%~dp0"
if not exist ".godot\global_script_class_cache.cfg" (
    python -X utf8 tools\run_godot.py --headless --import
    if errorlevel 1 goto failed
)
python -X utf8 tools\run_godot.py %*
if not errorlevel 1 exit /b 0
:failed
pause
exit /b 1
