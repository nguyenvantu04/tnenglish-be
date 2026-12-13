@echo off
setlocal EnableDelayedExpansion
where py >nul 2>nul
if %ERRORLEVEL% EQU 0 (
  py -3 "%~dp0install.py" %*
  exit /b !ERRORLEVEL!
)
python "%~dp0install.py" %*
exit /b %ERRORLEVEL%
