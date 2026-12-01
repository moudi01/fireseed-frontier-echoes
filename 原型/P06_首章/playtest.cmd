@echo off
setlocal DisableDelayedExpansion
set "selected="
rem Match the timestamp and hex ID format accepted by playtest.py.
for /f "delims=" %%B in ('dir /b /ad /o-n "%~dp0build\windows-*" 2^>nul ^| findstr /r /x "windows-........-......-......" ^| findstr /r /x "windows-[0-9][0-9]*-[0-9][0-9]*-[0-9a-f][0-9a-f]*"') do (
    set "candidate=%%B"
    call :check_candidate
    if defined selected goto launch
)
if defined P06_RELEASE echo P06_RELEASE does not identify a complete build. 1>&2
if not defined P06_RELEASE echo Run build_windows.ps1 to build P06 first. 1>&2
exit /b 1

:check_candidate
setlocal EnableDelayedExpansion
if defined P06_RELEASE if not "!P06_RELEASE!"=="!candidate!" exit /b
endlocal
set "package=%~dp0build\%candidate%"
if not exist "%package%\sidecar\runtime\python.exe" exit /b
"%package%\sidecar\runtime\python.exe" -X utf8 -B -I "%~dp0..\..\_tools\verify_p06_playtest.py" "%package%" 1>&2 && set "selected=%candidate%"
exit /b

:launch
"%~dp0build\%selected%\sidecar\runtime\python.exe" -B -I "%~dp0playtest.py" "%selected%" %*
exit /b %errorlevel%
