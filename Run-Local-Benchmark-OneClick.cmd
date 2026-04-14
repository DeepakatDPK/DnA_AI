@echo off
setlocal
set "PROJECT_ROOT=D:\DnA AI"

powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PROJECT_ROOT%\scripts\run-local-benchmark-oneclick.ps1" -ProjectRoot "%PROJECT_ROOT%"

echo.
echo Press any key to close...
pause >nul
