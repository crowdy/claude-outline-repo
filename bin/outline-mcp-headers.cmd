@echo off
rem Windows launcher for outline-mcp-headers.py (same folder). Prefers the "py" launcher.
where py >nul 2>nul
if %errorlevel%==0 (
  py -3 "%~dp0outline-mcp-headers.py" %*
) else (
  python "%~dp0outline-mcp-headers.py" %*
)
exit /b %errorlevel%
