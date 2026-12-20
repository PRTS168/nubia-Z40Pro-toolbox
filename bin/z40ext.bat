@ECHO OFF
setlocal
set "PSModulePath="
set "PSEXE="
where powershell.exe >nul 2>nul && set "PSEXE=powershell.exe"
if not defined PSEXE (where pwsh.exe >nul 2>nul && set "PSEXE=pwsh.exe")
if not defined PSEXE (ECHO.’“≤ªµΩPowerShell. & exit /b 1)
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0z40ext.ps1" %*
exit /b %errorlevel%