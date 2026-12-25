@echo off
setlocal
if "%~1"=="" (
  echo Usage: build.bat ^<plan.json^> [output.html]
  echo Example: build.bat skills\interactive-presentations\references\example.json example-test.html
  exit /b 2
)
set "PS=powershell"
where pwsh >nul 2>&1
if not errorlevel 1 set "PS=pwsh"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-presentation.ps1" %*
exit /b %ERRORLEVEL%
