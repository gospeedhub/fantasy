# Prediction System Test Guide

## Overview
This document outlines how to test the newly implemented season-long winner prediction and weekly match prediction features.

## Features Implemented

### 1. Backend Components
- **Models**: `Prediction.js` - Contains SeasonWinnerPrediction, WeeklyMatchPrediction, and PredictionStats classes
- **Service**: `PredictionService.js` - Handles all prediction business logic
- **Routes**: `predictions.js` - API endpoints for prediction operations
- **Integration**: Added to main `index.js` with proper authentication

### 2. Frontend Components
- **Models**: `prediction_model.dart` - Dart models for predictions
- **Service**: `prediction_service.dart` - API communication layer
- **Controller**: `prediction_controller.dart` - State management with GetX
- **Screens**: 
  - `prediction_dashboard_screen.dart` - Main prediction overview
  - `season_winner_prediction_screen.dart` - Season winner prediction UI
  - `weekly_match_prediction_screen.dart` - Weekly match prediction UI

### 3. Integration
- Added to main.dart initialization
- Added routes to app_router.dart
- Added prediction buttons to league dashboard

## API Endpoints

### Season Winner Predictions
- `POST /api/predictions/season-winner` - Create season winner prediction
- `GET /api/predictions/season-winner/:leagueId` - Get user's prediction for a league
- `GET /api/predictions/season-winner/league/:leagueId` - Get all predictions for a league

### Weekly Match Predictions
- `POST /api/predictions/weekly-match` - Create weekly match prediction
- `GET /api/predictions/weekly-match/:matchId` - Get user's prediction for a match
- `GET /api/predictions/weekly-match/league/:leagueId` - Get all predictions for a league
- `GET /api/predictions/upcoming-matches/:leagueId` - Get upcoming matches for prediction

### Stats and Leaderboard
- `GET /api/predictions/stats/:leagueId` - Get user's prediction stats
- `GET /api/predictions/leaderboard/:leagueId` - Get league prediction leaderboard

### Admin Endpoints
- `POST /api/predictions/admin/process-match-result` - Process match results
- `POST /api/predictions/admin/process-season-end` - Process season end

## Testing Steps

### 1. Backend Testing
1. Start the backend server
2. Test API endpoints using Postman or curl
3. Verify data is stored correctly in Firestore
4. Test validation and error handling

### 2. Frontend Testing
1. Run the Flutter app
2. Navigate to Leagues section
3. Create or join a league
4. Test prediction features:
   - Season winner prediction
   - Weekly match prediction
   - View prediction dashboard
   - Check stats and leaderboard

### 3. Integration Testing
1. Test end-to-end prediction flow
2. Verify data synchronization between frontend and backend
3. Test error handling and edge cases

## Expected Behavior

### Season Winner Prediction
- User can select a team from Premier League teams
- User must provide a reason for prediction
- Only one prediction per user per league
- 50 points awarded for correct prediction

### Weekly Match Prediction
- User can select from upcoming matches
- User can predict result (HOME_WIN, AWAY_WIN, DRAW)
- Optional score prediction for bonus points
- User must provide a reason
- Only one prediction per user per match
- 3 points for correct result + 2 bonus for exact score

### Prediction Dashboard
- Shows user's stats (total points, accuracy)
- Displays current season winner prediction
- Shows recent match predictions
- Lists upcoming matches available for prediction

## Points System
- **Season Winner Prediction**: 50 points for correct prediction
- **Weekly Match Prediction**: 3 points for correct result + 2 bonus for exact score
- **Accuracy Calculation**: (Correct Predictions / Total Predictions) * 100

## Database Collections
- `seasonWinnerPredictions` - Season winner predictions
- `weeklyMatchPredictions` - Weekly match predictions  
- `predictionStats` - User prediction statistics
- `matches` - Match data (existing)

## Security Features
- Authentication required for all prediction endpoints
- User can only access their own predictions
- Validation on all input data
- Rate limiting on API endpoints

## Future Enhancements
- Real-time updates for match results
- Push notifications for prediction deadlines
- Advanced statistics and analytics
- Social features (share predictions)
- Prediction challenges and tournaments
