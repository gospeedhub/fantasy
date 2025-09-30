# 📧 Weekly Email Reminder System Documentation

## Overview

The Weekly Email Reminder System is a comprehensive email automation solution for the Fantasy League app that sends personalized weekly summary emails to users. The system includes both automated scheduled emails and manual testing capabilities.

## 🏗️ Architecture

### Components

1. **Cloud Functions** (Backend)
   - `sendWeeklySummaryEmails` - Scheduled function (weekly automation)
   - `sendWeeklySummaryEmailsManual` - Manual testing function
   - `updateEmailPreferences` - User preference management
   - `getEmailPreferences` - Retrieve user preferences

2. **Services**
   - `WeeklyEmailDataService` - Data collection and processing
   - `WeeklyEmailTemplateService` - HTML template generation
   - `EmailServiceManager` - Email service abstraction
   - `GmailService` - Gmail integration via Nodemailer
   - `SendGridService` - SendGrid integration

3. **Frontend Integration**
   - Settings screen for user preferences
   - Push notification toggle (enabled by default)

## 📁 File Structure

```
functions/
├── index.js                           # Main Cloud Functions entry point
├── services/
│   ├── WeeklyEmailDataService.js      # Data collection service
│   ├── WeeklyEmailTemplateService.js  # Template generation service
│   ├── email-service-manager.js       # Email service abstraction
│   ├── email-service.js              # Gmail service implementation
│   └── sendgrid-service.js           # SendGrid service implementation
└── package.json                       # Dependencies

lib/
├── screens/settings/settings_screen.dart  # User settings UI
├── controllers/settings_controller.dart   # Settings controller
└── services/settings_service.dart         # Settings service
```

## 🔧 Implementation Details

### 1. Cloud Functions

#### Scheduled Function (`sendWeeklySummaryEmails`)
```javascript
exports.sendWeeklySummaryEmails = onSchedule({
  schedule: '0 9 * * 1', // Every Monday at 9 AM UTC
  timeZone: 'UTC',
  timeoutSeconds: 300,
  memory: "1GiB"
}, async (context) => {
  // Automated weekly email sending logic
});
```

#### Manual Testing Function (`sendWeeklySummaryEmailsManual`)
```javascript
exports.sendWeeklySummaryEmailsManual = onCall({
  timeoutSeconds: 300,
  memory: "1GiB"
}, async (request) => {
  // Manual testing with optional userId parameter
});
```

### 2. Data Service (`WeeklyEmailDataService`)

#### Key Methods

- **`generateEmailDataForUser(userId, gameweek)`**
  - Collects all user-specific data for email using unified userPoints collection
  - Returns structured data object with weekly position and rank change

- **`getUserPointsData(userId)`** ⭐ **NEW**
  - Fetches user data directly from `userPoints` collection
  - Single document read for all user statistics
  - Includes gameweekBreakdown with weekly performance data

- **`getWeeklyStats(userId, gameweek)`** ⭐ **NEW**
  - Extracts weekly stats from gameweekBreakdown structure
  - Calculates weekly position and rank change
  - Uses gameweek-specific rank data for accurate weekly performance

- **`getTeamPerformance(userId, gameweek)`** 🔄 **UPDATED**
  - Still fetches detailed player performance for email table
  - Handles player points from `weekly_player_points` collection
  - Document ID format: `playerId_gameweek_season` (e.g., `1006_4_2025-26`)

- **`getCurrentGameweek()`** 🔄 **UPDATED**
  - **NEW**: Uses API-based gameweek from `systemConfig/gameweekConfig/currentGameweek`
  - **Fallback**: Legacy `gameweeks/current` collection
  - **Final Fallback**: Date-based calculation
  - Handles postponed matches and international breaks accurately

- **`getUpcomingFixtures(gameweek)`**
  - Fetches next gameweek fixtures using accurate gameweek detection
  - Resolves team names from `teams` collection
  - Uses batch processing for performance optimization

- **`getCurrentSeason()`**
  - Dynamically determines current season
  - Fallback: `2025/26`
  - Checks `config`, `gameweekStandings`, and `fixtures` collections

#### Data Collection Flow

```mermaid
graph TD
    A[User Request] --> B[Get Current Gameweek from API]
    B --> C[Get User Points Data]
    C --> D[Get Weekly Stats from gameweekBreakdown]
    D --> E[Get Team Performance Details]
    E --> F[Get Upcoming Fixtures]
    F --> G[Format Gameweek Dates]
    G --> H[Generate Email Data]
    H --> I[Send Email]
```

### 3. Template Service (`WeeklyEmailTemplateService`)

#### Features

- **Table-based Layout**: Better email client compatibility
- **Responsive Design**: Mobile-friendly
- **Dynamic Content**: Real-time data population
- **Professional Styling**: Modern UI design

#### Template Structure

```html
<!DOCTYPE html>
<html>
<head>
  <!-- Responsive CSS -->
</head>
<body>
  <div class="email-container">
    <!-- Header with gameweek info -->
    <div class="email-header">
      <h1>Fantasy League</h1>
      <div class="week-info">Gameweek X Summary</div>
    </div>
    
    <!-- Main Content -->
    <div class="content-section">
      <!-- Stats Grid (4 cards) -->
      <div class="stats-grid">
        <!-- Points This Week, Total Points, Weekly Position, Rank Change -->
      </div>
      
      <!-- Team Performance Table -->
      <table class="performance-table">
        <!-- Player | Points -->
      </table>
      
      <!-- Upcoming Fixtures Table -->
      <table class="matches-table">
        <!-- Fixture | Time -->
      </table>
    </div>
    
    <!-- Footer -->
    <div class="footer">
      <!-- Unsubscribe link and copyright -->
    </div>
  </div>
</body>
</html>
```

### 4. Email Service Integration

#### Service Manager
```javascript
class EmailServiceManager {
  async sendWeeklySummary(email, displayName, htmlContent, textContent, subject) {
    // Delegates to current service (Gmail or SendGrid)
  }
}
```

#### Gmail Service
- Uses Nodemailer with OAuth2
- SMTP configuration
- HTML and text content support

#### SendGrid Service
- REST API integration
- Template support
- Delivery tracking

## 📊 Data Sources

### Firestore Collections

1. **`userPoints`** ⭐ **NEW PRIMARY SOURCE** - Unified user points and weekly breakdown
2. **`systemConfig`** ⭐ **NEW** - API-based gameweek configuration
3. **`users`** - User profiles and email preferences
4. **`userTeams`** - User team data and selected players
5. **`weekly_player_points`** - Player performance data (for detailed player table)
6. **`fixtures`** - Upcoming match fixtures
7. **`teams`** - Team information and names
8. **`players`** - Player details and names

### Document ID Formats

- **User Points**: `userId` (e.g., `X48HbfgUsaPzGEbxd0PUBeBOwtn1`)
- **System Config**: `gameweekConfig` (single document)
- **Player Points**: `playerId_gameweek_season` (e.g., `1006_4_2025-26`)
- **Teams**: Numeric ID (e.g., `1`, `2`, `3`)
- **Fixtures**: Auto-generated IDs

### userPoints Collection Structure

The `userPoints` collection is the new primary data source for weekly email statistics. Each document uses the user ID as the document ID:

```javascript
// userPoints/{userId}
{
  _version: 288,
  createdAt: timestamp,
  displayName: "User Name",
  
  // Weekly performance breakdown
  gameweekBreakdown: {
    "1": {
      points: 300,              // Weekly points
      rank: 2,                  // Weekly rank (NOT overall season rank)
      teamPerformance: 300,
      predictionPoints: 0,
      draftBonus: 0,
      signupBonus: 0,
      referralPoints: 0,
      season: "2025-26",
      updatedAt: timestamp
    },
    "2": {
      points: 276,
      rank: 1,                  // Weekly rank
      teamPerformance: 276,
      // ... other fields
    }
    // ... more weeks
  },
  
  // Overall season statistics
  totalPoints: 1386,           // Total accumulated points
  rank: 3,                     // Overall season rank
  percentile: 81.82,           // Season percentile
  teamName: "Brighton",
  season: "2025/26",
  
  // Migration and metadata
  gameweekDataBackfilled: true,
  migratedAt: timestamp,
  migrationVersion: "1.0"
}
```

#### Key Benefits of userPoints Collection:

- **Single Document Read**: All user statistics in one query
- **Weekly Rank Data**: Accurate gameweek-specific rankings
- **Unified Structure**: Consistent data format across all users
- **Performance**: Faster data access compared to multiple collection queries
- **Accuracy**: API-sourced data ensures up-to-date information

## ⚙️ Configuration

### Environment Variables

```bash
# Email Service Configuration
GMAIL_USER=your-email@gmail.com
GMAIL_APP_PASSWORD=your-app-password
SENDGRID_API_KEY=your-sendgrid-api-key
SENDGRID_FROM_EMAIL=your-email@domain.com
SENDGRID_FROM_NAME=Your Name

# Service Selection
EMAIL_SERVICE=sendgrid  # or 'gmail'
```

### Function Configuration

- **Timeout**: 300 seconds (5 minutes)
- **Memory**: 1GiB
- **Schedule**: Every Monday at 9 AM UTC
- **Region**: us-central1

## 🚀 Deployment

### Prerequisites

1. Firebase project setup
2. Cloud Functions enabled
3. Firestore database configured
4. Email service credentials (Gmail/SendGrid)

### Deployment Commands

```bash
# Deploy all functions
firebase deploy --only functions

# Deploy specific function
firebase deploy --only functions:sendWeeklySummaryEmailsManual

# Deploy scheduled function
firebase deploy --only functions:sendWeeklySummaryEmails
```

### Required IAM Permissions

- `roles/functions.admin` - Deploy functions
- `roles/cloudscheduler.admin` - Manage scheduled functions
- `roles/firebase.admin` - Access Firestore

## 🧪 Testing

### Manual Testing

```javascript
// Firebase CLI Shell
firebase functions:shell

// Test with specific user
sendWeeklySummaryEmailsManual({
  data: { 
    gameweek: 5, 
    userId: 'X48HbfgUsaPzGEbxd0PUBeBOwtn1' 
  }
})

// Test with current gameweek
sendWeeklySummaryEmailsManual({
  data: { userId:'X48HbfgUsaPzGEbxd0PUBeBOwtn1' }
})
```

### Test Scenarios

1. **Valid User**: Complete email with all data
2. **Missing Standings**: Email with "N/A" values
3. **No Fixtures**: Empty fixtures table
4. **Invalid User**: Error handling
5. **Service Failure**: Fallback mechanisms

## 📱 User Experience

### Settings Integration

- **Push Notifications**: Enabled by default
- **Email Preferences**: User can disable weekly emails
- **Settings Persistence**: Stored in local storage

### Email Content

- **Personalized Greeting**: "Hello [Actual Name]" with "Manager" fallback
- **Performance Stats**: 4 key metrics cards (Points This Week, Total Points, Weekly Position, Rank Change)
- **Weekly Position**: Shows user's rank for that specific gameweek (not overall season rank)
- **Team Performance**: Table with all players and points
- **Upcoming Fixtures**: Next gameweek matches (accurate due to API-based gameweek detection)
- **Professional Design**: Clean, modern layout

## 🔒 Security & Privacy

### Data Protection

- **User Consent**: Opt-in email preferences
- **Data Minimization**: Only necessary data collected
- **Secure Transmission**: HTTPS/TLS encryption
- **Access Control**: Authenticated function calls

### Privacy Features

- **Unsubscribe Link**: Easy opt-out mechanism
- **Data Retention**: Configurable retention policies
- **GDPR Compliance**: User data control

## 📈 Performance Optimization

### Database Optimization

- **Batch Queries**: Reduced database calls
- **Parallel Processing**: Concurrent data fetching
- **Caching**: Team name resolution
- **Indexing**: Optimized Firestore queries

### Email Delivery

- **Service Redundancy**: Gmail + SendGrid fallback
- **Rate Limiting**: Prevents service abuse
- **Error Handling**: Graceful failure management
- **Monitoring**: Delivery tracking and logging

## 🐛 Error Handling

### Common Issues

1. **Timeout Errors**: Increased timeout to 300 seconds
2. **Missing Data**: Graceful fallbacks with "N/A" values
3. **Service Failures**: Automatic retry mechanisms
4. **Authentication Errors**: Proper error messages

### Debugging

```javascript
// Enable debug logging
console.log('[DEBUG] Processing user:', userId);
console.log('[SUCCESS] Email sent successfully');
console.log('[ERROR] Failed to send email:', error);
```

## 📋 Monitoring & Analytics

### Logging

- **Function Execution**: Start/end times
- **Data Collection**: Query performance
- **Email Delivery**: Success/failure rates
- **Error Tracking**: Detailed error logs

### Metrics

- **Delivery Rate**: Successful email sends
- **Open Rate**: Email engagement (if available)
- **Error Rate**: Failed attempts
- **Performance**: Function execution time

## 🔄 Maintenance

### Regular Tasks

1. **Monitor Function Logs**: Check for errors
2. **Update Dependencies**: Keep packages current
3. **Review Email Templates**: Ensure compatibility
4. **Test Scheduled Function**: Verify automation
5. **Clean Up Old Data**: Manage storage costs

### Updates

- **Template Changes**: Update HTML/CSS
- **Data Structure Changes**: Modify data service
- **New Features**: Extend functionality
- **Bug Fixes**: Address issues promptly

## 📚 API Reference

### Functions

#### `sendWeeklySummaryEmails`
- **Type**: Scheduled Function
- **Schedule**: `0 9 * * 1` (Monday 9 AM UTC)
- **Purpose**: Automated weekly email sending
- **Returns**: Execution status

#### `sendWeeklySummaryEmailsManual`
- **Type**: Callable Function
- **Parameters**: 
  - `gameweek` (optional): Specific gameweek
  - `userId` (optional): Target user
- **Purpose**: Manual testing and debugging
- **Returns**: Success/failure status

#### `updateEmailPreferences`
- **Type**: Callable Function
- **Parameters**: User preferences object
- **Purpose**: Update user email settings
- **Returns**: Updated preferences

#### `getEmailPreferences`
- **Type**: Callable Function
- **Parameters**: User ID
- **Purpose**: Retrieve user email settings
- **Returns**: Current preferences

### Data Structures

#### Email Data Object
```javascript
{
  displayName: "John Doe",
  teamName: "Thunder Bolts FC",
  weeklyPoints: 87,           // From gameweekBreakdown[gameweek].points
  totalPoints: 1247,          // From userPoints.totalPoints
  weeklyPosition: "3rd",      // From gameweekBreakdown[gameweek].rank (NOT overall season rank)
  rankChange: "+2",           // Calculated from consecutive week ranks
  gameweek: 15,               // From API-based systemConfig/gameweekConfig/currentGameweek
  gameweekDates: "March 18-24, 2025",
  nextGameweek: 16,
  nextGameweekDates: "March 25-31, 2025",
  players: [
    {
      name: "Alisson",
      points: 12,
      isCaptain: true,
      isViceCaptain: false
    }
  ],
  fixtures: [
    {
      homeTeam: "Liverpool",
      awayTeam: "Arsenal",
      kickoff: "Sat, Mar 25 – 3:00 PM"
    }
  ]
}
```

## 🎯 Future Enhancements

### Planned Features

1. **Email Templates**: Multiple template options
2. **Personalization**: Advanced user preferences
3. **Analytics**: Detailed engagement metrics
4. **A/B Testing**: Template optimization
5. **Multi-language**: Internationalization support

### Technical Improvements

1. **Caching Layer**: Redis integration
2. **Queue System**: Background processing
3. **Template Engine**: Dynamic template generation
4. **Monitoring Dashboard**: Real-time metrics
5. **Automated Testing**: CI/CD integration

## 📞 Support

### Troubleshooting

- **Function Timeout**: Check data processing time
- **Email Not Sent**: Verify service credentials
- **Missing Data**: Check Firestore collections
- **Template Issues**: Validate HTML/CSS

### Contact

- **Technical Issues**: Check Firebase Console logs
- **Feature Requests**: Submit through app feedback
- **Documentation**: Refer to this guide

---

## 📝 Changelog

### Version 1.1.0 (Current)
- ✅ **NEW**: userPoints collection integration for unified data access
- ✅ **NEW**: API-based gameweek detection from systemConfig/gameweekConfig/currentGameweek
- ✅ **NEW**: Weekly position display (gameweek-specific rank instead of overall season rank)
- ✅ **NEW**: Improved rank change calculation using consecutive week data
- ✅ **NEW**: getUserPointsData() and getWeeklyStats() methods
- ✅ **IMPROVED**: More accurate gameweek detection handling postponed matches
- ✅ **IMPROVED**: Single document read for user statistics (better performance)
- ✅ **IMPROVED**: Robust fallback system for gameweek detection
- ✅ Scheduled weekly emails
- ✅ Manual testing function
- ✅ Table-based email template
- ✅ Dynamic year in footer
- ✅ Push notifications enabled by default
- ✅ Performance optimizations
- ✅ Error handling improvements

### Future Versions
- 🔄 Template customization
- 🔄 Advanced analytics
- 🔄 Multi-language support
- 🔄 A/B testing framework

---

*Last Updated: January 2025*
*Version: 1.1.0*
