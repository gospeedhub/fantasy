# Simple test script for Firebase standings
Write-Host "Testing Firebase Standings Endpoints..." -ForegroundColor Green

# Test initialization
Write-Host "1. Testing initialization..." -ForegroundColor Yellow
try {
    $initResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/initialize" -Method POST -ContentType "application/json"
    $initData = $initResponse.Content | ConvertFrom-Json
    Write-Host "SUCCESS: $($initData.message)" -ForegroundColor Green
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

# Test simulation
Write-Host "2. Testing simulation..." -ForegroundColor Yellow
try {
    $body = @{ numChanges = 2 } | ConvertTo-Json
    $simResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
    $simData = $simResponse.Content | ConvertFrom-Json
    Write-Host "SUCCESS: Simulated $($simData.updates.Count) changes" -ForegroundColor Green
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

# Test getting standings
Write-Host "3. Testing standings fetch..." -ForegroundColor Yellow
try {
    $standingsResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
    $standingsData = $standingsResponse.Content | ConvertFrom-Json
    Write-Host "SUCCESS: Found $($standingsData.data.Count) teams" -ForegroundColor Green
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "Test completed!" -ForegroundColor Cyan
