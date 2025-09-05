# Team Drafting Points Implementation

## Overview
This implementation adds a comprehensive team drafting points system to the Fantasy League app, including:
1. **50 points awarded for team drafting** (one-time only)
2. **Enhanced team creation and stats tracking** in Firestore
3. **Updated home screen** showing accumulated points breakdown

## Backend Changes

### 1. User Registration with Team Drafting Points (`backend/index.js`)

#### Key Features:
- **One-time 50 points award** for team drafting
- **Prevents duplicate awards** using `hasReceivedTeamDraftingPoints` flag
- **Creates transaction record** for audit trail
- **Works for both new and existing users**

#### Implementation:
```javascript
// Check if user has already received team drafting points
const hasReceivedTeamDraftingPoints = userExists ? (userDoc.data().hasReceivedTeamDraftingPoints || false) : false;

// Calculate points to award
let pointsToAward = 0;
let teamDraftingPointsAwarded = false;

// Award 50 points for team drafting if user hasn't received them yet
if (!hasReceivedTeamDraftingPoints) {
  pointsToAward += 50;
  teamDraftingPointsAwarded = true;
}

// Create team drafting points transaction if awarded
if (teamDraftingPointsAwarded) {
  const teamDraftingTransactionId = db.collection('pointsTransactions').doc().id;
  batch.set(db.collection('pointsTransactions').doc(teamDraftingTransactionId), {
    id: teamDraftingTransactionId,
    userId: userId,
    type: 'team_drafting_bonus',
    points: 50,
    description: 'Team drafting bonus - Welcome to Fantasy League!',
    createdAt: admin.firestore.FieldValue.serverTimestamp()
  });
}
```

### 2. Enhanced UserTeamService (`backend/services/UserTeamService.js`)

#### New Features:
- **Comprehensive team statistics calculation**
- **Performance tracking** (matches, wins, draws, losses)
- **Weekly and season performance metrics**
- **Team strength and formation balance scoring**

#### Team Stats Structure:
```javascript
const team = {
  // Basic team info
  userId: userId,
  leagueId: leagueId,
  teamName: teamData.teamName || 'My Team',
  formation: teamData.formation,
  selectedPlayers: teamData.selectedPlayers || [],
  substitutes: teamData.substitutes || [],
  
  // Team statistics
  stats: teamStats,
  
  // Performance tracking
  totalPoints: 0,
  matchesPlayed: 0,
  wins: 0,
  draws: 0,
  losses: 0,
  goalsScored: 0,
  goalsConceded: 0,
  cleanSheets: 0,
  
  // Weekly performance
  weeklyPoints: [],
  
  // Season performance
  seasonStats: {
    totalPoints: 0,
    averagePoints: 0,
    bestWeek: 0,
    worstWeek: 0,
    consistency: 0
  }
};
```

#### Statistics Calculation:
- **Total Cost**: Sum of all player position costs
- **Average Player Cost**: Total cost divided by number of players
- **Formation Balance**: How well distributed the team is (0-1 scale)
- **Team Strength**: Based on budget usage and formation balance
- **Budget Efficiency**: Percentage of budget used

### 3. Updated Referral Stats Endpoint (`backend/index.js`)

#### New Response Field:
```javascript
const stats = {
  // ... existing fields ...
  hasReceivedTeamDraftingPoints: userData.hasReceivedTeamDraftingPoints || false,
  // ... rest of fields ...
};
```

## Frontend Changes

### 1. Updated User Model (`lib/models/user_model.dart`)

#### New Field:
```dart
class UserModel {
  // ... existing fields ...
  final bool hasReceivedTeamDraftingPoints;
  // ... rest of fields ...
}
```

### 2. Enhanced ReferralStatsModel (`lib/models/referral_stats_model.dart`)

#### New Field:
```dart
class ReferralStatsModel {
  // ... existing fields ...
  final bool hasReceivedTeamDraftingPoints;
  // ... rest of fields ...
}
```

### 3. Updated Home Screen (`lib/screens/home/home_screen.dart`)

#### Points Breakdown Display:
```dart
Obx(() {
  if (referralController != null) {
    final stats = referralController.stats.value;
    if (stats != null) {
      // Show points breakdown
      final teamDraftingPoints = stats.hasReceivedTeamDraftingPoints == true ? 50 : 0;
      final referralPoints = stats.totalPoints - teamDraftingPoints;
      
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (teamDraftingPoints > 0)
            Text('Team Drafting: +$teamDraftingPoints'),
          if (referralPoints > 0)
            Text('Referrals: +$referralPoints'),
        ],
      );
    }
  }
  return Text('Tap to view details');
}),
```

### 4. Fixed API Service (`lib/services/api_service.dart`)

#### Corrected Endpoint:
```dart
Future<Map<String, dynamic>> registerUser({
  required String displayName,
  String? referralCode,
}) async {
  final data = await _post('/auth/register', body: {
    'displayName': displayName,
    if (referralCode != null) 'referralCode': referralCode,
  });
  // ... rest of implementation
}
```

## Database Schema Updates

### 1. Users Collection
```javascript
{
  uid: string,
  email: string,
  displayName: string,
  // ... existing fields ...
  totalPoints: number,
  hasReceivedTeamDraftingPoints: boolean, // NEW FIELD
  // ... rest of fields ...
}
```

### 2. UserTeams Collection
```javascript
{
  userId: string,
  leagueId: string,
  teamName: string,
  formation: object,
  selectedPlayers: array,
  substitutes: array,
  // ... existing fields ...
  
  // NEW: Team statistics
  stats: {
    totalCost: number,
    averagePlayerCost: number,
    remainingBudget: number,
    positionCounts: object,
    formation: string,
    formationBalance: number,
    teamStrength: number,
    budgetEfficiency: number,
    playerDistribution: object
  },
  
  // NEW: Performance tracking
  totalPoints: number,
  matchesPlayed: number,
  wins: number,
  draws: number,
  losses: number,
  goalsScored: number,
  goalsConceded: number,
  cleanSheets: number,
  weeklyPoints: array,
  seasonStats: object
}
```

### 3. PointsTransactions Collection
```javascript
{
  id: string,
  userId: string,
  type: string, // 'team_drafting_bonus', 'referral_signup_bonus', etc.
  points: number,
  description: string,
  createdAt: timestamp
}
```

## Points System Summary

### Point Awards:
1. **Team Drafting Bonus**: 50 points (one-time only)
2. **Referral Signup Bonus**: 5 points (for using referral code)
3. **Direct Referral Bonus**: 5 points (for referring someone)
4. **Level 2 Referral Bonus**: 3 points (for second-level referrals)
5. **Level 3 Referral Bonus**: 1 point (for third-level referrals)

### Example User Journey:
1. **New User Signs Up**: Gets 50 points for team drafting
2. **Uses Referral Code**: Gets additional 5 points (total: 55)
3. **Refers Friends**: Gets 5 points per direct referral
4. **Home Screen Shows**: "Team Drafting: +50, Referrals: +15"

## Testing

### Backend Testing:
1. **New User Registration**: Should receive 50 points
2. **Existing User Login**: Should receive 50 points if not already awarded
3. **Duplicate Login**: Should not receive additional points
4. **Team Creation**: Should save with comprehensive stats

### Frontend Testing:
1. **Home Screen**: Should show points breakdown
2. **Referral Stats**: Should include team drafting flag
3. **Points Display**: Should format large numbers correctly

## Security Considerations

1. **One-time Award**: `hasReceivedTeamDraftingPoints` flag prevents duplicate awards
2. **User Verification**: Only authenticated users can access their own data
3. **Transaction Audit**: All point awards are logged with timestamps
4. **Rate Limiting**: Registration endpoint has rate limiting to prevent abuse

## Future Enhancements

1. **Team Performance Tracking**: Real-time match result updates
2. **Leaderboards**: Team performance rankings
3. **Achievement System**: Additional point awards for milestones
4. **Season Resets**: Points reset mechanism for new seasons
