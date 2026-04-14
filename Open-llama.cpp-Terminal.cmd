@echo off
set "PROJECT_ROOT=D:\DnA AI"
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PROJECT_ROOT%\scripts\activate-project-and-launch-dashboard.ps1" -ProjectRoot "%PROJECT_ROOT%" -Port 8090 -LaunchMode all-tabs
