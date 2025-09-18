# Push Notifications System Documentation

## Overview

The Fantasy League app implements a comprehensive push notification system using Firebase Cloud Messaging (FCM) and local notifications. This system provides real-time updates to users about various events including player scoring, team updates, league changes, and draft reminders.

## Architecture

### Frontend (Flutter)
- **FCMService**: Handles Firebase Cloud Messaging integration
- **NotificationHandler**: Manages local notification display and channels
- **NotificationService**: Provides local notification management and storage
- **NotificationController**: UI controller for notification interactions

### Backend (Node.js)
- **FCMService**: Server-side FCM message sending
- **DraftReminderService**: Automated draft completion reminders
- **AutomationService**: Scheduled tasks and cron jobs

## Dependencies

### Frontend Dependencies
```yaml
dependencies:
  firebase_messaging: ^15.1.3
  flutter_local_notifications: ^17.2.3
  firebase_core: ^3.15.2
  firebase_auth: ^5.3.1
  cloud_firestore: ^5.6.12
  get: ^4.7.2
  get_storage: ^2.1.1
```

### Backend Dependencies
```json
{
  "firebase-admin": "^12.0.0",
  "node-cron": "^4.2.1"
}
```

## Implementation Details

### 1. FCM Service (Frontend)

**File**: `lib/services/fcm_service.dart`

The FCMService handles all Firebase Cloud Messaging functionality:

#### Key Features:
- **Permission Management**: Requests and manages notification permissions
- **Token Management**: Handles FCM token generation, storage, and refresh
- **Message Handling**: Processes foreground, background, and terminated app messages
- **Deep Linking**: Navigates users to specific screens based on notification data
- **Settings Integration**: Respects user notification preferences

#### Core Methods:
```dart
// Initialize FCM
Future<void> _initializeFCM()

// Request permissions
Future<void> _requestPermission()

// Get FCM token
Future<void> _getFCMToken()

// Store token in Firestore
Future<void> _storeTokenInFirestore(String token)

// Handle notification taps
void _handleNotificationTap(RemoteMessage message)

// Subscribe to topics
Future<bool> subscribeToTopic(String topic)
```

#### Message Handlers:
- **Foreground**: Shows local notifications when app is active
- **Background**: Handles messages when app is in background
- **Terminated**: Processes messages when app is closed

### 2. Notification Handler (Frontend)

**File**: `lib/services/notification_handler.dart`

Manages local notification display and Android notification channels:

#### Notification Channels:
- `fantasy_league_default`: General notifications
- `fantasy_league_scoring`: Player scoring updates
- `fantasy_league_matches`: Match updates
- `fantasy_league_league`: League updates
- `fantasy_league_predictions`: Prediction results

#### Key Methods:
```dart
// Show FCM notification
Future<void> showFCMNotification({required String title, required String body, Map<String, dynamic>? data})

// Show scoring notification
Future<void> showScoringNotification({required String playerName, required String action, required int points})

// Show match notification
Future<void> showMatchNotification({required String title, required String body, String? matchId})

// Show league notification
Future<void> showLeagueNotification({required String title, required String body, String? leagueId})

// Show prediction notification
Future<void> showPredictionNotification({required String title, required String body, bool isCorrect, int? bonusPoints})
```

### 3. Notification Service (Frontend)

**File**: `lib/services/notification_service.dart`

Provides local notification management and storage:

#### Features:
- Local notification storage using GetStorage
- Notification history management
- Read/unread status tracking
- Notification categorization by type

#### Notification Types:
```dart
enum NotificationType {
  pointsGained,
  achievementUnlocked,
  teamUpdate,
  leagueUpdate,
  predictionResult,
  referralBonus,
  general,
}
```

### 4. FCM Service (Backend)

**File**: `backend/services/FCMService.js`

Server-side FCM message sending service:

#### Key Methods:
```javascript
// Send to single user
async sendNotificationToUser(fcmToken, title, body, data = {}, imageUrl = null)

// Send to multiple users
async sendNotificationToMultipleUsers(fcmTokens, title, body, data = {})

// Send to topic subscribers
async sendNotificationToTopic(topic, title, body, data = {})

// Send by user ID (with retry logic)
async sendNotificationToUserId(userId, title, body, data = {}, maxRetries = 3, retryDelay = 1000)

// Subscribe to topic
async subscribeToTopic(fcmToken, topic)

// Get notification statistics
async getNotificationStats(days = 7)
```

#### Features:
- Retry mechanism for failed deliveries
- Comprehensive logging and analytics
- Batch notification support
- Topic-based messaging

### 5. Draft Reminder Service (Backend)

**File**: `backend/services/DraftReminderService.js`

Automated draft completion reminder system:

#### Features:
- Monitors incomplete draft teams
- Sends reminder notifications
- Tracks reminder statistics
- Cleanup of old drafts

#### Key Methods:
```javascript
// Check for incomplete drafts
async checkIncompleteDrafts()

// Send reminder notification
async sendReminderNotification(userId, draftData)

// Update reminder tracking
async updateReminderSent(userId)

// Get reminder statistics
async getReminderStats()

// Cleanup old drafts
async cleanupOldDrafts()
```

## Notification Triggers

### 1. Automated Triggers (Cron Jobs)

#### Draft Reminders
- **Schedule**: Every 1 minute (testing), configurable for production
- **Trigger**: Incomplete draft teams (1-10 players) older than 1 minute
- **Message**: "🚨 Your Fantasy Team Needs You! Complete your fantasy squad compete for amazing prizes, rewards and glory🏆🙌"

#### Daily Cleanup
- **Schedule**: Daily at 2:00 AM
- **Action**: Removes draft teams older than 7 days and incomplete

### 2. Event-Based Triggers

#### Team Creation Bonus
- **Trigger**: When user creates their first team
- **Message**: "🏆 Team Creation Bonus! You earned 50 bonus points for creating your team!"
- **Location**: `backend/services/UserTeamService.js`

#### Welcome Bonus
- **Trigger**: When user completes registration
- **Message**: "🎉 Welcome Bonus Earned! You received 100 bonus points for joining!"
- **Location**: `backend/index.js`

### 3. Manual Triggers

#### Test Notifications
- **Endpoint**: `POST /api/fcm/test/send-to-user/:userId`
- **Purpose**: Testing notification functionality
- **Usage**: Development and debugging

#### Demo Notifications
- **Location**: Settings screen
- **Purpose**: User testing of notification system
- **Types**: Points, achievements, league updates, predictions, referrals

## Deep Linking

The notification system supports deep linking to specific screens based on notification data:

### Navigation Types:
```dart
switch (data['type']) {
  case 'player_score':
    _navigateToPlayerDetails(data);
    break;
  case 'match_update':
    _navigateToMatchDetails(data);
    break;
  case 'league_update':
    _navigateToLeague(data);
    break;
  case 'prediction_result':
    _navigateToPredictions(data);
    break;
  case 'team_alert':
    _navigateToTeam(data);
    break;
  default:
    _navigateToHome();
}
```

## Settings Integration

### User Preferences
- **Location**: `lib/services/settings_service.dart`
- **Setting**: `pushNotificationsEnabled`
- **Behavior**: Notifications are only shown if user has enabled them in app settings

### Permission Management
- **System Permissions**: Handled by FCM SDK
- **App Permissions**: Managed through SettingsService
- **Fallback**: Notifications default to enabled if settings unavailable

## API Endpoints

### FCM Endpoints
```
GET  /api/fcm/health
POST /api/fcm/test/send
POST /api/fcm/test/send-to-user/:userId
GET  /api/fcm/stats
```

### Draft Reminder Endpoints
```
POST /api/draft-reminders/test
GET  /api/draft-reminders/stats
POST /api/draft-reminders/cleanup
```

## Testing

### Frontend Testing
- **Demo Button**: Available in settings screen
- **Test Methods**: Various test notification types in NotificationController
- **Permission Testing**: Automatic permission status checking

### Backend Testing
- **Manual Triggers**: API endpoints for testing
- **Cron Job Testing**: Manual test endpoints
- **Statistics**: Comprehensive logging and analytics

## Configuration

### Environment Variables
```env
FIREBASE_PROJECT_ID=your-project-id
FIREBASE_SERVICE_ACCOUNT_KEY=path/to/serviceAccountKey.json
```

### Cron Job Configuration
```javascript
// Draft reminders (testing)
cron.schedule('*/1 * * * *', async () => {
  await draftReminderService.checkIncompleteDrafts();
});

// Daily cleanup
cron.schedule('0 2 * * *', async () => {
  await draftReminderService.cleanupOldDrafts();
});
```

## Monitoring and Analytics

### Logging
- **Frontend**: Comprehensive console logging with emojis for easy identification
- **Backend**: Detailed logging with timestamps and error tracking
- **Database**: Notification logs stored in Firestore collections

### Statistics
- **Success/Failure Rates**: Tracked for all notifications
- **Delivery Times**: Monitored for performance optimization
- **User Engagement**: Analytics on notification interactions

## Security Considerations

### Token Management
- **Storage**: FCM tokens stored securely in Firestore
- **Refresh**: Automatic token refresh handling
- **Cleanup**: Tokens removed on user logout

### Permission Handling
- **Graceful Degradation**: App functions without notifications if permissions denied
- **User Control**: Full user control over notification preferences
- **Privacy**: FCM tokens truncated in logs for privacy

## Troubleshooting

### Common Issues
1. **Notifications not received**: Check permission status and FCM token
2. **Deep linking not working**: Verify notification data structure
3. **Cron jobs not running**: Check server timezone and cron syntax
4. **Token refresh issues**: Monitor token update logs

### Debug Commands
```bash
# Test draft reminders
curl -X POST http://localhost:3000/api/draft-reminders/test

# Get FCM stats
curl -X GET http://localhost:3000/api/fcm/stats

# Test notification
curl -X POST http://localhost:3000/api/fcm/test/send-to-user/USER_ID
```

## Future Enhancements

### Planned Features
- **Rich Notifications**: Image and action button support
- **Scheduled Notifications**: Time-based notification scheduling
- **Notification Categories**: More granular notification preferences
- **A/B Testing**: Notification content optimization
- **Analytics Dashboard**: Real-time notification performance monitoring

### Scalability Considerations
- **Batch Processing**: Optimize for high-volume notifications
- **Rate Limiting**: Prevent notification spam
- **Queue Management**: Handle notification delivery queues
- **Multi-language**: Localized notification content

## Conclusion

The push notification system provides a robust, scalable solution for engaging users with real-time updates. The architecture supports both automated and manual triggers, with comprehensive logging and analytics for monitoring and optimization. The system is designed to be user-friendly while providing developers with powerful tools for testing and debugging.
