@echo off
setlocal enabledelayedexpansion
cd /d "%~sdp0"
set "ROOT_DIR=%~sdp0..\"
if exist "..\tools\ensure-ascii-root.ps1" (
    for /f "usebackq delims=" %%R in (`powershell -NoProfile -ExecutionPolicy Bypass -File "..\tools\ensure-ascii-root.ps1" -FromFrontend`) do set "ASCII_ROOT=%%R"
    if not "!ASCII_ROOT!"=="" (
        set "ROOT_DIR=!ASCII_ROOT!\"
        cd /d "!ASCII_ROOT!\frontend"
    )
)
if exist "%ROOT_DIR%.tools\flutter\bin\flutter.bat" (
    set "PATH=%ROOT_DIR%.tools\flutter\bin;!PATH!"
)
echo [1/2] Khoi tao / dong bo Flutter Web trong project...
call flutter create --platforms=web .
if errorlevel 1 goto error
echo [2/2] Hoan tat. Hay chay:
echo   flutter pub get
echo   run-web.bat
exit /b 0
:error
echo Co loi khi cau hinh Flutter Web. Kiem tra Flutter SDK bang lenh: flutter doctor
exit /b 1
