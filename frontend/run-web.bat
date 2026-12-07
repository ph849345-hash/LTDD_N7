@echo off
setlocal enabledelayedexpansion

title SmartCook Frontend - Flutter Web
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

REM Use project-local Flutter SDK under ASCII root if present
if exist "%ROOT_DIR%.tools\flutter\bin\flutter.bat" (
    set "PATH=%ROOT_DIR%.tools\flutter\bin;!PATH!"
)

where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Flutter was not found in PATH or .tools\flutter\bin.
    echo Please install Flutter SDK and add flutter\bin to PATH.
    pause
    exit /b 1
)

if not exist "%FRONTEND_DIR%web\index.html" (
    echo [INFO] Generating Flutter Web scaffolding...
    call flutter create --platforms=web .
    if errorlevel 1 (
        echo [ERROR] Failed to initialize Flutter Web.
        pause
        exit /b 1
    )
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

set "TARGET_DEVICE=web-server"
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" set "TARGET_DEVICE=chrome"
if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" set "TARGET_DEVICE=chrome"
if "%TARGET_DEVICE%"=="web-server" (
    if exist "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" set "TARGET_DEVICE=edge"
    if exist "C:\Program Files\Microsoft\Edge\Application\msedge.exe" set "TARGET_DEVICE=edge"
)

set "MODE=%~1"
if /I "%MODE%"=="demo" goto :run_demo

echo [INFO] Waiting briefly for Backend port %API_PORT%...
powershell -NoProfile -Command "$i=0; while ($i -lt 10) { try { $r = Invoke-WebRequest -Uri http://127.0.0.1:%API_PORT%/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200) { Write-Host '[OK] Backend API is UP!'; exit 0 } } catch {}; Start-Sleep -Seconds 2; $i++ }; exit 1"
if errorlevel 1 (
    echo.
    echo [WARN] Backend port %API_PORT% chua phan hoi.
    echo        Web van se mo o che do DEMO MODE de ban test giao dien ngay!
    echo        ^(Neu muon ket noi Backend + SQL Server, hay tao DB SmartCook va cau hinh backend\.env^)
    echo.
    goto :run_demo
)

echo.
echo [INFO] Launching SmartCook Web on %TARGET_DEVICE% ^(http://localhost:5500 -^> API: http://localhost:%API_PORT%^)...
echo        ^(Tip: Run "run-web.bat demo" if you want Demo Mode without Backend.^)
echo.
call flutter run --no-pub -d %TARGET_DEVICE% --web-port=5500 --dart-define=API_BASE_URL=http://localhost:%API_PORT% --dart-define=PHONE_PREVIEW=true
exit /b %errorlevel%

:run_demo
echo [INFO] Launching SmartCook Web in DEMO MODE on %TARGET_DEVICE% ^(http://localhost:5500^)...
echo.
call flutter run --no-pub -d %TARGET_DEVICE% --web-port=5500 --dart-define=PHONE_PREVIEW=true
exit /b %errorlevel%
