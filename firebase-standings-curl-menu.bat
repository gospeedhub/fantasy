@echo off
echo Firebase Standings - cURL Commands Reference
echo ==========================================
echo.
echo Choose an option:
echo 1. Initialize standings
echo 2. Get current standings
echo 3. Simulate changes (3 changes)
echo 4. Simulate changes (5 changes)
echo 5. Add goal scored (Manchester City)
echo 6. Add match completed (Arsenal win)
echo 7. Batch updates (multiple changes)
echo 8. Test all endpoints
echo 9. Show top 5 teams
echo 10. Show teams with position changes
echo.
set /p choice="Enter your choice (1-10): "

if "%choice%"=="1" (
    echo Initializing standings...
    curl -X POST "http://localhost:5000/api/standings/initialize" -H "Content-Type: application/json"
) else if "%choice%"=="2" (
    echo Getting current standings...
    curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json"
) else if "%choice%"=="3" (
    echo Running simulation (3 changes)...
    curl -X POST "http://localhost:5000/api/standings/simulate" -H "Content-Type: application/json" -d "{\"numChanges\": 3}"
) else if "%choice%"=="4" (
    echo Running simulation (5 changes)...
    curl -X POST "http://localhost:5000/api/standings/simulate" -H "Content-Type: application/json" -d "{\"numChanges\": 5}"
) else if "%choice%"=="5" (
    echo Adding goal scored for Manchester City...
    curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d "{\"updates\":[{\"teamId\":13,\"type\":\"goal_scored\",\"goals\":1}]}"
) else if "%choice%"=="6" (
    echo Adding match completed (Arsenal win)...
    curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d "{\"updates\":[{\"teamId\":1,\"type\":\"match_completed\",\"result\":\"win\"}]}"
) else if "%choice%"=="7" (
    echo Running batch updates...
    curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d "{\"updates\":[{\"teamId\":12,\"type\":\"goal_scored\",\"goals\":2},{\"teamId\":18,\"type\":\"match_completed\",\"result\":\"draw\"},{\"teamId\":2,\"type\":\"goal_conceded\",\"goals\":1}]}"
) else if "%choice%"=="8" (
    echo Testing all endpoints...
    echo.
    echo 1. Testing Initialize...
    curl -X POST "http://localhost:5000/api/standings/initialize" -H "Content-Type: application/json" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 2. Testing Get Standings...
    curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 3. Testing Simulate...
    curl -X POST "http://localhost:5000/api/standings/simulate" -H "Content-Type: application/json" -d "{\"numChanges\":1}" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 4. Testing Update...
    curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d "{\"updates\":[{\"teamId\":13,\"type\":\"goal_scored\"}]}" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo Testing Complete!
) else if "%choice%"=="9" (
    echo Showing top 5 teams...
    curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json" -s | findstr /C:"teamName" /C:"points" /C:"position"
) else if "%choice%"=="10" (
    echo Showing teams with position changes...
    curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json" -s | findstr /C:"positionChanged" /C:"teamName"
) else (
    echo Invalid choice. Using default option 8 (Test all endpoints)...
    echo Testing all endpoints...
    echo.
    echo 1. Testing Initialize...
    curl -X POST "http://localhost:5000/api/standings/initialize" -H "Content-Type: application/json" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 2. Testing Get Standings...
    curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 3. Testing Simulate...
    curl -X POST "http://localhost:5000/api/standings/simulate" -H "Content-Type: application/json" -d "{\"numChanges\":1}" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo 4. Testing Update...
    curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d "{\"updates\":[{\"teamId\":13,\"type\":\"goal_scored\"}]}" -w "HTTP Status: %%{http_code}" -s
    echo.
    echo.
    echo Testing Complete!
)

echo.
pause
