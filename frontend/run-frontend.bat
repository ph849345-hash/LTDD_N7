@echo off
setlocal enabledelayedexpansion

title SmartCook Frontend - Flutter
cd /d "%~dp0"

echo ============================================
echo         SMARTCOOK FRONTEND (FLUTTER)
echo ============================================
echo.

REM Auto-configure JDK 21 for Android Gradle build
if exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
)

set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"

REM Ensure adb server is started before checking devices (khong tu mo gia lap doc lap)
set "HAS_DEVICE=0"
if exist "%ADB%" (
    "%ADB%" start-server >nul 2>&1
    for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
        if "%%B"=="device" set "HAS_DEVICE=1"
    )
)

if "%HAS_DEVICE%"=="0" (
    echo [INFO] Khong thay gia lap hay thiet bi Android nao dang ket noi.
    echo [INFO] Vui long chay gia lap va app truc tiep tren Android Studio.
    echo.
    exit /b 0
) else (
    echo [OK] Android device/emulator detected.
)

if not exist "%~dp0.dart_tool" (
    echo [INFO] Running flutter pub get...
    call flutter pub get
)

echo [INFO] Waiting briefly for Backend port 8080...
powershell -NoProfile -Command "$i=0; while ($i -lt 20) { try { $r = Invoke-WebRequest -Uri http://127.0.0.1:8080/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200) { Write-Host '[OK] Backend API is UP!'; break } } catch {}; Start-Sleep -Seconds 2; $i++ }"

echo.
echo [INFO] Launching SmartCook Flutter App (API: http://10.0.2.2:8080)...
echo.
call flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
