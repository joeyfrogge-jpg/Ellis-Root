@echo off
setlocal
set "SCRIPT=%~dp0Ellis-Root-Windows.ps1"
if not exist "%SCRIPT%" (
  echo Ellis Root Windows assistant script was not found.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 (
  echo.
  echo The assistant exited with an error. See the log in %%LOCALAPPDATA%%\EllisRoot\Logs.
  pause
)
