# Referral System Database Schema

## Firestore Collections Structure

### 1. users (Updated)
```
users/{userId}
{
  uid: string,
  email: string,
  displayName: string,
  photoURL: string,
  createdAt: timestamp,
  
  // Referral fields
  inviteCode: string,           // Unique 8-character code (e.g., "ABC12345")
  inviteLink: string,           // Full invite URL
  totalPoints: number,          // Total referral points earned
  totalReferrals: number,       // Total direct referrals made
  referredBy: string,           // UID of user who referred this user (null if organic)
  referralLevel: number,        // Level in referral hierarchy (0 = organic, 1-3 = referred)
  
  // Metadata
  updatedAt: timestamp
}
```

### 2. referrals
```
referrals/{referralId}
{
  id: string,                   // Auto-generated document ID
  referrerId: string,           // UID of user who made the referral
  referredUserId: string,       // UID of user who was referred
  inviteCode: string,           // Invite code used
  pointsAwarded: number,        // Points awarded for this referral (5, 3, or 1)
  level: number,                // Referral level (1, 2, or 3)
  status: string,               // "pending", "completed", "cancelled"
  createdAt: timestamp,
  completedAt: timestamp
}
```

### 3. inviteCodes
```
inviteCodes/{inviteCode}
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

### 4. referralHierarchy
```
referralHierarchy/{userId}
{
  userId: string,               // UID of the user
  level1: [userId1, userId2],   // Array of direct referrals (level 1)
  level2: [userId3, userId4],   // Array of level 2 referrals
  level3: [userId5, userId6],   // Array of level 3 referrals
  totalNetwork: number,         // Total users in their network
  updatedAt: timestamp
}
```

### 5. pointsTransactions
```
pointsTransactions/{transactionId}
{
  id: string,                   // Auto-generated document ID
  userId: string,               // UID of user receiving points
  type: string,                 // "referral_bonus", "level2_bonus", "level3_bonus"
  points: number,               // Points awarded/deducted
  referralId: string,           // Reference to referral that triggered this
  description: string,          // Human-readable description
  createdAt: timestamp
}
```

## Referral Point System

### Point Awards:
- **Level 1 (Direct Referral)**: 5 points
- **Level 2 (Referral's Referral)**: 3 points  
- **Level 3 (Level 2's Referral)**: 1 point

### Example Hierarchy:
```
User A refers User B → A gets 5 points (Level 1)
User B refers User C → A gets 3 points (Level 2), B gets 5 points (Level 1)
User C refers User D → A gets 1 point (Level 3), B gets 3 points (Level 2), C gets 5 points (Level 1)
```

## Security Rules

### Firestore Rules:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Users can read/write their own user document
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
      allow read: if request.auth != null; // Allow reading other users for referral display
    }
    
    // Referrals - users can read their own referrals
    match /referrals/{referralId} {
      allow read: if request.auth != null && 
        (resource.data.referrerId == request.auth.uid || 
         resource.data.referredUserId == request.auth.uid);
      allow write: if false; // Only backend can write referrals
    }
    
    // Invite codes - users can read any code for validation
    match /inviteCodes/{code} {
      allow read: if request.auth != null;
      allow write: if false; // Only backend can manage codes
    }
    
    // Referral hierarchy - users can read their own hierarchy
    match /referralHierarchy/{userId} {
      allow read: if request.auth != null && request.auth.uid == userId;
      allow write: if false; // Only backend can update hierarchy
    }
    
    // Points transactions - users can read their own transactions
    match /pointsTransactions/{transactionId} {
      allow read: if request.auth != null && resource.data.userId == request.auth.uid;
      allow write: if false; // Only backend can create transactions
    }
  }
}
```

## Indexes Required

### Composite Indexes:
1. `referrals`: `referrerId` ASC, `createdAt` DESC
2. `referrals`: `referredUserId` ASC, `createdAt` DESC  
3. `referrals`: `level` ASC, `status` ASC, `createdAt` DESC
4. `pointsTransactions`: `userId` ASC, `createdAt` DESC
5. `users`: `inviteCode` ASC (for quick code lookups)

## API Endpoints Design

### Backend Endpoints:
- `POST /api/auth/register` - Register with optional referral code
- `GET /api/referral/stats/:userId` - Get user's referral statistics
- `GET /api/referral/hierarchy/:userId` - Get user's referral network
- `POST /api/referral/generate-code` - Generate new invite code
- `POST /api/referral/validate-code` - Validate invite code
- `GET /api/points/transactions/:userId` - Get user's points history
