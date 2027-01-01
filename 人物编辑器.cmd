@echo off
setlocal
cd /d "%~dp0"
if not exist "tools\character_editor\studio.py" cd /d "%~dp0.."
if not exist "tools\character_editor\studio.py" goto missing
where pythonw.exe >nul 2>&1
if not errorlevel 1 (
  start "" pythonw.exe -B -X utf8 "tools\character_editor\studio.py"
  exit /b
)
where pyw.exe >nul 2>&1
if not errorlevel 1 (
  start "" pyw.exe -3 -B -X utf8 "tools\character_editor\studio.py"
  exit /b
)
python -B -X utf8 "tools\character_editor\studio.py"
if errorlevel 1 pause
exit /b
:missing
echo Please run this launcher from the Split Rift source project or its build folder.
pause
