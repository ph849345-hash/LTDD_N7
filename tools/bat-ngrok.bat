@echo off
setlocal enabledelayedexpansion

title SmartCook ngrok Tunnel

set "SCRIPT_DIR=%~sdp0"
for %%I in ("%SCRIPT_DIR%..") do set "ROOT=%%~fI\"
cd /d "%ROOT%"

if exist "tools\ensure-ascii-root.ps1" (
    for /f "usebackq delims=" %%R in (`powershell -NoProfile -ExecutionPolicy Bypass -File "tools\ensure-ascii-root.ps1"`) do set "ASCII_ROOT=%%R"
    if not "!ASCII_ROOT!"=="" (
        set "ROOT=!ASCII_ROOT!\"
        cd /d "!ROOT!"
    )
)

set "NO_BACKEND_START=0"
if /I "%~1"=="--no-backend-start" set "NO_BACKEND_START=1"

set "API_PORT=8081"
if exist "%ROOT%backend\.env" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%ROOT%backend\.env") do (
        if /I "%%A"=="SERVER_PORT" if not "%%B"=="" set "API_PORT=%%B"
    )
)

set "NGROK_EXE="
for /f "usebackq delims=" %%N in (`where ngrok 2^>nul`) do (
    if "!NGROK_EXE!"=="" set "NGROK_EXE=%%N"
)
if "!NGROK_EXE!"=="" if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\ngrok.exe" (
    set "NGROK_EXE=%LOCALAPPDATA%\Microsoft\WindowsApps\ngrok.exe"
)
if "!NGROK_EXE!"=="" if exist "%LOCALAPPDATA%\ngrok\ngrok.exe" (
    set "NGROK_EXE=%LOCALAPPDATA%\ngrok\ngrok.exe"
)

if "!NGROK_EXE!"=="" (
    echo [ERROR] Chua tim thay ngrok.exe tren may tinh.
    echo Hay cai dat ngrok: winget install Ngrok.Ngrok
    pause
    exit /b 1
)

if "%NO_BACKEND_START%"=="0" (
    powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri http://127.0.0.1:%API_PORT%/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200 -and $r.Content -match 'SmartCook') { exit 0 } else { exit 1 } } catch { exit 1 }"
    if errorlevel 1 (
        echo [INFO] Dang khoi dong Backend SmartCook cong %API_PORT%...
        start "SmartCook Backend - Port %API_PORT%" /D "%ROOT%backend" cmd /k "call run-local.bat"
    ) else (
        echo [OK] Backend SmartCook da san sang tren cong %API_PORT%.
    )
)

"!NGROK_EXE!" config check >nul 2>&1
if errorlevel 1 (
    echo [ERROR] ngrok chua duoc cau hinh authtoken.
    echo Hay chay lenh sau 1 lan duy nhat:
    echo   ngrok config add-authtoken YOUR_NGROK_TOKEN
    pause
    exit /b 1
)

for /f "usebackq delims=" %%U in (`powershell -NoProfile -Command "try { $t = Invoke-RestMethod -Uri 'http://127.0.0.1:4040/api/tunnels' -TimeoutSec 1; ($t.tunnels | Where-Object { $_.public_url -like 'https://*' } | Select-Object -First 1 -ExpandProperty public_url) } catch {}"`) do set "EXISTING_URL=%%U"

if not "!EXISTING_URL!"=="" (
    echo.
    echo ============================================
    echo   NGROK DANG CHAY SAN
    echo ============================================
    echo   URL: !EXISTING_URL!
    echo   Hay copy URL tren dan vao muc May chu SmartCook trong App!
    echo ============================================
    exit /b 0
)

echo.
echo ============================================
echo   SMARTCOOK NGROK TUNNEL (PORT %API_PORT%)
echo ============================================
echo   Dang mo duong ham HTTPS ra internet...
echo   Sau khi ngrok hien dong "Forwarding  https://....",
echo   hay copy link https://... dan vao App dien thoai!
echo ============================================
echo.

"!NGROK_EXE!" http %API_PORT%
endlocal
