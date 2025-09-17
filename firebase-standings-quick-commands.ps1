# Firebase Standings - Quick Commands Reference
# ============================================
# Essential commands for Firebase standings management

# =============================================================================
# POWERSHELL COMMANDS
# =============================================================================

# 1. INITIALIZE STANDINGS
# ========================
# Load realistic standings data into Firebase
Invoke-WebRequest -Uri "http://localhost:5000/api/standings/initialize" -Method POST -ContentType "application/json"

# 2. GET CURRENT STANDINGS
# ========================
# Fetch current standings from Firebase
$response = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
$data = $response.Content | ConvertFrom-Json
$data.data | Sort-Object position | Select-Object -First 5

# 3. SIMULATE CHANGES
# ===================
# Run realistic simulation (default 3 changes)
$body = @{ numChanges = 3 } | ConvertTo-Json
Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body $body -ContentType "application/json"

# 4. MANUAL UPDATES
# =================
# Add goal scored
$update = @{
    updates = @(
        @{ teamId = 13; type = "goal_scored"; goals = 1 }
    )
} | ConvertTo-Json -Depth 3
Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $update -ContentType "application/json"

# Add match completed
$update = @{
    updates = @(
        @{ teamId = 1; type = "match_completed"; result = "win" }
    )
} | ConvertTo-Json -Depth 3
Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $update -ContentType "application/json"

# 5. BATCH UPDATES
# =================
# Multiple updates in one request
$batch = @{
    updates = @(
        @{ teamId = 12; type = "goal_scored"; goals = 2 },
        @{ teamId = 18; type = "match_completed"; result = "draw" },
        @{ teamId = 2; type = "goal_conceded"; goals = 1 }
    )
} | ConvertTo-Json -Depth 3
Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body $batch -ContentType "application/json"

# =============================================================================
# CURL COMMANDS (Alternative)
# =============================================================================

# 1. INITIALIZE STANDINGS (cURL)
# ===============================
# curl -X POST "http://localhost:5000/api/standings/initialize" -H "Content-Type: application/json"

# 2. GET CURRENT STANDINGS (cURL)
# ================================
# curl -X GET "http://localhost:5000/api/standings/firebase" -H "Content-Type: application/json"

# 3. SIMULATE CHANGES (cURL)
# ===========================
# curl -X POST "http://localhost:5000/api/standings/simulate" -H "Content-Type: application/json" -d '{"numChanges": 3}'

# 4. MANUAL UPDATES (cURL)
# =========================
# Add goal scored
# curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d '{"updates":[{"teamId":13,"type":"goal_scored","goals":1}]}'

# Add match completed
# curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d '{"updates":[{"teamId":1,"type":"match_completed","result":"win"}]}'

# 5. BATCH UPDATES (cURL)
# ========================
# curl -X POST "http://localhost:5000/api/standings/update" -H "Content-Type: application/json" -d '{"updates":[{"teamId":12,"type":"goal_scored","goals":2},{"teamId":18,"type":"match_completed","result":"draw"},{"teamId":2,"type":"goal_conceded","goals":1}]}'

# =============================================================================
# QUICK TESTING
# =============================================================================
# Test all endpoints quickly
Write-Host "Testing Firebase Standings Endpoints..." -ForegroundColor Green

# Initialize
try { 
    $init = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/initialize" -Method POST -ContentType "application/json"
    Write-Host "✓ Initialize: OK" -ForegroundColor Green 
} catch { Write-Host "✗ Initialize: FAILED" -ForegroundColor Red }

# Get standings
try { 
    $get = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/firebase" -Method GET
    Write-Host "✓ Get Standings: OK" -ForegroundColor Green 
} catch { Write-Host "✗ Get Standings: FAILED" -ForegroundColor Red }

# Simulate
try { 
    $sim = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/simulate" -Method POST -Body '{"numChanges":1}' -ContentType "application/json"
    Write-Host "✓ Simulate: OK" -ForegroundColor Green 
} catch { Write-Host "✗ Simulate: FAILED" -ForegroundColor Red }

# Update
try { 
    $upd = Invoke-WebRequest -Uri "http://localhost:5000/api/standings/update" -Method POST -Body '{"updates":[{"teamId":13,"type":"goal_scored"}]}' -ContentType "application/json"
    Write-Host "✓ Update: OK" -ForegroundColor Green 
} catch { Write-Host "✗ Update: FAILED" -ForegroundColor Red }

Write-Host "Testing Complete!" -ForegroundColor Cyan
