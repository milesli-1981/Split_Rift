@echo off
setlocal
pushd "%~dp0"
python -B -X utf8 "..\tools\rift\serve_web.py"
if errorlevel 1 pause
popd
