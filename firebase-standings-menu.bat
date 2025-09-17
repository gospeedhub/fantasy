@echo off
echo Firebase Standings Commands
echo ==========================
echo.
echo Choose an option:
echo 1. Run comprehensive commands (full test)
echo 2. Run quick commands (essential only)
echo 3. Test all endpoints
echo 4. Initialize standings only
echo 5. Run simulation only
echo 6. Get current standings
echo.
set /p choice="Enter your choice (1-6): "

if "%choice%"=="1" (
    echo Running comprehensive Firebase standings commands...
    powershell -ExecutionPolicy Bypass -File "firebase-standings-commands.ps1"
) else if "%choice%"=="2" (
    echo Running quick Firebase standings commands...
    powershell -ExecutionPolicy Bypass -File "firebase-standings-quick-commands.ps1"
) else if "%choice%"=="3" (
    echo Testing all endpoints...
    powershell -ExecutionPolicy Bypass -Command "Write-Host 'Testing Firebase Standings Endpoints...' -ForegroundColor Green; try { $init = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/initialize' -Method POST -ContentType 'application/json'; Write-Host '✓ Initialize: OK' -ForegroundColor Green } catch { Write-Host '✗ Initialize: FAILED' -ForegroundColor Red }; try { $get = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/firebase' -Method GET; Write-Host '✓ Get Standings: OK' -ForegroundColor Green } catch { Write-Host '✗ Get Standings: FAILED' -ForegroundColor Red }; try { $sim = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/simulate' -Method POST -Body '{\"numChanges\":1}' -ContentType 'application/json'; Write-Host '✓ Simulate: OK' -ForegroundColor Green } catch { Write-Host '✗ Simulate: FAILED' -ForegroundColor Red }; try { $upd = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/update' -Method POST -Body '{\"updates\":[{\"teamId\":13,\"type\":\"goal_scored\"}]}' -ContentType 'application/json'; Write-Host '✓ Update: OK' -ForegroundColor Green } catch { Write-Host '✗ Update: FAILED' -ForegroundColor Red }; Write-Host 'Testing Complete!' -ForegroundColor Cyan"
) else if "%choice%"=="4" (
    echo Initializing standings...
    powershell -ExecutionPolicy Bypass -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/initialize' -Method POST -ContentType 'application/json'; $data = $response.Content | ConvertFrom-Json; Write-Host 'SUCCESS: Standings initialized' -ForegroundColor Green } catch { Write-Host 'ERROR: Failed to initialize' -ForegroundColor Red }"
) else if "%choice%"=="5" (
    echo Running simulation...
    powershell -ExecutionPolicy Bypass -Command "try { $body = @{ numChanges = 3 } | ConvertTo-Json; $response = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/simulate' -Method POST -Body $body -ContentType 'application/json'; $data = $response.Content | ConvertFrom-Json; Write-Host 'SUCCESS: Simulated changes' -ForegroundColor Green } catch { Write-Host 'ERROR: Simulation failed' -ForegroundColor Red }"
) else if "%choice%"=="6" (
    echo Getting current standings...
    powershell -ExecutionPolicy Bypass -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/firebase' -Method GET; $data = $response.Content | ConvertFrom-Json; Write-Host 'SUCCESS: Found teams' -ForegroundColor Green; $data.data | Sort-Object position | Select-Object -First 5 | ForEach-Object { Write-Host \"$($_.position). $($_.teamName) - $($_.points) pts\" -ForegroundColor Yellow } } catch { Write-Host 'ERROR: Failed to get standings' -ForegroundColor Red }"
) else (
    echo Invalid choice. Using default option 3 (Test all endpoints)...
    powershell -ExecutionPolicy Bypass -Command "Write-Host 'Testing Firebase Standings Endpoints...' -ForegroundColor Green; try { $init = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/initialize' -Method POST -ContentType 'application/json'; Write-Host '✓ Initialize: OK' -ForegroundColor Green } catch { Write-Host '✗ Initialize: FAILED' -ForegroundColor Red }; try { $get = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/firebase' -Method GET; Write-Host '✓ Get Standings: OK' -ForegroundColor Green } catch { Write-Host '✗ Get Standings: FAILED' -ForegroundColor Red }; try { $sim = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/simulate' -Method POST -Body '{\"numChanges\":1}' -ContentType 'application/json'; Write-Host '✓ Simulate: OK' -ForegroundColor Green } catch { Write-Host '✗ Simulate: FAILED' -ForegroundColor Red }; try { $upd = Invoke-WebRequest -Uri 'http://localhost:5000/api/standings/update' -Method POST -Body '{\"updates\":[{\"teamId\":13,\"type\":\"goal_scored\"}]}' -ContentType 'application/json'; Write-Host '✓ Update: OK' -ForegroundColor Green } catch { Write-Host '✗ Update: FAILED' -ForegroundColor Red }; Write-Host 'Testing Complete!' -ForegroundColor Cyan"
)

echo.
pause
