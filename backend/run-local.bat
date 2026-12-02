@echo off
setlocal enabledelayedexpansion

title SmartCook Backend - Port 8080
cd /d "%~dp0"

echo ============================================
echo        SMARTCOOK BACKEND (SPRING BOOT)
echo ============================================
echo.

REM Auto-configure JDK 21 (avoid system JDK 25/26 incompatibility)
if exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
)

echo [INFO] JAVA_HOME = %JAVA_HOME%

REM Check if SmartCook Backend is already running on port 8080
powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri http://127.0.0.1:8080/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200 -and $r.Content -match 'SmartCook API') { exit 0 } else { exit 1 } } catch { exit 1 }"
if %errorlevel%==0 (
    echo [OK] SmartCook Backend is already running on http://localhost:8080
    echo      Close the existing Backend process first if you want a fresh restart.
    exit /b 0
)

REM Load optional backend\.env file (if created from .env.example)
if exist "%~dp0.env" (
    echo [INFO] Loading environment variables from backend\.env...
    for /f "usebackq tokens=1,* delims==" %%A in ("%~dp0.env") do (
        set "LINE=%%A"
        if not "!LINE!"=="" if not "!LINE:~0,1!"=="#" (
            set "%%A=%%B"
        )
    )
)

REM Default local dev flags if not provided
if "%DB_URL%"=="" set "DB_URL=jdbc:sqlserver://127.0.0.1:1433;databaseName=SmartCook;encrypt=true;trustServerCertificate=true"
if "%SMS_DEV_PREVIEW%"=="" set "SMS_DEV_PREVIEW=true"

echo [INFO] Starting Spring Boot on http://localhost:8080 ...
echo.
call mvn spring-boot:run
