@echo off
setlocal enabledelayedexpansion

title SmartCook Fullstack Launcher

set "ROOT=%~sdp0"
cd /d "%ROOT%"
if exist "tools\ensure-ascii-root.ps1" (
    for /f "usebackq delims=" %%R in (`powershell -NoProfile -ExecutionPolicy Bypass -File "tools\ensure-ascii-root.ps1"`) do set "ASCII_ROOT=%%R"
    if not "!ASCII_ROOT!"=="" (
        set "ROOT=!ASCII_ROOT!\"
        cd /d "!ROOT!"
    )
)
set "MODE=%~1"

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

REM Check frontend project and launchers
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

if not exist "%ROOT%frontend\run-web.bat" (
    echo [ERROR] frontend\run-web.bat was not found.
    echo Please check your frontend folder.
    pause
    exit /b 1
)

REM Check Java
where java >nul 2>&1
if errorlevel 1 (
    if not exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
        if not exist "%USERPROFILE%\.gradle\jdks\eclipse_adoptium-21-amd64-windows.2\bin\java.exe" (
            echo [ERROR] Java was not found in PATH.
            echo Please install JDK 21 or configure JAVA_HOME.
            pause
            exit /b 1
        )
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

REM Check Flutter (prefer project-local .tools\flutter\bin under ASCII root)
if exist "%ROOT%.tools\flutter\bin\flutter.bat" (
    set "PATH=%ROOT%.tools\flutter\bin;!PATH!"
)

where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Flutter was not found in PATH or .tools\flutter\bin.
    echo Please install Flutter SDK and add flutter\bin to PATH.
    pause
    exit /b 1
)

REM Read SERVER_PORT from backend\.env if present, fallback 8081
set "API_PORT=8081"
if exist "%ROOT%backend\.env" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%ROOT%backend\.env") do (
        if /I "%%A"=="SERVER_PORT" if not "%%B"=="" set "API_PORT=%%B"
    )
)

echo [1/2] Starting Backend on port %API_PORT%...
start "SmartCook Backend - Port %API_PORT%" /D "%ROOT%backend" cmd /k "call run-local.bat"

set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
set "HAS_DEVICE=0"
if exist "%ADB%" (
    "%ADB%" start-server >nul 2>&1
    for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
        if "%%B"=="device" set "HAS_DEVICE=1"
    )
)

set "RUN_WEB=0"
set "RUN_ANDROID=0"
set "BACKEND_ONLY=0"
set "RUN_NGROK=0"

if /I "%MODE%"=="backend" (
    set "BACKEND_ONLY=1"
) else if /I "%MODE%"=="api" (
    set "BACKEND_ONLY=1"
) else if /I "%MODE%"=="ngrok" (
    set "BACKEND_ONLY=1"
    set "RUN_NGROK=1"
) else if /I "%MODE%"=="web" (
    set "RUN_WEB=1"
) else if /I "%MODE%"=="android" (
    set "RUN_ANDROID=1"
) else if /I "%MODE%"=="both" (
    set "RUN_WEB=1"
    set "RUN_ANDROID=1"
) else if "%HAS_DEVICE%"=="1" (
    echo.
    echo Phat hien thiet bi/may ao Android dang ket noi.
    echo   [1] Chay Flutter Web ^(Chrome/Edge - nhanh, muot^)
    echo   [2] Chay Android ^(Thiet bi/May ao^)
    echo   [3] Chay song song CA HAI ^(Web + Android^)
    echo   [4] Chi chay Full Backend ^(cho USB / Wi-Fi LAN^)
    echo   [5] Chay Full Backend + ngrok ^(Chia se qua 4G / Wi-Fi / APK^)
    choice /C 12345 /N /M "Chon che do (1/2/3/4/5): "
    if errorlevel 5 (
        set "BACKEND_ONLY=1"
        set "RUN_NGROK=1"
    ) else if errorlevel 4 (
        set "BACKEND_ONLY=1"
    ) else if errorlevel 3 (
        set "RUN_WEB=1"
        set "RUN_ANDROID=1"
    ) else if errorlevel 2 (
        set "RUN_ANDROID=1"
    ) else (
        set "RUN_WEB=1"
    )
) else (
    set "RUN_WEB=1"
)

if "%RUN_NGROK%"=="1" (
    if exist "%ROOT%tools\bat-ngrok.bat" (
        echo [2/2] Starting ngrok tunnel for port %API_PORT%...
        start "SmartCook ngrok - Port %API_PORT%" /D "%ROOT%" cmd /k "call tools\bat-ngrok.bat --no-backend-start"
    ) else (
        echo [WARN] Khong tim thay tools\bat-ngrok.bat.
    )
)

if "%RUN_WEB%"=="1" (
    echo [2/2] Starting Flutter Web...
    start "SmartCook Frontend - Web" /D "%ROOT%frontend" cmd /k "call run-web.bat"
)

if "%RUN_ANDROID%"=="1" (
    if "%HAS_DEVICE%"=="1" (
        echo [2/2] Android device/emulator detected. Starting Android Frontend...
        start "SmartCook Frontend - Android" /D "%ROOT%frontend" cmd /k "call run-frontend.bat"
    ) else (
        echo [2/2] Skip auto-launching standalone emulator.
        echo       Hay mo gia lap va nhan Run truc tiep trong Android Studio.
    )
)

echo.
echo ============================================
echo        SMARTCOOK IS STARTING
echo ============================================
echo.
echo Backend API:   http://localhost:%API_PORT%
echo Health Check:  http://localhost:%API_PORT%/api/health
powershell -NoProfile -Command "$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }; foreach ($ip in $ips) { if ($ip.InterfaceAlias -notmatch 'Loopback|vEthernet|ZeroTier') { Write-Host ('Wi-Fi/LAN IP:  ' + $ip.IPAddress + '  (http://' + $ip.IPAddress + ':%API_PORT%)') } }"
if "%RUN_NGROK%"=="1" (
    powershell -NoProfile -Command "$u=''; for ($i=0; $i -lt 12; $i++) { Start-Sleep -Milliseconds 700; try { $t = Invoke-RestMethod -Uri 'http://127.0.0.1:4040/api/tunnels' -TimeoutSec 1; $u = ($t.tunnels | Where-Object { $_.public_url -like 'https://*' } | Select-Object -First 1 -ExpandProperty public_url); if ($u) { break } } catch {} }; if ($u) { Write-Host ('ngrok URL:     ' + $u + '  (Dan link nay vao App dien thoai)') } else { Write-Host 'ngrok URL:     Xem cua so SmartCook ngrok (dong Forwarding https://...)' }"
)
if "%RUN_WEB%"=="1" echo Web App:       http://localhost:5500
if "%RUN_ANDROID%"=="1" echo Emulator API:  http://10.0.2.2:%API_PORT%
if "%BACKEND_ONLY%"=="1" if "%RUN_NGROK%"=="0" echo Che do:        Chi chay Full Backend + Database ^(USB / Wi-Fi LAN^)
if "%RUN_NGROK%"=="1" echo Che do:        Full Backend + Database + ngrok ^(Moi mang 4G / Wi-Fi^)
echo.
echo Tip: Chay "start-smartcook.bat ngrok", "backend", "web", "android", hoac "both".
echo ============================================

endlocal
