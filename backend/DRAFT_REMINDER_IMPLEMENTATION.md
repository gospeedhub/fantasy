# Firebase-Based Draft Reminder System

## Overview

This implementation provides a Firebase-based draft reminder system that automatically sends push notifications to users who have started drafting a team but haven't completed it within 15 minutes.

## Architecture

### Components

1. **DraftReminderService** (`backend/services/DraftReminderService.js`)
   - Main service that queries Firebase `draft_teams` collection
   - Sends reminder notifications via FCM
   - Tracks reminder statistics and cleanup

2. **Cron Jobs** (`backend/index.js`)
   - Scheduled reminder checks every 15 minutes
   - Daily cleanup of old draft data

3. **API Endpoints** (`backend/index.js`)
   - Manual testing and monitoring endpoints

## Implementation Details

### Firebase Collection Structure

**Collection**: `draft_teams`
**Document ID**: `{userId}`

```javascript
{
  userId: string,
  teamId: string | null,
  teamName: string,
  selectedPlayerIds: string[],
  substitutePlayerIds: string[],
  formation: object | null,
  coach: object | null,
  totalTeamValue: number,
  remainingBudget: number,
  lastSavedAt: timestamp,
  isComplete: boolean,
  captainId: string | null,
  viceCaptainId: string | null,
  createdAt: timestamp,
  updatedAt: timestamp,
  // Added by reminder system:
  lastReminderSent: timestamp,
  reminderCount: number
}
```

### Reminder Logic

1. **Query Criteria**:
   - `isComplete == false`
   - `lastSavedAt < 15 minutes ago`
   - `selectedPlayerIds.length > 0` (user has started drafting)

2. **Notification Content**:
   - **Title**: "🏆 Complete Your Team & Earn Rewards!"
   - **Body**: "Your fantasy team is waiting! Complete it now to start competing for amazing prizes and rewards!"
   - **Data**: `{ type: 'draft_reminder', action: 'complete_team' }`

3. **Tracking**:
   - Updates `lastReminderSent` timestamp
   - Increments `reminderCount` counter

### Cron Jobs

#### Reminder Check (Every 15 minutes)
```javascript
cron.schedule('*/15 * * * *', async () => {
  await draftReminderService.checkIncompleteDrafts();
});
```

#### Cleanup (Daily at 2 AM)
```javascript
cron.schedule('0 2 * * *', async () => {
  await draftReminderService.cleanupOldDrafts();
});
```

## API Endpoints

### Test Reminder Check
```http
POST /api/draft-reminders/test
Authorization: Bearer {token}
```

**Response**:
```json
{
  "success": true,
  "message": "Draft reminder test completed successfully",
  "timestamp": "2024-01-01T12:00:00.000Z"
}
```

### Get Statistics
```http
GET /api/draft-reminders/stats
Authorization: Bearer {token}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "totalIncompleteDrafts": 5,
    "draftsWithReminders": 3,
    "draftsWithoutReminders": 2,
    "timestamp": "2024-01-01T12:00:00.000Z"
  },
  "message": "Draft reminder statistics retrieved successfully"
}
```

### Manual Cleanup
```http
POST /api/draft-reminders/cleanup
Authorization: Bearer {token}
```

**Response**:
```json
{
  "success": true,
  "message": "Draft cleanup completed successfully",
  "timestamp": "2024-01-01T12:00:00.000Z"
}
```

## Testing

### Manual Testing

1. **Create Test Draft**:
   - Create an incomplete draft team in Firebase
   - Set `lastSavedAt` to more than 15 minutes ago
   - Set `isComplete: false`
   - Add some players to `selectedPlayerIds`

2. **Trigger Test**:
   ```bash
   curl -X POST http://localhost:5000/api/draft-reminders/test \
     -H "Authorization: Bearer YOUR_TOKEN"
   ```

3. **Check Statistics**:
   ```bash
   curl http://localhost:5000/api/draft-reminders/stats \
     -H "Authorization: Bearer YOUR_TOKEN"
   ```

### Automated Testing

Run the test script:
```bash
cd backend
node test_draft_reminder.js
```

## Monitoring

### Logs

The service provides comprehensive logging:

```
🕐 [DraftReminderService] Starting draft reminder check...
🔍 [DraftReminderService] Found 3 incomplete drafts to check
📱 [DraftReminderService] Sending reminder to user user123 (5 players)
✅ [DraftReminderService] Reminder notification sent to user user123
📝 [DraftReminderService] Updated reminder tracking for user user123
✅ [DraftReminderService] Reminder check completed:
   📱 Reminders sent: 2
   ⏭️ Reminders skipped: 1
   📊 Total processed: 3
```

### Statistics

Monitor reminder effectiveness:
- Total incomplete drafts
- Drafts that have received reminders
- Drafts that haven't received reminders

## Advantages

✅ **Centralized**: Uses existing Firebase infrastructure  
✅ **Reliable**: No dependency on local device state  
✅ **Scalable**: Works for all users across all devices  
✅ **Accurate**: Uses actual draft team data from Firestore  
✅ **Cross-device**: Works even if user switches devices  
✅ **Trackable**: Comprehensive logging and statistics  
✅ **Maintainable**: Easy to monitor and debug  

## Configuration

### Timing

- **Reminder Check**: Every 15 minutes (`*/15 * * * *`)
- **Cleanup**: Daily at 2 AM (`0 2 * * *`)
- **Reminder Threshold**: 15 minutes after last save

### Notification Settings

- **Channel**: `fantasy_league_default`
- **Priority**: High
- **Sound**: Default
- **Badge**: 1 (iOS)

## Dependencies

- `firebase-admin`: Firebase Admin SDK
- `node-cron`: Cron job scheduling
- Existing FCM service for notifications

## Security

- All API endpoints require authentication
- Uses existing Firebase security rules
- No sensitive data exposed in logs

## Future Enhancements

1. **Smart Timing**: Adjust reminder timing based on user behavior
2. **Multiple Reminders**: Send follow-up reminders with increasing urgency
3. **Personalization**: Customize notification content based on team progress
4. **Analytics**: Track reminder effectiveness and user completion rates
5. **A/B Testing**: Test different notification content and timing
