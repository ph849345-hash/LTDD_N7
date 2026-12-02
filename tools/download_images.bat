@echo off
chcp 65001 >nul
title SmartCook - Download Food Images

echo.
echo =====================================================
echo    SMARTCOOK - TỰ ĐỘNG DOWNLOAD ANH MON AN
echo    Khong can API Key!
echo =====================================================
echo.

cd /d "%~dp0.."

where python >nul 2>&1
if errorlevel 1 (
    echo [LOI] Khong tim thay Python.
    echo Cai Python tai: https://www.python.org/downloads/
    pause
    exit /b 1
)

echo [OK] Python san sang.
echo [INFO] Dang su dung LoremFlickr + Unsplash (mien phi, khong can key)
echo [INFO] Uoc tinh: 2-5 phut tuy toc do mang
echo.

python tools\download_food_images.py

echo.
pause
