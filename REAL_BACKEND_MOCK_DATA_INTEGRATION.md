# Real Backend with Mock Data Integration

## Overview

This document outlines the integration of **mock data** into the **real backend server** (port 5000). Instead of running a separate mock API server, the existing Express.js backend now serves the rich EPL mock data through dedicated endpoints, providing the best of both worlds: real backend features with comprehensive mock data.

## Architecture

### 1. Real Backend Server (Enhanced)
- **Location**: `backend/index.js` (existing)
- **Port**: 5000 (existing)
- **Data Source**: `epl_mock_api/data/` (16 JSON files)
- **Service**: `backend/services/mockDataService.js` (new)

### 2. Flutter Integration
- **Service**: `lib/services/mock_api_service.dart` (updated)
- **Configuration**: `lib/utils/network_config.dart` (existing)
- **Endpoints**: `/api/mock/*` (new)

### 3. Benefits of This Approach
- **Real Authentication**: Firebase Auth integration
- **Real Security**: Rate limiting, CORS, Helmet
- **Real Business Logic**: Existing referral system, leagues, scoring
- **Rich Mock Data**: 4,682 players, 20 teams, complete fixtures
- **Single Server**: No need to run multiple servers
- **Production Ready**: Same security and performance as real backend

## Setup Instructions

### 1. Start the Real Backend Server

```bash
# Navigate to backend directory
cd backend

# Install dependencies (if not already installed)
npm install

# Start the backend server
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

### 2. Test the Mock Data Endpoints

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

### 3. Configure Flutter App

The Flutter app is already configured to use the real backend. The `MockApiService` now points to the real backend with mock data endpoints:

```dart
// The service automatically uses the real backend URL
// NetworkConfig.backendUrl + '/api/mock'
```

## Available Mock Data Endpoints

### Players
- `GET /api/mock/players` - List all players (with optional filters: teamId, position, q)
- `GET /api/mock/players/:id` - Get specific player details
- `GET /api/mock/players/:id/statistics` - Get player statistics

### Teams
- `GET /api/mock/teams` - List all Premier League teams
- `GET /api/mock/teams/:id` - Get specific team details
- `POST /api/mock/teams` - Create new team
- `PUT /api/mock/teams` - Update existing team

### Fixtures & Matches
- `GET /api/mock/fixtures` - List all fixtures
- `GET /api/mock/fixtures/:id` - Get specific fixture
- `GET /api/mock/matches/completed` - Get completed matches
- `GET /api/mock/matches/upcoming` - Get upcoming matches

### League Data
- `GET /api/mock/standings` - Get league standings
- `GET /api/mock/points` - Get player points (with optional playerId filter)
- `PUT /api/mock/points` - Update player points
- `GET /api/mock/leaderboard` - Get user leaderboard

### User Management
- `POST /api/mock/users` - Register new user
- `POST /api/mock/users/login` - User login (mock authentication)
- `GET /api/mock/users/:id/teams` - Get user's teams

### Transactions
- `GET /api/mock/transfers` - List transfers
- `POST /api/mock/transfers` - Create transfer
- `GET /api/mock/trades` - List trades
- `POST /api/mock/trades` - Create trade

### Additional Data
- `GET /api/mock/historical-stats` - Historical statistics
- `GET /api/mock/notifications` - User notifications
- `GET /api/mock/how-to-play` - Game instructions

### Cache Management
- `GET /api/mock/cache/status` - Get cache status
- `DELETE /api/mock/cache` - Clear cache

## Using in Flutter

### 1. Use MockApiService

```dart
import 'package:your_app/services/mock_api_service.dart';

class YourController extends GetxController {
  final MockApiService _mockApiService = MockApiService();

  // Example: Get all players
  Future<void> loadPlayers() async {
    try {
      final players = await _mockApiService.getPlayers();
      print('Loaded ${players.length} players');
    } catch (e) {
      print('Error loading players: $e');
    }
  }

  // Example: Get players by team
  Future<void> loadTeamPlayers(int teamId) async {
    try {
      final players = await _mockApiService.getPlayers(teamId: teamId);
      print('Loaded ${players.length} players for team $teamId');
    } catch (e) {
      print('Error loading team players: $e');
    }
  }

  // Example: Get player statistics
  Future<void> loadPlayerStats(int playerId) async {
    try {
      final stats = await _mockApiService.getPlayerStatistics(playerId);
      print('Player $playerId stats: $stats');
    } catch (e) {
      print('Error loading player stats: $e');
    }
  }
}
```

### 2. Combine with Real Backend Features

```dart
// You can use both mock data and real backend features
class FantasyLeagueController extends GetxController {
  final MockApiService _mockApiService = MockApiService();
  final LeagueService _leagueService = LeagueService();
  final ReferralService _referralService = ReferralService();

  // Use mock data for players and teams
  Future<void> loadPlayers() async {
    final players = await _mockApiService.getPlayers();
    // Process players...
  }

  // Use real backend for user-specific features
  Future<void> createLeague() async {
    final league = await _leagueService.createLeague(
      name: 'My League',
      description: 'A test league',
      isPublic: true,
    );
    // Process league...
  }

  // Use real backend for referral system
  Future<void> getReferralStats() async {
    final stats = await _referralService.getReferralStats(userId);
    // Process stats...
  }
}
```

## Testing Strategy

### 1. Health Check
```bash
curl http://localhost:5000/health
curl http://localhost:5000/api/mock/health
```

### 2. Test Players Endpoint
```bash
# Get all players
curl http://localhost:5000/api/mock/players

# Get Arsenal players
curl "http://localhost:5000/api/mock/players?teamId=1"

# Get goalkeepers
curl "http://localhost:5000/api/mock/players?position=GK"

# Search players
curl "http://localhost:5000/api/mock/players?q=Kai"
```

### 3. Test Teams Endpoint
```bash
# Get all teams
curl http://localhost:5000/api/mock/teams

# Get specific team
curl http://localhost:5000/api/mock/teams/1
```

### 4. Test Cache Management
```bash
# Get cache status
curl http://localhost:5000/api/mock/cache/status

# Clear cache
curl -X DELETE http://localhost:5000/api/mock/cache
```

## Benefits

### 1. Development Benefits
- **Single Server**: Only need to run one backend server
- **Real Authentication**: Test with actual Firebase Auth
- **Real Security**: Rate limiting, CORS, input validation
- **Rich Data**: 4,682 players with complete stats
- **Fast Development**: No external API dependencies

### 2. Testing Benefits
- **Real Environment**: Same as production setup
- **Predictable Data**: Consistent mock data for testing
- **Authentication Testing**: Real Firebase token validation
- **Security Testing**: Real rate limiting and CORS
- **Performance Testing**: Real backend performance

### 3. Production Benefits
- **Seamless Transition**: Easy to switch from mock to real data
- **Fallback Option**: Can use mock data if real APIs fail
- **Demo Mode**: Perfect for presentations and demos
- **Training**: Great for onboarding new developers

## Troubleshooting

### Common Issues

1. **Backend Server Not Starting**
   ```bash
   # Check if port 5000 is available
   lsof -i :5000
   
   # Kill process if needed
   kill -9 <PID>
   ```

2. **Mock Data Not Loading**
   ```bash
   # Check if data files exist
   ls -la epl_mock_api/data/
   
   # Check file permissions
   chmod 644 epl_mock_api/data/*.json
   ```

3. **Flutter Can't Connect**
   ```bash
   # Check if server is running
   curl http://localhost:5000/health
   
   # Check mock data service
   curl http://localhost:5000/api/mock/health
   ```

### Debug Commands

```bash
# Test all endpoints
curl http://localhost:5000/health
curl http://localhost:5000/api/mock/health
curl http://localhost:5000/api/mock/players | jq '. | length'
curl http://localhost:5000/api/mock/teams | jq '. | length'

# Check Flutter logs
flutter logs

# Check network requests
flutter run --verbose
```

## Next Steps

1. **Start the real backend server** and verify it's working
2. **Test the mock data endpoints** with the provided test script
3. **Use MockApiService in your Flutter app** for rich data
4. **Combine with real backend features** for complete functionality
5. **Add comprehensive tests** using the mock data
6. **Document any customizations** or additional endpoints needed

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Verify the backend server is running correctly
3. Check the mock data service health endpoint
4. Review the data files in `epl_mock_api/data/`
5. Test individual endpoints with curl commands
6. Check the backend logs for detailed error messages
