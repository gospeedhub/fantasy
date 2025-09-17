# Firebase Standings Commands Reference
# =====================================
# This file contains all the commands needed to manage Firebase standings
# from initialization to simulation and testing.

# Prerequisites
# =============
# 1. Backend server running on http://localhost:5000
# 2. Firebase project configured and connected
# 3. PowerShell execution policy set to Bypass

# =============================================================================
# 1. INITIALIZATION COMMANDS
# =============================================================================

# Initialize standings in Firebase from mock data
# This loads the realistic standings.json data into Firestore
Write-Host "1. INITIALIZING STANDINGS IN FIREBASE" -ForegroundColor Green
Write-Host "=====================================" -ForegroundColor Green

# Initialize standings
$initResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/initialize" -Method POST -ContentType "application/json"
$initData = $initResponse.Content | ConvertFrom-Json
Write-Host "SUCCESS: $($initData.message)" -ForegroundColor Green

# =============================================================================
# 2. FETCHING COMMANDS
# =============================================================================

Write-Host "`n2. FETCHING STANDINGS DATA" -ForegroundColor Yellow
Write-Host "===========================" -ForegroundColor Yellow

# Get current standings from Firebase
Write-Host "Fetching current standings..." -ForegroundColor Cyan
$standingsResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
$standingsData = $standingsResponse.Content | ConvertFrom-Json

Write-Host "SUCCESS: Found $($standingsData.data.Count) teams" -ForegroundColor Green

# Display top 5 teams
Write-Host "`nCurrent Top 5:" -ForegroundColor Yellow
$standingsData.data | Sort-Object position | Select-Object -First 5 | ForEach-Object {
    Write-Host "$($_.position). $($_.teamName) - $($_.points) pts (GD: $($_.gd))" -ForegroundColor White
}

# Display bottom 5 teams
Write-Host "`nCurrent Bottom 5:" -ForegroundColor Yellow
$standingsData.data | Sort-Object position | Select-Object -Last 5 | ForEach-Object {
    Write-Host "$($_.position). $($_.teamName) - $($_.points) pts (GD: $($_.gd))" -ForegroundColor White
}

# =============================================================================
# 3. SIMULATION COMMANDS
# =============================================================================

Write-Host "`n3. SIMULATION COMMANDS" -ForegroundColor Magenta
Write-Host "=====================" -ForegroundColor Magenta

# Single simulation (3 changes)
Write-Host "Running single simulation (3 changes)..." -ForegroundColor Cyan
$body = @{ numChanges = 3 } | ConvertTo-Json
$simResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
$simData = $simResponse.Content | ConvertFrom-Json

Write-Host "SUCCESS: Simulated $($simData.updates.Count) changes" -ForegroundColor Green
foreach ($update in $simData.updates) {
    $updateStr = "Team $($update.teamId): $($update.type)"
    if ($update.result) { $updateStr += " ($($update.result))" }
    if ($update.goals) { $updateStr += " ($($update.goals) goals)" }
    Write-Host "   - $updateStr" -ForegroundColor Gray
}

# Custom simulation (5 changes)
Write-Host "`nRunning custom simulation (5 changes)..." -ForegroundColor Cyan
$body = @{ numChanges = 5 } | ConvertTo-Json
$simResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
$simData = $simResponse.Content | ConvertFrom-Json

Write-Host "SUCCESS: Simulated $($simData.updates.Count) changes" -ForegroundColor Green
foreach ($update in $simData.updates) {
    $updateStr = "Team $($update.teamId): $($update.type)"
    if ($update.result) { $updateStr += " ($($update.result))" }
    if ($update.goals) { $updateStr += " ($($update.goals) goals)" }
    Write-Host "   - $updateStr" -ForegroundColor Gray
}

# =============================================================================
# 4. MANUAL UPDATE COMMANDS
# =============================================================================

Write-Host "`n4. MANUAL UPDATE COMMANDS" -ForegroundColor Blue
Write-Host "==========================" -ForegroundColor Blue

# Manual goal scored update
Write-Host "Adding goal scored for Manchester City (Team 13)..." -ForegroundColor Cyan
$updateBody = @{
    updates = @(
        @{
            teamId = 13
            type = "goal_scored"
            goals = 1
        }
    )
} | ConvertTo-Json -Depth 3

$updateResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $updateBody -ContentType "application/json"
$updateData = $updateResponse.Content | ConvertFrom-Json
Write-Host "SUCCESS: $($updateData.message)" -ForegroundColor Green

# Manual match completed update
Write-Host "`nAdding match completed (win) for Arsenal (Team 1)..." -ForegroundColor Cyan
$updateBody = @{
    updates = @(
        @{
            teamId = 1
            type = "match_completed"
            result = "win"
        }
    )
} | ConvertTo-Json -Depth 3

$updateResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $updateBody -ContentType "application/json"
$updateData = $updateResponse.Content | ConvertFrom-Json
Write-Host "SUCCESS: $($updateData.message)" -ForegroundColor Green

# =============================================================================
# 5. VERIFICATION COMMANDS
# =============================================================================

Write-Host "`n5. VERIFICATION COMMANDS" -ForegroundColor Red
Write-Host "=========================" -ForegroundColor Red

# Verify standings after updates
Write-Host "Verifying standings after updates..." -ForegroundColor Cyan
$standingsResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
$standingsData = $standingsResponse.Content | ConvertFrom-Json

Write-Host "SUCCESS: Found $($standingsData.data.Count) teams" -ForegroundColor Green

# Display updated top 5
Write-Host "`nUpdated Top 5:" -ForegroundColor Yellow
$standingsData.data | Sort-Object position | Select-Object -First 5 | ForEach-Object {
    Write-Host "$($_.position). $($_.teamName) - $($_.points) pts (GD: $($_.gd))" -ForegroundColor White
}

# Check for position changes
Write-Host "`nTeams with position changes:" -ForegroundColor Yellow
$standingsData.data | Where-Object { $_.positionChanged -eq $true } | ForEach-Object {
    $changeIndicator = if ($_.position -lt $_.previousPosition) { "↑" } else { "↓" }
    Write-Host "$($_.position). $($_.teamName) $changeIndicator (was $($_.previousPosition))" -ForegroundColor White
}

# =============================================================================
# 6. BATCH OPERATIONS
# =============================================================================

Write-Host "`n6. BATCH OPERATIONS" -ForegroundColor DarkGreen
Write-Host "===================" -ForegroundColor DarkGreen

# Multiple updates in one request
Write-Host "Running batch updates..." -ForegroundColor Cyan
$batchBody = @{
    updates = @(
        @{
            teamId = 12
            type = "goal_scored"
            goals = 2
        },
        @{
            teamId = 18
            type = "match_completed"
            result = "draw"
        },
        @{
            teamId = 2
            type = "goal_conceded"
            goals = 1
        }
    )
} | ConvertTo-Json -Depth 3

$batchResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $batchBody -ContentType "application/json"
$batchData = $batchResponse.Content | ConvertFrom-Json
Write-Host "SUCCESS: Applied $($batchData.updates.Count) batch updates" -ForegroundColor Green

# =============================================================================
# 7. ERROR HANDLING EXAMPLES
# =============================================================================

Write-Host "`n7. ERROR HANDLING EXAMPLES" -ForegroundColor DarkRed
Write-Host "===========================" -ForegroundColor DarkRed

# Test with invalid team ID
Write-Host "Testing error handling with invalid team ID..." -ForegroundColor Cyan
try {
    $errorBody = @{
        updates = @(
            @{
                teamId = 999
                type = "goal_scored"
            }
        )
    } | ConvertTo-Json -Depth 3

    $errorResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $errorBody -ContentType "application/json"
    $errorData = $errorResponse.Content | ConvertFrom-Json
    Write-Host "Response: $($errorData.message)" -ForegroundColor Yellow
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

# =============================================================================
# 8. PERFORMANCE TESTING
# =============================================================================

Write-Host "`n8. PERFORMANCE TESTING" -ForegroundColor DarkMagenta
Write-Host "======================" -ForegroundColor DarkMagenta

# Test multiple rapid simulations
Write-Host "Running 5 rapid simulations..." -ForegroundColor Cyan
$startTime = Get-Date

for ($i = 1; $i -le 5; $i++) {
    $body = @{ numChanges = 2 } | ConvertTo-Json
    $simResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
    $simData = $simResponse.Content | ConvertFrom-Json
    Write-Host "Simulation $i: $($simData.updates.Count) changes" -ForegroundColor Gray
    Start-Sleep -Milliseconds 500
}

$endTime = Get-Date
$duration = ($endTime - $startTime).TotalSeconds
Write-Host "SUCCESS: Completed 5 simulations in $([math]::Round($duration, 2)) seconds" -ForegroundColor Green

# =============================================================================
# 9. SUMMARY AND STATISTICS
# =============================================================================

Write-Host "`n9. FINAL SUMMARY" -ForegroundColor DarkBlue
Write-Host "================" -ForegroundColor DarkBlue

# Get final standings
$finalResponse = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
$finalData = $finalResponse.Content | ConvertFrom-Json

Write-Host "Final Standings Summary:" -ForegroundColor Yellow
Write-Host "Total Teams: $($finalData.data.Count)" -ForegroundColor White
Write-Host "Leader: $($finalData.data | Sort-Object position | Select-Object -First 1 | ForEach-Object { \"$($_.teamName) ($($_.points) pts)\" })" -ForegroundColor White
Write-Host "Bottom Team: $($finalData.data | Sort-Object position | Select-Object -Last 1 | ForEach-Object { \"$($_.teamName) ($($_.points) pts)\" })" -ForegroundColor White

# Calculate league statistics
$totalPoints = ($finalData.data | Measure-Object -Property points -Sum).Sum
$avgPoints = [math]::Round($totalPoints / $finalData.data.Count, 2)
Write-Host "Average Points: $avgPoints" -ForegroundColor White

Write-Host "`nFirebase Standings Commands Completed Successfully!" -ForegroundColor Green
Write-Host "===================================================" -ForegroundColor Green
