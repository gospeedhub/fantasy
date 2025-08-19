# Referral Reward System - Complete Setup Guide

## Overview

This guide provides complete instructions for setting up and deploying the referral reward system for your Fantasy League Flutter application. The system includes:

- **3-level referral hierarchy** with points: Level 1 (5 points), Level 2 (3 points), Level 3 (1 point)
- **Unique invite codes** and shareable links
- **Real-time points tracking** and transaction history
- **Comprehensive admin dashboard** features
- **Scalable backend** with Firebase integration

## Prerequisites

- Node.js 16+ installed
- Flutter 3.8+ installed
- Firebase project setup
- Firebase Admin SDK credentials
- Basic knowledge of Flutter and Node.js

## Backend Setup

### 1. Install Dependencies

```bash
cd backend
npm install
```

### 2. Firebase Configuration

#### Create Firebase Service Account
1. Go to Firebase Console → Project Settings → Service Accounts
2. Click "Generate new private key"
3. Save the JSON file as `serviceAccountKey.json` in the backend folder
4. **Never commit this file to version control**

#### Set Environment Variables
Create a `.env` file in the backend folder:

```env
# Firebase Configuration
FIREBASE_PROJECT_ID=your-firebase-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json

# Server Configuration
PORT=5000
NODE_ENV=production

# Security Configuration
ALLOWED_ORIGINS=http://localhost:3000,https://yourapp.com
```

### 3. Database Setup

#### Firestore Indexes
Create these composite indexes in Firebase Console → Firestore → Indexes:

```javascript
// Collection: referrals
// Fields: referrerId (Ascending), createdAt (Descending)

// Collection: referrals  
// Fields: referredUserId (Ascending), createdAt (Descending)

// Collection: referrals
// Fields: level (Ascending), status (Ascending), createdAt (Descending)

// Collection: pointsTransactions
// Fields: userId (Ascending), createdAt (Descending)

// Collection: users
// Fields: inviteCode (Ascending)
```

#### Firestore Security Rules
The security rules have been updated in `firestore.rules`. Deploy them:

```bash
firebase deploy --only firestore:rules
```

### 4. Start Backend Server

```bash
# Development
npm run dev

# Production
npm start
```

The server will run on `http://localhost:5000` with the following endpoints:

- `POST /api/auth/register` - Register with referral code
- `GET /api/referral/stats/:userId` - Get referral statistics
- `GET /api/referral/hierarchy/:userId` - Get referral network
- `POST /api/referral/validate-code` - Validate invite code
- `GET /api/points/transactions/:userId` - Get points history
- `POST /api/referral/generate-code` - Generate new invite code

## Frontend Setup

### 1. Install Flutter Dependencies

```bash
flutter pub get
```

### 2. Update Backend URL

In `lib/services/referral_service.dart`, update the base URL:

```dart
static const String baseUrl = 'https://your-backend-url.com'; // Update this
```

### 3. Firebase Configuration

Ensure your `firebase_options.dart` is properly configured for your project.

### 4. Build and Run

```bash
# Debug mode
flutter run

# Release build
flutter build apk --release
```

## Features Overview

### Registration with Referral Code

Users can register with an optional referral code:
- Real-time code validation
- Referrer information display
- Automatic points award on successful registration

### Invite System

- **Unique 8-character codes** for each user
- **Shareable links** with QR codes
- **Native sharing** integration
- **Code regeneration** capability

### Points System

- **Level 1**: 5 points for direct referrals
- **Level 2**: 3 points for referrals of your referrals
- **Level 3**: 1 point for third-level referrals
- **Automatic calculation** and real-time updates

### Statistics Dashboard

- Total points and referrals
- Network breakdown by level
- Transaction history
- Recent referral activity

## Security Features

### Backend Security
- **Helmet.js** for security headers
- **Rate limiting** (100 requests/15min, 5 registrations/hour)
- **Input validation** with Joi
- **Authentication middleware** with Firebase tokens
- **CORS protection** with allowed origins

### Database Security
- **Firestore rules** restrict access to user's own data
- **Server-side validation** prevents manipulation
- **Duplicate referral prevention**
- **Self-referral blocking**

### Validation Checks
- Unique invite codes
- Active referrer accounts
- Maximum referral depth (3 levels)
- Duplicate registration prevention

## Deployment

### Backend Deployment (Heroku Example)

1. **Prepare for deployment:**
```bash
# Add Procfile
echo "web: node index.js" > Procfile

# Set environment variables in Heroku dashboard
heroku config:set FIREBASE_PROJECT_ID=your-project-id
heroku config:set NODE_ENV=production
```

2. **Deploy:**
```bash
git add .
git commit -m "Deploy referral system"
git push heroku main
```

### Flutter Deployment

1. **Android:**
```bash
flutter build apk --release
# Upload to Google Play Store
```

2. **iOS:**
```bash
flutter build ios --release
# Upload to App Store Connect
```

## Testing

### Backend Testing
```bash
# Test registration endpoint
curl -X POST http://localhost:5000/api/auth/register \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_FIREBASE_TOKEN" \
  -d '{"displayName": "Test User", "referralCode": "ABC12345"}'

# Test validation endpoint  
curl -X POST http://localhost:5000/api/referral/validate-code \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_FIREBASE_TOKEN" \
  -d '{"code": "ABC12345"}'
```

### Frontend Testing
1. Register a new user without referral code
2. Note their invite code
3. Register another user with the first user's code
4. Verify points were awarded
5. Test the sharing functionality

## Monitoring & Analytics

### Backend Monitoring
- Monitor API response times
- Track registration success rates
- Monitor referral conversion rates
- Watch for abuse patterns

### Database Monitoring
- Monitor Firestore read/write operations
- Track storage usage
- Monitor index performance

### Recommended Metrics
- **Referral conversion rate**: Successful referrals / Total codes shared
- **Network growth rate**: New users via referrals / Total new users
- **Points distribution**: Average points per user
- **Engagement rate**: Active referrers / Total users

## Troubleshooting

### Common Issues

1. **"Firebase Admin initialization failed"**
   - Check `GOOGLE_APPLICATION_CREDENTIALS` path
   - Verify service account JSON file exists
   - Ensure Firebase project ID is correct

2. **"Invalid or inactive referral code"**
   - Code might be deactivated
   - Check Firestore `inviteCodes` collection
   - Verify code format (8 characters, uppercase)

3. **"Too many requests"**
   - Rate limiting is active
   - Wait before retrying
   - Check if IP is blocked

4. **Points not awarded**
   - Check Firestore security rules
   - Verify referral hierarchy depth
   - Check for duplicate referrals

### Debug Mode
Enable debug logging in backend:

```javascript
// Add to backend/index.js
const DEBUG = process.env.NODE_ENV !== 'production';
if (DEBUG) {
  console.log('Debug mode enabled');
}
```

## Scaling Considerations

### Database Optimization
- Use Firestore composite indexes
- Implement pagination for large datasets
- Consider data archiving for old transactions

### Backend Scaling
- Use load balancers for multiple instances
- Implement caching for frequently accessed data
- Consider microservices architecture

### Performance Monitoring
- Monitor API latency
- Track database query performance
- Set up alerts for high error rates

## Support & Maintenance

### Regular Tasks
- Monitor referral abuse patterns
- Update security dependencies
- Review and optimize database queries
- Backup critical data

### Updates & Features
- Add referral leaderboards
- Implement referral contests
- Add social media integration
- Create admin dashboard

## API Documentation

### Authentication
All API endpoints require Firebase authentication token in header:
```
Authorization: Bearer <firebase_id_token>
```

### Error Responses
```json
{
  "error": "Error message description"
}
```

### Success Responses
Registration:
```json
{
  "message": "User registered successfully",
  "user": { /* user object */ },
  "inviteCode": "ABC12345",
  "inviteLink": "https://yourapp.com/invite/ABC12345"
}
```

Referral Stats:
```json
{
  "totalPoints": 150,
  "totalReferrals": 10,
  "inviteCode": "ABC12345",
  "inviteLink": "https://yourapp.com/invite/ABC12345",
  "referralLevel": 1,
  "network": {
    "level1": 10,
    "level2": 5,
    "level3": 2,
    "total": 17
  },
  "recentReferrals": [],
  "recentTransactions": []
}
```

## License & Credits

This referral system is built for the Fantasy League application and includes:
- Firebase integration
- Flutter UI components
- Node.js backend with Express
- Security best practices
- Comprehensive documentation

For support or questions, refer to the project documentation or contact the development team.
