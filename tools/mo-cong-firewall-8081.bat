@echo off
setlocal
title SmartCook - Mo cong Windows Firewall 8081 (ZeroTier / LAN)

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [INFO] Dang xin quyen Administrator de mo cong TCP 8081 tren Windows Firewall...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b 0
)

echo ==================================================
echo   MO CONG TCP 8081 CHO SMARTCOOK (ZEROTIER / LAN)
echo ==================================================
echo.

netsh advfirewall firewall delete rule name="SmartCook Backend 8081" >nul 2>&1
netsh advfirewall firewall add rule name="SmartCook Backend 8081" dir=in action=allow protocol=TCP localport=8081 profile=any enable=yes

if %errorlevel% equ 0 (
    echo.
    echo [OK] Da mo thanh cong cong TCP 8081 cho ZeroTier va Wi-Fi LAN!
    echo      Bay gio dien thoai co the goi vao IP ZeroTier hoac IP Wi-Fi cua may tinh.
) else (
    echo.
    echo [LOI] Khong them duoc rule Firewall. Vui long kiem tra lai Windows Defender Firewall.
)

echo.
pause
