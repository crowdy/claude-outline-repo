@echo off
rem Windows launcher for outline-mcp-headers.ps1 (same folder). Uses Windows PowerShell; no Python needed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0outline-mcp-headers.ps1" %*
exit /b %errorlevel%
