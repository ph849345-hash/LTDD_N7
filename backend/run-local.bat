@echo off
setlocal enabledelayedexpansion

cd /d "%~sdp0"

REM Auto-configure JDK 21 (avoid system JDK 24/25/26 incompatibility)
if exist "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
) else if exist "%USERPROFILE%\.gradle\jdks\eclipse_adoptium-21-amd64-windows.2\bin\java.exe" (
    set "JAVA_HOME=%USERPROFILE%\.gradle\jdks\eclipse_adoptium-21-amd64-windows.2"
    set "PATH=!JAVA_HOME!\bin;!PATH!"
)

REM Load optional backend\.env file (if created from .env.example)
if exist "%~sdp0.env" (
    echo [INFO] Loading environment variables from backend\.env...
    for /f "usebackq tokens=1,* delims==" %%A in ("%~sdp0.env") do (
        set "LINE=%%A"
        if not "!LINE!"=="" if not "!LINE:~0,1!"=="#" (
            set "%%A=%%B"
        )
    )
)

REM Default local dev flags if not provided
if "%SERVER_PORT%"=="" set "SERVER_PORT=8081"
if "%DB_URL%"=="" set "DB_URL=jdbc:sqlserver://127.0.0.1:1433;databaseName=SmartCook;encrypt=true;trustServerCertificate=true"
if "%SMS_PROVIDER%"=="" set "SMS_PROVIDER=unconfigured"
if "%SMS_DEV_PREVIEW%"=="" (
    if /I "%SMS_PROVIDER%"=="unconfigured" (
        set "SMS_DEV_PREVIEW=true"
    ) else (
        set "SMS_DEV_PREVIEW=false"
    )
)

title SmartCook Backend - Port %SERVER_PORT%

echo ============================================
echo        SMARTCOOK BACKEND (SPRING BOOT)
echo ============================================
echo.
echo [INFO] JAVA_HOME   = %JAVA_HOME%
echo [INFO] SERVER_PORT = %SERVER_PORT%

powershell -NoProfile -Command "$ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }; foreach ($ip in $ips) { if ($ip.InterfaceAlias -match 'ZeroTier') { Write-Host ('[ZeroTier IP] http://' + $ip.IPAddress + ':%SERVER_PORT%  (Nhap ' + $ip.IPAddress + ' vao App)') } elseif ($ip.InterfaceAlias -notmatch 'Loopback|vEthernet') { Write-Host ('[Wi-Fi/LAN  ] http://' + $ip.IPAddress + ':%SERVER_PORT%  (' + $ip.InterfaceAlias + ')') } }; $fw = Get-NetFirewallRule -DisplayName 'SmartCook Backend %SERVER_PORT%' -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' }; if (-not $fw) { Write-Host '[FIREWALL   ] Chua mo cong %SERVER_PORT%. Neu dien thoai ZeroTier/Wi-Fi bi timeout, hay chay tools\mo-cong-firewall-8081.bat (Run as admin).' }"
echo.

REM Check if SmartCook Backend is already running on configured port
powershell -NoProfile -Command "try { $r = Invoke-WebRequest -Uri http://127.0.0.1:%SERVER_PORT%/api/health -UseBasicParsing -TimeoutSec 1; if ($r.StatusCode -eq 200 -and $r.Content -match 'SmartCook API') { exit 0 } else { exit 1 } } catch { exit 1 }"
if %errorlevel%==0 (
    echo [OK] SmartCook Backend is already running on http://localhost:%SERVER_PORT%
    echo      Close the existing Backend process first if you want a fresh restart.
    exit /b 0
)

echo [INFO] Starting Spring Boot on http://localhost:%SERVER_PORT% ...
echo.
set "MAVEN_OPTS=%MAVEN_OPTS% -Dfile.encoding=UTF-8"
call mvn spring-boot:run -Dspring-boot.run.jvmArguments="-Dfile.encoding=UTF-8"
