# Firebase Standings - Quick Commands Reference (cURL)
# ====================================================
# Essential commands for Firebase standings management using cURL

# 1. INITIALIZE STANDINGS
# ========================
# Load realistic standings data into Firebase
curl -X POST "http://localhost:5000/api/standings/initialize" \
  -H "Content-Type: application/json"

# 2. GET CURRENT STANDINGS
# ========================
# Fetch current standings from Firebase
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json"

# 3. SIMULATE CHANGES
# ===================
# Run realistic simulation (default 3 changes)
curl -X POST "http://localhost:5000/api/standings/simulate" \
  -H "Content-Type: application/json" \
  -d '{"numChanges": 3}'

# 4. MANUAL UPDATES
# =================
# Add goal scored
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{
    "updates": [
      {
        "teamId": 13,
        "type": "goal_scored",
        "goals": 1
      }
    ]
  }'

# Add match completed
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{
    "updates": [
      {
        "teamId": 1,
        "type": "match_completed",
        "result": "win"
      }
    ]
  }'

# 5. BATCH UPDATES
# =================
# Multiple updates in one request
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{
    "updates": [
      {
        "teamId": 12,
        "type": "goal_scored",
        "goals": 2
      },
      {
        "teamId": 18,
        "type": "match_completed",
        "result": "draw"
      },
      {
        "teamId": 2,
        "type": "goal_conceded",
        "goals": 1
      }
    ]
  }'

# 6. QUICK TESTING
# =================
# Test all endpoints quickly

echo "Testing Firebase Standings Endpoints..."

# Initialize
echo "Testing Initialize..."
curl -X POST "http://localhost:5000/api/standings/initialize" \
  -H "Content-Type: application/json" \
  -w "\nHTTP Status: %{http_code}\n" \
  -s

echo ""

# Get standings
echo "Testing Get Standings..."
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json" \
  -w "\nHTTP Status: %{http_code}\n" \
  -s

echo ""

# Simulate
echo "Testing Simulate..."
curl -X POST "http://localhost:5000/api/standings/simulate" \
  -H "Content-Type: application/json" \
  -d '{"numChanges": 1}' \
  -w "\nHTTP Status: %{http_code}\n" \
  -s

echo ""

# Update
echo "Testing Update..."
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{"updates":[{"teamId":13,"type":"goal_scored"}]}' \
  -w "\nHTTP Status: %{http_code}\n" \
  -s

echo ""
echo "Testing Complete!"

# 7. ADVANCED EXAMPLES
# ====================

# Custom simulation with more changes
curl -X POST "http://localhost:5000/api/standings/simulate" \
  -H "Content-Type: application/json" \
  -d '{"numChanges": 5}'

# Multiple goal updates
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{
    "updates": [
      {
        "teamId": 13,
        "type": "goal_scored",
        "goals": 3
      },
      {
        "teamId": 1,
        "type": "goal_conceded",
        "goals": 2
      }
    ]
  }'

# Complex match scenarios
curl -X POST "http://localhost:5000/api/standings/update" \
  -H "Content-Type: application/json" \
  -d '{
    "updates": [
      {
        "teamId": 12,
        "type": "match_completed",
        "result": "win"
      },
      {
        "teamId": 18,
        "type": "match_completed",
        "result": "loss"
      },
      {
        "teamId": 2,
        "type": "match_completed",
        "result": "draw"
      }
    ]
  }'

# 8. VERIFICATION COMMANDS
# =========================

# Get standings with pretty formatting (requires jq)
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json" \
  -s | jq '.data | sort_by(.position) | .[0:5]'

# Get standings and show only top 3 teams
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json" \
  -s | jq '.data | sort_by(.position) | .[0:3] | .[] | "\(.position). \(.teamName) - \(.points) pts"'

# Count total teams
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json" \
  -s | jq '.data | length'

# Show teams with position changes
curl -X GET "http://localhost:5000/api/standings/firebase" \
  -H "Content-Type: application/json" \
  -s | jq '.data | .[] | select(.positionChanged == true) | "\(.teamName) moved from \(.previousPosition) to \(.position)"'
