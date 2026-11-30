@echo off
rem Windows launcher for outline-sync.py (same folder). Prefers the "py" launcher.
where py >nul 2>nul
if %errorlevel%==0 (
  py -3 "%~dp0outline-sync.py" %*
) else (
  python "%~dp0outline-sync.py" %*
)
exit /b %errorlevel%
