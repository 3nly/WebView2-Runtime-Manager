@echo off
cd /d "%~dp0"
setlocal enabledelayedexpansion

>nul 2>&1 fltmc || (
    echo Requesting administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:MENU
cls
echo ============================================
echo    WebView2 Runtime Manager
echo ============================================
echo.
echo  1. Install WebView2 Runtime
echo  2. Remove WebView2 Runtime
echo  3. Check WebView2 Status
echo  4. Exit
echo.
choice /c 1234 /n /m "Select option [1-4]: "
if errorlevel 4 exit /b
if errorlevel 3 goto STATUS
if errorlevel 2 goto REMOVE
if errorlevel 1 goto INSTALL

:INSTALL
cls
echo === Install WebView2 Runtime ===
echo.

set SELECTED_CAB=
set CAB_COUNT=0
for %%f in (Microsoft.WebView2.FixedVersionRuntime.*.cab) do set /a CAB_COUNT+=1

if %CAB_COUNT%==0 goto NO_CAB
if %CAB_COUNT%==1 goto ONE_CAB

echo Multiple CAB files found:
echo.
set IDX=0
for %%f in (Microsoft.WebView2.FixedVersionRuntime.*.cab) do (
    set /a IDX+=1
    echo [!IDX!] %%f
)
echo.
set /p CAB_CHOICE="Select CAB number [1-%CAB_COUNT%]: "
if "%CAB_CHOICE%"=="" goto MENU
set IDX=0
for %%f in (Microsoft.WebView2.FixedVersionRuntime.*.cab) do (
    set /a IDX+=1
    if !IDX!==%CAB_CHOICE% set SELECTED_CAB=%%f
)
if "%SELECTED_CAB%"=="" (
    echo Invalid selection.
    timeout /t 2 >nul
    goto MENU
)
echo Selected: %SELECTED_CAB%
goto PROMPT_INSTALL

:ONE_CAB
for %%f in (Microsoft.WebView2.FixedVersionRuntime.*.cab) do set SELECTED_CAB=%%f
echo Found CAB: %SELECTED_CAB%
goto PROMPT_INSTALL

:NO_CAB
echo No CAB files found in this folder.
echo.
choice /c yn /n /m "Download from Microsoft? [y/n]: "
if errorlevel 2 (
    echo.
    goto MENU
)
echo.
set /p DL_ARCH="Architecture (x64/x86/arm64) [x64]: "
if "!DL_ARCH!"=="" set DL_ARCH=x64
set /p DL_VER="Version (Enter for latest): "
set /p INSTALL_PATH="Install path [C:\WebView2]: "
if "!INSTALL_PATH!"=="" set INSTALL_PATH=C:\WebView2
echo.

if "!DL_VER!"=="" (
    powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -arch !DL_ARCH! -ptpath "!INSTALL_PATH!" -dlpath "%cd%"
) else (
    powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -arch !DL_ARCH! -ptpath "!INSTALL_PATH!" -dlpath "%cd%" -ver !DL_VER!
)
goto DONE

:PROMPT_INSTALL
echo.
set /p INSTALL_PATH="Install path [C:\WebView2]: "
if "!INSTALL_PATH!"=="" set INSTALL_PATH=C:\WebView2
echo Installing from %SELECTED_CAB% to %INSTALL_PATH% ...
powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -cab "%SELECTED_CAB%" -ptpath "%INSTALL_PATH%"
goto DONE

:REMOVE
cls
echo === Remove WebView2 Runtime ===
echo.
set /p REMOVE_PATH="Install path (Enter to auto-detect): "
echo.
if "!REMOVE_PATH!"=="" (
    powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -remove
) else (
    powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -remove -ptpath "!REMOVE_PATH!"
)
goto DONE

:STATUS
cls
echo === WebView2 Runtime Status ===
echo.
powershell -ExecutionPolicy Bypass -File "%~dp0WebView2-Manager.ps1" -status
goto DONE

:DONE
echo.
pause
goto MENU
