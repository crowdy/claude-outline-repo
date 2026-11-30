@echo off
rem Windows launcher for outline-sync.ps1 (same folder). Uses Windows PowerShell; no Python needed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0outline-sync.ps1" %*
exit /b %errorlevel%
