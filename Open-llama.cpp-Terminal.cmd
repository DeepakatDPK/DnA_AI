@echo off
set "PROJECT_ROOT=D:\DnA AI"
powershell -ExecutionPolicy Bypass -File "%PROJECT_ROOT%\scripts\launch-control-center.ps1" -ProjectRoot "%PROJECT_ROOT%" -Port 8090
