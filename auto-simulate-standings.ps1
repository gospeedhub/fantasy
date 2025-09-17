# Firebase Standings Auto-Simulation Script
# Run this script to automatically simulate standings changes

param(
    [int]$IntervalSeconds = 30,
    [int]$NumChanges = 3,
    [string]$BaseUrl = "http://localhost:5000"
)

Write-Host "Starting Firebase Standings Auto-Simulation" -ForegroundColor Green
Write-Host "Interval: $IntervalSeconds seconds" -ForegroundColor Yellow
Write-Host "Changes per simulation: $NumChanges" -ForegroundColor Yellow
Write-Host "Base URL: $BaseUrl" -ForegroundColor Yellow
Write-Host ""

# Initialize standings first
Write-Host "Initializing standings..." -ForegroundColor Cyan
try {
    $initResponse = Invoke-WebRequest -Uri "$BaseUrl/api/standings/initialize" -Method POST -ContentType "application/json"
    $initData = $initResponse.Content | ConvertFrom-Json
    Write-Host "SUCCESS: $($initData.message)" -ForegroundColor Green
} catch {
    Write-Host "ERROR: Failed to initialize standings: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Make sure your backend is running on $BaseUrl" -ForegroundColor Yellow
    exit 1
}

Write-Host ""
Write-Host "Starting automated simulation..." -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop" -ForegroundColor Yellow
Write-Host ""

$simulationCount = 0

try {
    while ($true) {
        $simulationCount++
        $timestamp = Get-Date -Format 'HH:mm:ss'
        Write-Host "[$simulationCount] $timestamp - Simulating $NumChanges changes..." -ForegroundColor White
        
        try {
            # Simulate changes
            $body = @{
                numChanges = $NumChanges
            } | ConvertTo-Json
            
            $simResponse = Invoke-WebRequest -Uri "$BaseUrl/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"
            $simData = $simResponse.Content | ConvertFrom-Json
            
            Write-Host "SUCCESS: Simulated $($simData.updates.Count) changes" -ForegroundColor Green
            
            # Show updates
            foreach ($update in $simData.updates) {
                $updateStr = "Team $($update.teamId): $($update.type)"
                if ($update.result) { $updateStr += " ($($update.result))" }
                Write-Host "   - $updateStr" -ForegroundColor Gray
            }
            
            # Get current standings and show top 3
            try {
                $standingsResponse = Invoke-WebRequest -Uri "$BaseUrl/api/standings/firebase" -Method GET
                $standingsData = $standingsResponse.Content | ConvertFrom-Json
                $top3 = $standingsData.data | Sort-Object position | Select-Object -First 3
                
                Write-Host "Top 3: " -ForegroundColor Yellow -NoNewline
                $top3Str = ($top3 | ForEach-Object { "$($_.position). $($_.teamName) ($($_.points) pts)" }) -join ", "
                Write-Host $top3Str -ForegroundColor Yellow
                
            } catch {
                Write-Host "WARNING: Could not fetch current standings" -ForegroundColor Yellow
            }
            
        } catch {
            Write-Host "ERROR: Simulation failed: $($_.Exception.Message)" -ForegroundColor Red
        }
        
        Write-Host ""
        Start-Sleep -Seconds $IntervalSeconds
    }
} catch {
    Write-Host ""
    Write-Host "Simulation stopped by user" -ForegroundColor Yellow
    Write-Host "Total simulations run: $simulationCount" -ForegroundColor Cyan
}