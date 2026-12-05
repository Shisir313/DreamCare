@echo off
title DermaCare Android App
setlocal
echo ========================================================
echo       DermaCare Nepal Dermatology Platform - Android
echo ========================================================
cd /d "%~dp0Frontend"

echo Checking the backend (optional - local login works offline)...
set "api_base_url="
curl.exe -fsS --max-time 3 http://127.0.0.1:8000/api/v1/health/ >nul 2>nul
if errorlevel 1 (
    echo Backend is not running. Continuing with on-device local login.
) else (
    set "api_base_url=http://127.0.0.1:8000/api/v1"
    echo Backend is available. The app will use the local API.
)

echo.
echo Connected Android devices:
call adb devices
echo.
set "device_id="
set /p device_id="Enter the Android device ID (or press Enter to auto-select): "
if defined device_id (
    for /f "tokens=1" %%i in ("%device_id%") do set "device_id=%%i"
) else (
    for /f "skip=1 tokens=1,2" %%a in ('adb devices') do (
        if "%%b"=="device" if not defined device_id set "device_id=%%a"
    )
)
if not defined device_id (
    echo No connected Android device found.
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

echo Launching Dreamcare on %device_id%...
if defined api_base_url (
    call flutter run -d "%device_id%" --dart-define=API_BASE_URL=%api_base_url%
) else (
    call flutter run -d "%device_id%"
)
pause
