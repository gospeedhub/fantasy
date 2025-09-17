# 🎁 Fantasy League Referral System - Complete Setup Guide

## 📋 Overview

This comprehensive referral system has been implemented for the Fantasy League Flutter application with the following features:

- **3-level referral hierarchy** with points: Level 1 (5 points), Level 2 (3 points), Level 3 (1 point)
- **Dual points system**: Both referrer and referred user get 5 points
- **Unique invite codes** and shareable links with QR code generation
- **Real-time points tracking** and transaction history
- **Age verification** (18+) for all sign-up methods
- **Google Sign-in integration** with referral code support
- **Native sharing** integration for easy friend invitations
- **Comprehensive navigation** with bottom navigation bar

## 🚀 Quick Start

### 1. Backend Setup

```bash
cd backend
npm install
cp env.example .env
# Configure your Firebase credentials
npm run dev
```

### 2. Frontend Setup

```bash
flutter pub get
# Update backend URL in lib/services/referral_service.dart
flutter run
```

## 🔧 Complete Setup Requirements

### Backend Dependencies

All required packages are already in `backend/package.json`:
- `express` - Web framework
- `firebase-admin` - Firebase Admin SDK
- `cors` - Cross-origin resource sharing
- `helmet` - Security headers
- `express-rate-limit` - Rate limiting
- `joi` - Input validation
- `crypto` - Invite code generation

### Frontend Dependencies

All required packages are already in `pubspec.yaml`:
- `http` - API calls
- `share_plus` - Native sharing
- `qr_flutter` - QR code generation
- `firebase_auth` - Authentication
- `get` - State management

### Environment Configuration

Create `.env` file in `backend/` directory:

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

### Firebase Service Account Setup

1. Go to Firebase Console → Project Settings → Service Accounts
2. Click "Generate new private key"
3. Save as `serviceAccountKey.json` in `backend/` folder
4. **⚠️ Never commit this file to version control** (already added to .gitignore)

## 🗄️ Database Schema

### Firestore Collections

#### 1. users
```javascript
{
  uid: string,
  email: string,
  displayName: string,
  photoURL: string,
  createdAt: timestamp,
  inviteCode: string,           // Unique 8-character code
  inviteLink: string,           // Full invite URL
  totalPoints: number,          // Total referral points earned
  totalReferrals: number,       // Total direct referrals made
  referredBy: string,           // UID of user who referred this user
  referralLevel: number,        // Level in referral hierarchy (0-3)
  updatedAt: timestamp
}
```

#### 2. referrals
```javascript
{
  id: string,
  referrerId: string,           // UID of user who made the referral
  referredUserId: string,       // UID of user who was referred
  inviteCode: string,           // Invite code used
  pointsAwarded: number,        // Points awarded (5 for both users)
  level: number,                // Referral level (1, 2, or 3)
  status: string,               // "pending", "completed", "cancelled"
  createdAt: timestamp,
  completedAt: timestamp
}
```

#### 3. inviteCodes
```javascript
{
  code: string,                 // The invite code (primary key)
  userId: string,               // UID of user who owns this code
  isActive: boolean,            // Whether code is still valid
  usageCount: number,           // Number of times code has been used
  maxUsage: number,             // Maximum allowed usage (null = unlimited)
  createdAt: timestamp,
  updatedAt: timestamp
}
```

#### 4. referralHierarchy
```javascript
{
  userId: string,               // UID of the user
  level1: [userId1, userId2],   // Array of direct referrals
  level2: [userId3, userId4],   // Array of level 2 referrals
  level3: [userId5, userId6],   // Array of level 3 referrals
  totalNetwork: number,         // Total users in their network
  updatedAt: timestamp
}
```

#### 5. pointsTransactions
```javascript
{
  id: string,                   // Auto-generated document ID
  userId: string,               // UID of user receiving points
  type: string,                 // "referral_bonus", "level2_bonus", "level3_bonus", "referral_signup_bonus"
  points: number,               // Points awarded/deducted
  referralId: string,           // Reference to referral that triggered this
  description: string,          // Human-readable description
  createdAt: timestamp
}
```

## 🏆 Points System

### Point Awards:
- **Referrer**: 5 points for successful referral
- **Referred User**: 5 points for signing up with referral code
- **Level 2**: 3 points for referrals of your referrals
- **Level 3**: 1 point for third-level referrals

### Example:
```
User A refers User B → A gets 5 points, B gets 5 points
User B refers User C → A gets 3 points, B gets 5 points, C gets 5 points
User C refers User D → A gets 1 point, B gets 3 points, C gets 5 points, D gets 5 points
```

## 🔐 Security Features

### Backend Security
- **Helmet.js** for security headers
- **Rate limiting**: 100 requests/15min, 5 registrations/hour
- **Input validation** with Joi schemas
- **Authentication middleware** with Firebase tokens
- **CORS protection** with configurable origins

### Database Security
- **Firestore rules** restrict access to user's own data
- **Server-side validation** prevents manipulation
- **Duplicate referral prevention**
- **Self-referral blocking**

### Validation Checks
- Unique invite codes (8 characters, uppercase)
- Active referrer accounts
- Maximum referral depth (3 levels)
- Age verification (18+ required)

## 📱 User Experience Features

### Registration Flow
1. **Email/Password Registration**: Standard form with age verification and optional referral code
2. **Google Sign-in**: Age verification dialog + optional referral code input
3. **OTP Registration**: Email verification with age and referral code support

### Referral System
- **Real-time code validation** with visual feedback
- **Referrer information display** when code is valid
- **Automatic points distribution** upon successful registration
- **Invite code generation** and regeneration capability

### Sharing Features
- **Native share dialog** integration (WhatsApp, Messages, etc.)
- **QR code generation** for easy sharing
- **Custom share message** with app information
- **Copy to clipboard** functionality

## 🧭 Navigation Structure

### Bottom Navigation
- **Home** (index 0) - Main dashboard with referral sharing
- **Build Team** (index 1) - Fantasy team creation
- **Referrals** (index 2) - Referral management and stats
- **Profile** (index 3) - User profile and settings

### Screen Navigation
- All screens are properly linked and navigatable
- Referral screens accessible from bottom navigation
- Quick action cards on home screen for easy access

## 🔌 API Endpoints

| Method | Endpoint | Description | Authentication |
|--------|----------|-------------|----------------|
| POST | `/api/auth/register` | Register with referral code | Required |
| GET | `/api/referral/stats/:userId` | Get referral statistics | Required |
| GET | `/api/referral/hierarchy/:userId` | Get network hierarchy | Required |
| POST | `/api/referral/validate-code` | Validate invite code | Required |
| GET | `/api/points/transactions/:userId` | Get points history | Required |
| POST | `/api/referral/generate-code` | Generate new invite code | Required |

## 🗂️ Required Firestore Indexes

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

## 🚀 Deployment

### Backend Deployment
1. Set up production Firebase project
2. Configure environment variables
3. Deploy to your preferred platform (Heroku, AWS, etc.)
4. Set up monitoring and logging

### Frontend Deployment
1. Update backend URL for production
2. Build release versions for Android/iOS
3. Deploy to app stores
4. Monitor crash reports and analytics

## 🧪 Testing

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
4. Verify both users received 5 points
5. Test the sharing functionality

## [STATUS] Monitoring & Analytics

### Key Metrics
- **Referral Conversion Rate**: Successful referrals / Total invites
- **Network Growth**: New referral users / Total new users  
- **Engagement Rate**: Active referrers / Total users
- **Points Distribution**: Average points per user level

### Recommended Tracking
- API response times
- Registration success rates
- Code validation attempts
- Share button usage
- Age verification completion rates

## 🐛 Troubleshooting

### Common Issues

1. **"Firebase Admin initialization failed"**
   - Check `GOOGLE_APPLICATION_CREDENTIALS` path
   - Verify service account JSON file exists
   - Ensure Firebase project ID is correct

2. **"Missing or insufficient indexes"**
   - Create the 5 composite indexes listed above
   - Wait for index creation to complete
   - Check Firestore console for index status

3. **"Invalid or inactive referral code"**
   - Code might be deactivated
   - Check Firestore `inviteCodes` collection
   - Verify code format (8 characters, uppercase)

4. **Points not awarded**
   - Check Firestore security rules
   - Verify referral hierarchy depth
   - Check for duplicate referrals
   - Ensure both users receive points

5. **Navigation issues**
   - Verify all routes are properly defined in `app_router.dart`
   - Check bottom navigation implementation
   - Ensure referral screens are accessible

### Debug Mode
Enable debug logging in backend:

```javascript
// Add to backend/index.js
const DEBUG = process.env.NODE_ENV !== 'production';
if (DEBUG) {
  console.log('Debug mode enabled');
}
```

## [REFRESHING] Recent Updates

### Version 1.1 (Current)
- [SUCCESS] Added age verification (18+) for all sign-up methods
- [SUCCESS] Integrated referral code support in Google Sign-in
- [SUCCESS] Updated bottom navigation to include referral screens
- [SUCCESS] Changed home screen text to "Share your invite link or promocode"
- [SUCCESS] Replaced copy button with share button for native sharing
- [SUCCESS] Updated points system to award 5 points to both users
- [SUCCESS] Added comprehensive .gitignore for sensitive files
- [SUCCESS] Fixed navigation between all screens

### Previous Features
- [SUCCESS] 3-level referral hierarchy
- [SUCCESS] Unique invite code generation
- [SUCCESS] Real-time validation
- [SUCCESS] Points transaction tracking
- [SUCCESS] Security and rate limiting

## 📞 Support

For questions, issues, or feature requests:
- Check this setup guide
- Review the database schema
- Test the API endpoints
- Contact the development team

---

**Built with ❤️ for Fantasy League**

*Last updated: December 2024*
