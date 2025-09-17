# Auto-Recalculation Control Script (PowerShell)
# Usage: .\control-auto-recalculation.ps1 [start|stop|status]

param(
    [Parameter(Position=0)]
    [ValidateSet("start", "stop", "status", "menu")]
    [string]$Action = "menu"
)

# Configuration
$BackendUrl = "http://localhost:3000"
$AuthToken = "your-admin-token"  # Replace with actual admin token

# Function to make API calls
function Invoke-AutoRecalculationAPI {
    param(
        [string]$Method,
        [string]$Endpoint,
        [string]$Description
    )
    
    Write-Host "[INFO] $Description" -ForegroundColor Yellow
    
    try {
        $headers = @{
            "Content-Type" = "application/json"
            "Authorization" = "Bearer $AuthToken"
        }
        
        $response = Invoke-RestMethod -Uri "$BackendUrl$Endpoint" -Method $Method -Headers $headers -TimeoutSec 30
        
        Write-Host "[SUCCESS] $Description completed successfully!" -ForegroundColor Green
        if ($response) {
            Write-Host "Response: $($response | ConvertTo-Json -Depth 3)" -ForegroundColor Cyan
        }
        return $true
    }
    catch {
        Write-Host "[ERROR] Failed to $Description" -ForegroundColor Red
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Function to show menu
function Show-Menu {
    Clear-Host
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "   AUTO-RECALCULATION CONTROL PANEL" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "This script controls the backend auto-recalculation" -ForegroundColor White
    Write-Host "feature that automatically recalculates rankings when" -ForegroundColor White
    Write-Host "documents are deleted from Firebase collections." -ForegroundColor White
    Write-Host ""
    Write-Host "Please select an option:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "[1] Start Auto-Recalculation" -ForegroundColor Green
    Write-Host "[2] Stop Auto-Recalculation" -ForegroundColor Red
    Write-Host "[3] Check Status" -ForegroundColor Blue
    Write-Host "[4] Test Auto-Recalculation (Delete Week 6)" -ForegroundColor Magenta
    Write-Host "[5] Exit" -ForegroundColor Gray
    Write-Host ""
}

# Function to handle menu selection
function Handle-MenuSelection {
    $choice = Read-Host "Enter your choice (1-5)"
    
    switch ($choice) {
        "1" { 
            Start-AutoRecalculation
            Read-Host "Press Enter to continue"
            Show-Menu
            Handle-MenuSelection
        }
        "2" { 
            Stop-AutoRecalculation
            Read-Host "Press Enter to continue"
            Show-Menu
            Handle-MenuSelection
        }
        "3" { 
            Check-Status
            Read-Host "Press Enter to continue"
            Show-Menu
            Handle-MenuSelection
        }
        "4" { 
            Test-AutoRecalculation
            Read-Host "Press Enter to continue"
            Show-Menu
            Handle-MenuSelection
        }
        "5" { 
            Write-Host "[INFO] Exiting Auto-Recalculation Control Panel..." -ForegroundColor Yellow
            Write-Host "Thank you for using the control panel!" -ForegroundColor Green
            exit 0
        }
        default { 
            Write-Host "Invalid choice. Please try again." -ForegroundColor Red
            Read-Host "Press Enter to continue"
            Show-Menu
            Handle-MenuSelection
        }
    }
}

# Function to start auto-recalculation
function Start-AutoRecalculation {
    $success = Invoke-AutoRecalculationAPI -Method "POST" -Endpoint "/api/automation/start" -Description "Starting auto-recalculation service"
    
    if ($success) {
        Write-Host ""
        Write-Host "The backend will now automatically recalculate rankings when:" -ForegroundColor Green
        Write-Host "- Documents are deleted from gameweekStandings collection" -ForegroundColor White
        Write-Host "- Documents are deleted from seasonalRankings collection" -ForegroundColor White
        Write-Host "- User teams are modified or deleted" -ForegroundColor White
        Write-Host "- Player stats are updated" -ForegroundColor White
    }
}

# Function to stop auto-recalculation
function Stop-AutoRecalculation {
    $success = Invoke-AutoRecalculationAPI -Method "POST" -Endpoint "/api/automation/stop" -Description "Stopping auto-recalculation service"
    
    if ($success) {
        Write-Host ""
        Write-Host "The backend will no longer automatically recalculate rankings." -ForegroundColor Yellow
        Write-Host "Manual recalculation will be required for any changes." -ForegroundColor Yellow
    }
}

# Function to check status
function Check-Status {
    $success = Invoke-AutoRecalculationAPI -Method "GET" -Endpoint "/api/automation/status" -Description "Checking auto-recalculation service status"
}

# Function to test auto-recalculation
function Test-AutoRecalculation {
    Write-Host "[WARNING] This will test auto-recalculation by deleting Week 6 data!" -ForegroundColor Red
    $confirm = Read-Host "Are you sure you want to proceed? (y/N)"
    
    if ($confirm -ne "y" -and $confirm -ne "Y") {
        Write-Host "Test cancelled." -ForegroundColor Yellow
        return
    }
    
    Write-Host ""
    Write-Host "[INFO] Testing auto-recalculation..." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Step 1: Deleting Week 6 document from gameweekStandings..." -ForegroundColor Yellow
    
    try {
        $headers = @{
            "Content-Type" = "application/json"
            "Authorization" = "Bearer $AuthToken"
        }
        
        $response = Invoke-RestMethod -Uri "$BackendUrl/api/weekly/gameweek/6/standings" -Method "DELETE" -Headers $headers -TimeoutSec 30
        
        Write-Host "[SUCCESS] Week 6 document deleted!" -ForegroundColor Green
        Write-Host ""
        Write-Host "If auto-recalculation is enabled, the backend should now:" -ForegroundColor Green
        Write-Host "- Detect the document deletion" -ForegroundColor White
        Write-Host "- Automatically recalculate Week 6 standings" -ForegroundColor White
        Write-Host "- Restore the document with updated data" -ForegroundColor White
        Write-Host ""
        Write-Host "Check the backend logs to see the recalculation process." -ForegroundColor Cyan
    }
    catch {
        Write-Host "[ERROR] Failed to delete Week 6 document." -ForegroundColor Red
        Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host ""
        Write-Host "Please check:" -ForegroundColor Yellow
        Write-Host "- Backend server is running on localhost:3000" -ForegroundColor White
        Write-Host "- Admin authentication token is valid" -ForegroundColor White
        Write-Host "- Week 6 document exists in gameweekStandings" -ForegroundColor White
    }
}

# Main execution
switch ($Action) {
    "start" { Start-AutoRecalculation }
    "stop" { Stop-AutoRecalculation }
    "status" { Check-Status }
    "menu" { 
        Show-Menu
        Handle-MenuSelection
    }
}

Write-Host ""
Read-Host "Press Enter to exit"
