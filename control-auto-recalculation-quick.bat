@echo off
setlocal enabledelayedexpansion

:: Quick Auto-Recalculation Control Script
:: Usage: control-auto-recalculation-quick.bat [start|stop|status]

set "action=%1"
set "backend_url=http://localhost:5000"
set "auth_token=your-admin-token"

if "%action%"=="" (
    echo.
    echo [ERROR] No action specified.
    echo.
    echo Usage: %~nx0 [start^|stop^|status]
    echo.
    echo Examples:
    echo   %~nx0 start    - Start auto-recalculation
    echo   %~nx0 stop     - Stop auto-recalculation  
    echo   %~nx0 status   - Check service status
    echo.
    pause
    exit /b 1
)

if /i "%action%"=="start" goto start_service
if /i "%action%"=="stop" goto stop_service
if /i "%action%"=="status" goto check_status

echo [ERROR] Invalid action: %action%
echo Valid actions: start, stop, status
pause
exit /b 1

:start_service
echo [INFO] Starting auto-recalculation service...
curl -X POST "%backend_url%/api/automation/start" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer %auth_token%" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo [SUCCESS] Auto-recalculation service started!
) else (
    echo [ERROR] Failed to start auto-recalculation service.
)
goto end

:stop_service
echo [INFO] Stopping auto-recalculation service...
curl -X POST "%backend_url%/api/automation/stop" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer %auth_token%" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo [SUCCESS] Auto-recalculation service stopped!
) else (
    echo [ERROR] Failed to stop auto-recalculation service.
)
goto end

:check_status
echo [INFO] Checking auto-recalculation service status...
curl -X GET "%backend_url%/api/automation/status" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer %auth_token%" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo [SUCCESS] Status retrieved successfully!
) else (
    echo [ERROR] Failed to get service status.
)
goto end

:end
echo.
pause
