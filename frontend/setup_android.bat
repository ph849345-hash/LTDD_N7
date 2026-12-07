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
set TMP_PROJECT=%TEMP%\smartcook_flutter_android_seed
if exist "%TMP_PROJECT%" rmdir /s /q "%TMP_PROJECT%"
echo [1/3] Tao khung Android bang Flutter SDK...
call flutter create --platforms=android --org vn.smartcook --project-name smartcook "%TMP_PROJECT%"
if errorlevel 1 goto error
if exist android rmdir /s /q android
echo [2/3] Sao chep Android platform vao project...
xcopy "%TMP_PROJECT%\android" "android\" /E /I /Y >nul
if errorlevel 1 goto error
copy /Y "android_overrides\AndroidManifest.xml" "android\app\src\main\AndroidManifest.xml" >nul
if not exist "android\app\src\main\kotlin\vn\smartcook\smartcook" mkdir "android\app\src\main\kotlin\vn\smartcook\smartcook"
copy /Y "android_overrides\MainActivity.kt" "android\app\src\main\kotlin\vn\smartcook\smartcook\MainActivity.kt" >nul
rmdir /s /q "%TMP_PROJECT%"
echo [3/3] Hoan tat. Hay chay: flutter pub get
echo Sau do: flutter run
exit /b 0
:error
echo Co loi khi tao Android platform. Kiem tra Flutter SDK bang lenh: flutter doctor
exit /b 1
