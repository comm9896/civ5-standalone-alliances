@ECHO OFF
SETLOCAL
SET "ROOT=%~dp0"
IF "%ROOT:~-1%"=="\" SET "ROOT=%ROOT:~0,-1%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\tools\install_standalone.ps1" -RepoRoot "%ROOT%" %*
ENDLOCAL
