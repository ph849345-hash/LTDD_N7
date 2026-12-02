@echo off
setlocal

title SmartCook Fullstack Launcher

set "ROOT=%~dp0"

echo.
echo ============================================
echo       SMARTCOOK FULLSTACK STARTUP
echo ============================================
echo.

REM Check backend launcher
if not exist "%ROOT%backend\run-local.bat" (
    echo [ERROR] backend\run-local.bat was not found.
    echo Please check your backend folder.
    pause
    exit /b 1
)

REM Check frontend project and launcher
if not exist "%ROOT%frontend\pubspec.yaml" (
    echo [ERROR] frontend\pubspec.yaml was not found.
    echo Please check your frontend folder.
    pause
    exit /b 1
)

if not exist "%ROOT%frontend\run-frontend.bat" (
    echo [ERROR] frontend\run-frontend.bat was not found.
    echo Please check your frontend folder.
    pause
    exit /b 1
)

REM Check Java
where java >nul 2>&1
if errorlevel 1 (
    if not exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
        echo [ERROR] Java was not found in PATH.
        echo Please install JDK 21 or configure JAVA_HOME.
        pause
        exit /b 1
    )
)

REM Check Maven
where mvn >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Maven ^(mvn^) was not found in PATH.
    echo Please install Maven 3.6.3 or later.
    pause
    exit /b 1
)

REM Check Flutter
where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Flutter was not found in PATH.
    echo Please install Flutter SDK and add it to PATH.
    pause
    exit /b 1
)

echo [1/2] Starting Backend...
start "SmartCook Backend - Port 8080" /D "%ROOT%backend" cmd /k "call run-local.bat"

REM Chi chay Flutter CLI khi da co san thiet bi / gia lap dang mo (vd: tu Android Studio),
REM khong tu dong khoi chay trinh gia lap doc lap ben ngoai.
set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
set "HAS_DEVICE=0"
if exist "%ADB%" (
    "%ADB%" start-server >nul 2>&1
    for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
        if "%%B"=="device" set "HAS_DEVICE=1"
    )
)

if "%HAS_DEVICE%"=="1" (
    echo [2/2] Android device/emulator detected. Starting Frontend...
    start "SmartCook Frontend - Flutter" /D "%ROOT%frontend" cmd /k "call run-frontend.bat"
) else (
    echo [2/2] Skip auto-launching standalone emulator.
    echo       Hay mo gia lap va nhan Run truc tiep trong Android Studio.
)

echo.
echo ============================================
echo        SMARTCOOK IS STARTING
echo ============================================
echo.
echo Backend API:   http://localhost:8080
echo Health Check:  http://localhost:8080/api/health
echo Emulator API:  http://10.0.2.2:8080
echo.
if "%HAS_DEVICE%"=="1" (
    echo Check the two new terminal windows.
) else (
    echo Backend terminal has been opened.
    echo Run the Flutter app/emulator directly from Android Studio.
)
echo.
echo You can close this launcher window.
echo ============================================

endlocal
