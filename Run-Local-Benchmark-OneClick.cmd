@echo off
setlocal
set "PROJECT_ROOT=D:\DnA AI"

where py >nul 2>nul
if %ERRORLEVEL%==0 (
  py -3 "%PROJECT_ROOT%\scripts\dna_ai.py" run-benchmark --project-root "%PROJECT_ROOT%"
) else (
  python "%PROJECT_ROOT%\scripts\dna_ai.py" run-benchmark --project-root "%PROJECT_ROOT%"
)

echo.
echo Press any key to close...
pause >nul
