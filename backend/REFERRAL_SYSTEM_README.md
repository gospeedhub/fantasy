# Fantasy League Referral System - Backend Documentation

## Overview

The Fantasy League backend includes a comprehensive referral system that allows users to:
- Register with referral codes
- Generate unique invite codes
- Track referral statistics and network
- Manage points and transactions
- Build multi-level referral hierarchies

## System Architecture

### Collections Structure

1. **users** - User profiles with referral data
2. **inviteCodes** - Unique invite codes and their usage
3. **referrals** - Referral relationships and transactions
4. **referralHierarchy** - Multi-level referral network structure
5. **pointsTransactions** - Points history and audit trail

### Referral Levels

- **Level 0**: Direct referrals (5 points)
- **Level 1**: Second-level referrals (3 points)
- **Level 2**: Third-level referrals (1 point)
- **Level 3**: Maximum depth (no points)

## API Endpoints

### 1. User Registration with Referral
```
POST /api/auth/register
```

**Purpose**: Register a new user or update existing user with referral system data

**Authentication**: Required (Bearer token)

**Request Body**:
```json
{
  "displayName": "John Doe",
  "referralCode": "ABC12345" // Optional
}
```

**Response**:
```json
{
  "message": "User registered successfully",
  "user": {
    "uid": "user123",
    "email": "john@example.com",
    "displayName": "John Doe",
    "inviteCode": "XYZ67890",
    "inviteLink": "https://yourapp.com/invite/XYZ67890",
    "totalPoints": 5,
    "totalReferrals": 0,
    "referralLevel": 0
  },
  "inviteCode": "XYZ67890",
  "inviteLink": "https://yourapp.com/invite/XYZ67890"
}
```

### 2. Get Referral Statistics
```
GET /api/referral/stats/:userId
```

**Purpose**: Retrieve comprehensive referral statistics for a user

**Authentication**: Required (Bearer token)

**Response**:
```json
{
  "totalPoints": 25,
  "totalReferrals": 3,
  "inviteCode": "XYZ67890",
  "inviteLink": "https://yourapp.com/invite/XYZ67890",
  "referralLevel": 0,
  "network": {
    "level1": 2,
    "level2": 1,
    "level3": 0,
    "total": 3
  },
  "recentReferrals": [...],
  "recentTransactions": [...]
}
```

### 3. Get Referral Hierarchy
```
GET /api/referral/hierarchy/:userId
```

**Purpose**: Retrieve detailed referral network structure

**Authentication**: Required (Bearer token)

**Response**:
```json
{
  "totalNetwork": 3,
  "levels": {
    "level1": [
      {
        "uid": "user456",
        "displayName": "Jane Smith",
        "email": "jane@example.com",
        "photoURL": "https://...",
        "joinedAt": "2024-01-15T10:30:00Z"
      }
    ],
    "level2": [...],
    "level3": [...]
  },
  "updatedAt": "2024-01-15T10:30:00Z"
}
```

### 4. Validate Invite Code (Public)
```
POST /api/referral/validate-code-public
```

**Purpose**: Validate an invite code without authentication (for registration)

**Authentication**: None required

**Request Body**:
```json
{
  "code": "ABC12345"
}
```

**Response**:
```json
{
  "valid": true,
  "code": "ABC12345",
  "referrer": {
    "displayName": "John Doe",
    "photoURL": "https://..."
  },
  "usageCount": 2
}
```

### 5. Validate Invite Code (Authenticated)
```
POST /api/referral/validate-code
```

**Purpose**: Validate an invite code with authentication (prevents self-referral)

**Authentication**: Required (Bearer token)

**Request Body**:
```json
{
  "code": "ABC12345"
}
```

**Response**: Same as public endpoint, but prevents self-referral

### 6. Get Points Transaction History
```
GET /api/points/transactions/:userId?limit=20&offset=0
```

**Purpose**: Retrieve user's points transaction history

**Authentication**: Required (Bearer token)

**Query Parameters**:
- `limit`: Number of transactions to return (default: 20)
- `offset`: Number of transactions to skip (default: 0)

**Response**:
```json
{
  "transactions": [
    {
      "id": "txn123",
      "userId": "user123",
      "type": "referral_signup_bonus",
      "points": 5,
      "referralId": "ref456",
      "description": "Referral signup bonus",
      "createdAt": "2024-01-15T10:30:00Z"
    }
  ],
  "hasMore": false
}
```

### 7. Generate New Invite Code
```
POST /api/referral/generate-code
```

**Purpose**: Generate a new invite code (deactivates old one)

**Authentication**: Required (Bearer token)

**Response**:
```json
{
  "message": "New invite code generated successfully",
  "inviteCode": "NEW12345",
  "inviteLink": "https://yourapp.com/invite/NEW12345"
}
```

## Points System

### Point Distribution

1. **New User with Referral**: 5 points
2. **Direct Referrer**: 5 points
3. **Level 1 Referrer**: 3 points
4. **Level 2 Referrer**: 1 point

### Transaction Types

- `referral_signup_bonus` - Points for signing up with referral
- `level1_bonus` - Points for direct referral
- `level2_bonus` - Points for second-level referral
- `level3_bonus` - Points for third-level referral

## Security Features

### Rate Limiting
- **General**: 100 requests per 15 minutes
- **Registration**: 5 attempts per hour
- **Code Validation**: 20 attempts per 5 minutes

### Authentication
- JWT token validation for protected endpoints
- User can only access their own data
- Prevents self-referral

### Input Validation
- Joi schema validation for all inputs
- Referral code format validation (8 characters)
- Display name length validation (2-50 characters)

## Error Handling

### Common Error Responses

```json
{
  "error": "Invalid or inactive referral code"
}

{
  "error": "Cannot refer yourself"
}

{
  "error": "You have already been referred by someone else"
}

{
  "error": "Service temporarily unavailable. Firebase not initialized."
}
```

### HTTP Status Codes

- `200` - Success
- `201` - Created
- `400` - Bad Request (validation errors)
- `401` - Unauthorized (missing/invalid token)
- `403` - Forbidden (access denied)
- `404` - Not Found
- `503` - Service Unavailable (Firebase issues)

## Setup and Configuration

### Environment Variables

Create a `.env` file in the backend directory:

```env
FIREBASE_PROJECT_ID=your-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
PORT=5000
NODE_ENV=development
APP_BASE_URL=https://yourapp.com
```

### Firebase Setup

1. Create a Firebase project
2. Download service account key as `serviceAccountKey.json`
3. Place in backend directory
4. Enable Firestore database

### Installation

```bash
cd backend
npm install
npm start
```

## Testing

Run the test script to verify all endpoints:

```bash
cd backend
npm install axios
node test-backend.js
```

## Monitoring and Logging

The system includes comprehensive logging for:
- User registration and updates
- Referral processing
- Points transactions
- Error conditions
- Firebase connection status

## Best Practices

1. **Always validate referral codes** before processing
2. **Use batch operations** for atomic updates
3. **Implement proper error handling** for all endpoints
4. **Monitor rate limiting** to prevent abuse
5. **Regular backup** of referral data
6. **Audit trail** for all points transactions

## Troubleshooting

### Common Issues

1. **Firebase Connection Failed**
   - Check service account key file
   - Verify project ID in environment variables
   - Ensure Firestore is enabled

2. **Referral Code Not Working**
   - Verify code exists in database
   - Check if code is active
   - Ensure user hasn't been referred before

3. **Points Not Awarded**
   - Check referral hierarchy
   - Verify user levels
   - Review transaction logs

### Debug Mode

Enable debug logging by setting `NODE_ENV=development` in your environment variables.
