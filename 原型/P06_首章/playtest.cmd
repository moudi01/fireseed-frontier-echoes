@echo off
setlocal DisableDelayedExpansion
rem Match the timestamp and hex ID format accepted by playtest.py.
for /f "delims=" %%B in ('dir /b /ad /o-n "%~dp0build\windows-*" 2^>nul ^| findstr /r /x "windows-........-......-......" ^| findstr /r /x "windows-[0-9][0-9]*-[0-9][0-9]*-[0-9a-f][0-9a-f]*"') do (
    if exist "%~dp0build\%%B\P06.exe" if exist "%~dp0build\%%B\sidecar\runtime\python.exe" (
        set "selected=%%B"
        if not defined P06_RELEASE goto launch
        setlocal EnableDelayedExpansion
        if "%%B"=="!P06_RELEASE!" (
            endlocal
            goto launch
        )
        endlocal
    )
)
if defined P06_RELEASE echo P06_RELEASE does not identify a complete build. 1>&2
if not defined P06_RELEASE echo Run build_windows.ps1 to build P06 first. 1>&2
exit /b 1
:launch
"%~dp0build\%selected%\sidecar\runtime\python.exe" -B -I "%~dp0playtest.py" "%selected%" %*
exit /b %errorlevel%
