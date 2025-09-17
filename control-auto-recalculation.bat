@echo off
setlocal enabledelayedexpansion

:: Set colors for better visibility
color 0A

echo.
echo ========================================
echo    AUTO-RECALCULATION CONTROL PANEL
echo ========================================
echo.
echo This script controls the backend auto-recalculation
echo feature that automatically recalculates rankings when
echo documents are deleted from Firebase collections.
echo.

:menu
echo.
echo Please select an option:
echo.
echo [1] Start Auto-Recalculation
echo [2] Stop Auto-Recalculation  
echo [3] Check Status
echo [4] Test Auto-Recalculation (Delete Week 6)
echo [5] Exit
echo.
set /p choice="Enter your choice (1-5): "

if "%choice%"=="1" goto start_auto
if "%choice%"=="2" goto stop_auto
if "%choice%"=="3" goto check_status
if "%choice%"=="4" goto test_auto
if "%choice%"=="5" goto exit
echo Invalid choice. Please try again.
goto menu

:start_auto
echo.
echo [INFO] Starting auto-recalculation service...
echo.
curl -X POST "http://localhost:5000/api/automation/start" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer your-admin-token" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo.
    echo [SUCCESS] Auto-recalculation service started successfully!
    echo.
    echo The backend will now automatically recalculate rankings when:
    echo - Documents are deleted from gameweekStandings collection
    echo - Documents are deleted from seasonalRankings collection
    echo - User teams are modified or deleted
    echo - Player stats are updated
    echo.
) else (
    echo.
    echo [ERROR] Failed to start auto-recalculation service.
    echo Please check:
    echo - Backend server is running on localhost:3000
    echo - Admin authentication token is valid
    echo - Network connection is working
    echo.
)
pause
goto menu

:stop_auto
echo.
echo [INFO] Stopping auto-recalculation service...
echo.
curl -X POST "http://localhost:3000/api/automation/stop" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer your-admin-token" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo.
    echo [SUCCESS] Auto-recalculation service stopped successfully!
    echo.
    echo The backend will no longer automatically recalculate rankings.
    echo Manual recalculation will be required for any changes.
    echo.
) else (
    echo.
    echo [ERROR] Failed to stop auto-recalculation service.
    echo Please check:
    echo - Backend server is running on localhost:3000
    echo - Admin authentication token is valid
    echo - Network connection is working
    echo.
)
pause
goto menu

:check_status
echo.
echo [INFO] Checking auto-recalculation service status...
echo.
curl -X GET "http://localhost:3000/api/automation/status" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer your-admin-token" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo.
    echo [SUCCESS] Status retrieved successfully!
    echo.
) else (
    echo.
    echo [ERROR] Failed to get service status.
    echo Please check:
    echo - Backend server is running on localhost:3000
    echo - Admin authentication token is valid
    echo - Network connection is working
    echo.
)
pause
goto menu

:test_auto
echo.
echo [WARNING] This will test auto-recalculation by deleting Week 6 data!
echo.
set /p confirm="Are you sure you want to proceed? (y/N): "
if /i not "%confirm%"=="y" goto menu

echo.
echo [INFO] Testing auto-recalculation...
echo.
echo Step 1: Deleting Week 6 document from gameweekStandings...
echo.
curl -X DELETE "http://localhost:3000/api/weekly/gameweek/6/standings" ^
     -H "Content-Type: application/json" ^
     -H "Authorization: Bearer your-admin-token" ^
     --connect-timeout 10 ^
     --max-time 30

if !errorlevel! equ 0 (
    echo.
    echo [SUCCESS] Week 6 document deleted!
    echo.
    echo If auto-recalculation is enabled, the backend should now:
    echo - Detect the document deletion
    echo - Automatically recalculate Week 6 standings
    echo - Restore the document with updated data
    echo.
    echo Check the backend logs to see the recalculation process.
    echo.
) else (
    echo.
    echo [ERROR] Failed to delete Week 6 document.
    echo Please check:
    echo - Backend server is running on localhost:3000
    echo - Admin authentication token is valid
    echo - Week 6 document exists in gameweekStandings
    echo.
)
pause
goto menu

:exit
echo.
echo [INFO] Exiting Auto-Recalculation Control Panel...
echo.
echo Thank you for using the control panel!
echo.
pause
exit /b 0
