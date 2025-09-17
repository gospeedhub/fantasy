# Test realistic standings
Write-Host "Testing Realistic Standings..." -ForegroundColor Green

try {
    $response = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
    $data = $response.Content | ConvertFrom-Json
    Write-Host "SUCCESS: Found $($data.data.Count) teams" -ForegroundColor Green
    
    Write-Host "Current Top 5:" -ForegroundColor Yellow
    $data.data | Sort-Object position | Select-Object -First 5 | ForEach-Object {
        Write-Host "$($_.position). $($_.teamName) - $($_.points) pts (GD: $($_.gd))" -ForegroundColor White
    }
    
    Write-Host "`nTesting realistic simulation..." -ForegroundColor Cyan
    $body = @{ numChanges = 2 } | ConvertTo-Json
    $simResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
    $simData = $simResponse.Content | ConvertFrom-Json
    Write-Host "SUCCESS: Simulated $($simData.updates.Count) changes" -ForegroundColor Green
    
    foreach ($update in $simData.updates) {
        $updateStr = "Team $($update.teamId): $($update.type)"
        if ($update.result) { $updateStr += " ($($update.result))" }
        if ($update.goals) { $updateStr += " ($($update.goals) goals)" }
        Write-Host "   - $updateStr" -ForegroundColor Gray
    }
    
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Make sure your backend is running on http://localhost:5000" -ForegroundColor Yellow
}
