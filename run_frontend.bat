@echo off
title DermaCare Android App
setlocal
echo ========================================================
echo       DermaCare Nepal Dermatology Platform - Android
echo ========================================================
cd /d "%~dp0Frontend"

echo Checking the backend (optional - local login works offline)...
curl.exe -fsS --max-time 3 http://127.0.0.1:8000/api/v1/health/ >nul 2>nul
if errorlevel 1 (
    echo Backend is not running. Continuing with on-device local login.
)

echo.
echo Connected Android devices:
call adb devices
echo.
set /p device_id="Enter the Android device ID shown above: "
if not defined device_id (
    echo No Android device ID entered.
    pause
    exit /b 1
)

echo Fetching Flutter dependencies...
call flutter pub get
if errorlevel 1 (
    echo Could not fetch Flutter dependencies.
    pause
    exit /b 1
)

echo Setting up USB backend forwarding (if backend is running)...
call adb -s "%device_id%" reverse tcp:8000 tcp:8000 >nul 2>nul

echo Launching DermaCare on %device_id%...
call flutter run -d "%device_id%" --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
pause
