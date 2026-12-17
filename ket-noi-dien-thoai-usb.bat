@echo off
setlocal enabledelayedexpansion
title SmartCook - Ket noi dien thoai qua USB (Tu dong giu ket noi)

set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not exist "%ADB%" set "ADB=adb"

echo ==================================================
echo   KET NOI DIEN THOAI SMARTCOOK QUA USB (AUTO)
echo ==================================================
echo.
echo [INFO] Giu cua so nay mo (co the thu nho) trong luc demo.
echo [INFO] Neu cap USB bi long/cam lai, cong 8081 se tu dong noi lai.
echo.

"%ADB%" start-server >nul 2>&1

:loop
echo [%time%] Dang cho dien thoai Android qua USB...
"%ADB%" wait-for-device
for /f "skip=1 tokens=1,2" %%A in ('"%ADB%" devices') do (
    if "%%B"=="device" (
        "%ADB%" -s %%A reverse tcp:8081 tcp:8081 >nul 2>&1
        if not errorlevel 1 (
            echo [%time%] [OK] Da noi cong 8081 cho thiet bi %%A
        )
    )
)
powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri http://127.0.0.1:8081/api/health -UseBasicParsing -TimeoutSec 2; if ($r.StatusCode -eq 200) { exit 0 } else { exit 1 } } catch { exit 1 }"
if errorlevel 1 (
    echo [%time%] [CANH BAO] Backend cong 8081 chua chay! Hay mo backend\run-local.bat.
)
"%ADB%" wait-for-disconnect
echo [%time%] [CANH BAO] Cap USB vua ngat - dang cho cam lai...
goto loop
