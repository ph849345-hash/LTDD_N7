@echo off
setlocal enabledelayedexpansion

title SmartCook Frontend - Flutter
cd /d "%~sdp0"
set "FRONTEND_DIR=%~sdp0"
set "ROOT_DIR=%~sdp0..\"
if exist "..\tools\ensure-ascii-root.ps1" (
    for /f "usebackq delims=" %%R in (`powershell -NoProfile -ExecutionPolicy Bypass -File "..\tools\ensure-ascii-root.ps1" -FromFrontend`) do set "ASCII_ROOT=%%R"
    if not "!ASCII_ROOT!"=="" (
        set "ROOT_DIR=!ASCII_ROOT!\"
        set "FRONTEND_DIR=!ASCII_ROOT!\frontend\"
        cd /d "!FRONTEND_DIR!"
    )
)

REM Auto-configure JDK 21 for Android Gradle build
if exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
) else if exist "%USERPROFILE%\.gradle\jdks\eclipse_adoptium-21-amd64-windows.2\bin\java.exe" (
    set "JAVA_HOME=%USERPROFILE%\.gradle\jdks\eclipse_adoptium-21-amd64-windows.2"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
)

REM Use project-local Flutter SDK under ASCII root if present
if exist "%ROOT_DIR%.tools\flutter\bin\flutter.bat" (
    set "PATH=%ROOT_DIR%.tools\flutter\bin;!PATH!"
)

set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"

REM Ensure adb server is started before checking devices (khong tu mo gia lap doc lap)
set "HAS_DEVICE=0"
set "IS_EMULATOR=0"
set "DEVICE_ID="
if exist "%ADB%" (
    "%ADB%" start-server >nul 2>&1
    for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
        if "%%B"=="device" (
            set "HAS_DEVICE=1"
            set "DEVICE_ID=%%A"
            echo %%A | findstr /B /I "emulator-" >nul && set "IS_EMULATOR=1"
        )
    )
)

if "%HAS_DEVICE%"=="0" (
    echo [INFO] Khong thay gia lap hay thiet bi Android nao dang ket noi.
    echo [INFO] Vui long chay gia lap va app truc tiep tren Android Studio.
    echo.
    exit /b 0
) else (
    echo [OK] Android device/emulator detected ^(%DEVICE_ID%^).
)

if not exist "%FRONTEND_DIR%.dart_tool" (
    echo [INFO] Running flutter pub get...
    call flutter pub get
)

REM Read SERVER_PORT from backend\.env if present, fallback 8081
set "API_PORT=8081"
if exist "%ROOT_DIR%backend\.env" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%ROOT_DIR%backend\.env") do (
        if /I "%%A"=="SERVER_PORT" if not "%%B"=="" set "API_PORT=%%B"
    )
)

set "TARGET_API_URL=http://10.0.2.2:%API_PORT%"
if "%IS_EMULATOR%"=="0" (
    "%ADB%" -s "%DEVICE_ID%" reverse tcp:%API_PORT% tcp:%API_PORT% >nul 2>&1
    set "TARGET_API_URL=http://127.0.0.1:%API_PORT%"
    echo [OK] Physical Android phone detected - enabled USB adb reverse tcp:%API_PORT%.
)

echo [INFO] Waiting briefly for Backend port %API_PORT%...
powershell -NoProfile -Command "$i=0; while ($i -lt 20) { try { $r = Invoke-WebRequest -Uri http://127.0.0.1:%API_PORT%/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200) { Write-Host '[OK] Backend API is UP!'; break } } catch {}; Start-Sleep -Seconds 2; $i++ }"

echo.
echo [INFO] Launching SmartCook Flutter App ^(API: %TARGET_API_URL%^)...
echo.
call flutter run --dart-define=API_BASE_URL=%TARGET_API_URL%
