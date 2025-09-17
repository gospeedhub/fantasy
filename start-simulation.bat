@echo off
echo Firebase Standings Auto-Simulation
echo ================================
echo.
echo Choose simulation speed:
echo 1. Very Fast (5 seconds)
echo 2. Fast (10 seconds) 
echo 3. Normal (30 seconds)
echo 4. Slow (60 seconds)
echo 5. Custom interval
echo.
set /p choice="Enter your choice (1-5): "

if "%choice%"=="1" (
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds 5
) else if "%choice%"=="2" (
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds 10
) else if "%choice%"=="3" (
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds 30
) else if "%choice%"=="4" (
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds 60
) else if "%choice%"=="5" (
    set /p custom="Enter custom interval in seconds: "
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds %custom%
) else (
    echo Invalid choice. Using default 30 seconds.
    powershell -ExecutionPolicy Bypass -File "auto-simulate-standings.ps1" -IntervalSeconds 30
)

pause