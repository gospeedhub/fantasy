# Quick Start: Real Backend with Mock Data

## 🚀 Get Started in 3 Steps

### Step 1: Start the Real Backend Server

```bash
cd backend
npm install
npm start
```

**Expected Output:**
```
Fantasy League Backend with Referral System is running!
 Server running on port 5000
 Environment: development
Firebase Status: Connected

 Available Endpoints:
  GET  /
  GET  /health
  GET  /firebase-status
  POST /api/auth/register
  GET  /api/referral/stats/:userId
  GET  /api/referral/hierarchy/:userId
  POST /api/referral/validate-code-public
  POST /api/referral/validate-code
  GET  /api/points/transactions/:userId
  POST /api/referral/generate-code

 League Endpoints:
  POST /api/leagues/create
  POST /api/leagues/join
  GET  /api/leagues/my-leagues
  GET  /api/leagues/:leagueId
  POST /api/leagues/:leagueId/team
  GET  /api/leagues/:leagueId/team
  GET  /api/leagues/:leagueId/teams
  PATCH /api/leagues/:leagueId/status
  DELETE /api/leagues/:leagueId

 Scoring Endpoints:
  GET  /api/scoring/config
  PUT  /api/scoring/config
  GET  /api/scoring/players/:playerId/statistics
  POST /api/scoring/ingest/events
  POST /api/scoring/recompute
  GET  /api/scoring/points
  GET  /api/scoring/leaderboard
  POST /api/scoring/test

 Prediction Endpoints:
  POST /api/predictions/season-winner
  GET  /api/predictions/season-winner/:leagueId
  GET  /api/predictions/season-winner/league/:leagueId
  POST /api/predictions/weekly-match
  GET  /api/predictions/weekly-match/:matchId
  GET  /api/predictions/weekly-match/league/:leagueId
  GET  /api/predictions/upcoming-matches/:leagueId
  GET  /api/predictions/stats/:leagueId
  GET  /api/predictions/leaderboard/:leagueId
  POST /api/predictions/admin/process-match-result
  POST /api/predictions/admin/process-season-end

 Premier League Endpoints:
  GET  /api/premier-league/teams
  GET  /api/premier-league/teams/:teamId
  GET  /api/premier-league/teams/:teamId/players
  GET  /api/premier-league/teams/:teamId/stats
  GET  /api/premier-league/table
  GET  /api/premier-league/fixtures
  GET  /api/premier-league/formations
  GET  /api/premier-league/players/:playerId/stats

 Mock Data Endpoints (using real backend):
  GET  /api/mock/health
  GET  /api/mock/players
  GET  /api/mock/players/:id
  GET  /api/mock/players/:id/statistics
  GET  /api/mock/teams
  GET  /api/mock/teams/:id
  POST /api/mock/teams
  PUT  /api/mock/teams
  GET  /api/mock/fixtures
  GET  /api/mock/fixtures/:id
  GET  /api/mock/matches/completed
  GET  /api/mock/matches/upcoming
  GET  /api/mock/standings
  GET  /api/mock/points
  PUT  /api/mock/points
  GET  /api/mock/leaderboard
  GET  /api/mock/notifications
  GET  /api/mock/how-to-play
  GET  /api/mock/historical-stats
  GET  /api/mock/transfers
  POST /api/mock/transfers
  GET  /api/mock/trades
  POST /api/mock/trades
  POST /api/mock/users
  POST /api/mock/users/login
  GET  /api/mock/users/:id/teams
  GET  /api/mock/cache/status
  DELETE /api/mock/cache
```

### Step 2: Test the Mock Data Endpoints

```bash
cd backend
node test-real-backend-mock-data.js
```

**Expected Output:**
```
🧪 Testing Real Backend with Mock Data...

1. Testing main backend health...
[SUCCESS] Main backend health: { status: 'OK', timestamp: '...', environment: 'development', firebase: 'connected' }

2. Testing mock data service health...
[SUCCESS] Mock data service health: { status: 'healthy', service: 'Mock Data Service', dataFiles: { total: 15, loaded: 15, failed: 0 }, cache: { size: 15, entries: [...] }, timestamp: '...' }

3. Testing players endpoint...
[SUCCESS] Players loaded: 4682 players

4. Testing players with filters...
[SUCCESS] Arsenal players: 234 players
[SUCCESS] Goalkeepers: 156 players

🎉 All mock data endpoints are working correctly!

📋 Summary:
   - Players: 4682
   - Teams: 20
   - Fixtures: 380
   - Completed Matches: 190
   - Upcoming Matches: 190
   - Standings: 20 teams
   - Points: 4682 players
   - Leaderboard: 100 users
   - Notifications: 5
   - Transfers: 50
   - Trades: 25
   - Cache: 15 files cached

🚀 Real Backend with Mock Data is ready for Flutter integration!

💡 Benefits:
   - Real backend authentication and security
   - Rich mock data for testing
   - Firebase integration available
   - Rate limiting and CORS protection
   - Error handling and logging
```

### Step 3: Use in Flutter App

The Flutter app is already configured! Just use the `MockApiService`:

```dart
import 'package:your_app/services/mock_api_service.dart';

class YourController extends GetxController {
  final MockApiService _mockApiService = MockApiService();

  // Get all players
  Future<void> loadPlayers() async {
    final players = await _mockApiService.getPlayers();
    print('Loaded ${players.length} players');
  }

  // Get Arsenal players
  Future<void> loadArsenalPlayers() async {
    final players = await _mockApiService.getPlayers(teamId: 1);
    print('Loaded ${players.length} Arsenal players');
  }

  // Get goalkeepers
  Future<void> loadGoalkeepers() async {
    final players = await _mockApiService.getPlayers(position: 'GK');
    print('Loaded ${players.length} goalkeepers');
  }
}
```

## [STATUS] Available Data

- **4,682 Players** with detailed stats
- **20 Premier League Teams** with complete profiles
- **380 Fixtures** (190 completed, 190 upcoming)
- **League Standings & Points**
- **User Data & Transactions**
- **Team Badges & Player Photos**

## 🔗 Quick Test Commands

```bash
# Health check
curl http://localhost:5000/health
curl http://localhost:5000/api/mock/health

# Get all players
curl http://localhost:5000/api/mock/players | jq '. | length'

# Get Arsenal players
curl "http://localhost:5000/api/mock/players?teamId=1" | jq '. | length'

# Get all teams
curl http://localhost:5000/api/mock/teams | jq '. | length'

# Get fixtures
curl http://localhost:5000/api/mock/fixtures | jq '. | length'

# Get cache status
curl http://localhost:5000/api/mock/cache/status
```

## 🎯 Benefits

### [SUCCESS] **Real Backend Features**
- Firebase Authentication
- Rate limiting & CORS protection
- Error handling & logging
- Security middleware (Helmet)
- Input validation (Joi)

### [SUCCESS] **Rich Mock Data**
- 4,682 players with complete stats
- 20 Premier League teams
- Realistic fixtures and matches
- User data and transactions
- Historical statistics

### [SUCCESS] **Single Server**
- No need to run multiple servers
- Same port (5000) as existing backend
- Production-ready setup
- Easy to maintain

## 🆘 Troubleshooting

**Backend won't start?**
- Check if port 5000 is free: `lsof -i :5000`
- Kill process if needed: `kill -9 <PID>`

**Mock data not loading?**
- Check data files exist: `ls epl_mock_api/data/`
- Check file permissions: `chmod 644 epl_mock_api/data/*.json`

**Flutter can't connect?**
- Verify server is running: `curl http://localhost:5000/health`
- Check mock data service: `curl http://localhost:5000/api/mock/health`

## 📚 Full Documentation

See `REAL_BACKEND_MOCK_DATA_INTEGRATION.md` for complete details.
