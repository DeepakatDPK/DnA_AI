@echo off
set "PROJECT_ROOT=D:\DnA AI"
where py >nul 2>nul
if %ERRORLEVEL%==0 (
  py -3 "%PROJECT_ROOT%\scripts\dna_ai.py" activate-dashboard --project-root "%PROJECT_ROOT%" --port 8090 --launch-mode all-tabs
) else (
  python "%PROJECT_ROOT%\scripts\dna_ai.py" activate-dashboard --project-root "%PROJECT_ROOT%" --port 8090 --launch-mode all-tabs
)
