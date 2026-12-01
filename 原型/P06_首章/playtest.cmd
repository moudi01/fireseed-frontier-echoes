@echo off
setlocal DisableDelayedExpansion
rem Use a host interpreter even when the recorded game package is incomplete.
set "python=%~dp0..\..\local\p03_sol4_20261105\dist\p03-windows-x64-write-candidate5\runtime\python.exe"
if exist "%python%" "%python%" -B -I -c "pass" >nul 2>&1 && goto launch
rem Standalone playtest workspaces can use their packaged interpreter.
for /f "delims=" %%B in ('dir /b /ad /o-n "%~dp0build\windows-*" 2^>nul ^| findstr /r /x "windows-........-......-......" ^| findstr /r /x "windows-[0-9][0-9]*-[0-9][0-9]*-[0-9a-f][0-9a-f]*"') do (
    if exist "%~dp0build\%%B\sidecar\runtime\python.exe" (
        "%~dp0build\%%B\sidecar\runtime\python.exe" -B -I -c "pass" >nul 2>&1 && (
            set "python=%~dp0build\%%B\sidecar\runtime\python.exe"
            goto launch
        )
    )
)
echo No P06 playtest Python runtime is available. 1>&2
exit /b 1
:launch
"%python%" -X utf8 -B -I "%~dp0..\..\_tools\verify_p06_playtest.py" --launch %*
exit /b %errorlevel%
