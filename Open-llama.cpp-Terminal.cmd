@echo off
set "PROJECT_ROOT=D:\DnA AI"
powershell -NoExit -ExecutionPolicy Bypass -File "%PROJECT_ROOT%\scripts\open-llama-shell.ps1" -ProjectRoot "%PROJECT_ROOT%"
