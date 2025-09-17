# OTP (One-Time Password) Implementation Guide

## Overview
This document describes the complete implementation of OTP-based authentication for the Fantasy League app, including both sign-in and sign-up functionality.

## Features Implemented

### [SUCCESS] **Core OTP Functionality**
- **6-digit numeric codes** sent via email
- **10-minute expiration** for security
- **Rate limiting** (30 seconds between requests)
- **Attempt limiting** (5 attempts before code expires)
- **Auto-formatting** and validation
- **Auto-submit** when 6 digits are entered

### [SUCCESS] **Security Features**
- **Input validation** on both client and server
- **Rate limiting** to prevent abuse
- **Attempt tracking** to prevent brute force
- **IP address logging** for security monitoring
- **User agent logging** for device tracking
- **Automatic cleanup** of expired/used codes

### [SUCCESS] **User Experience Features**
- **Real-time validation** feedback
- **Progress indicators** for remaining digits
- **Resend functionality** with cooldown
- **Clear error messages** for all failure cases
- **Loading states** during API calls
- **Auto-navigation** after successful authentication

## Architecture

### **Frontend (Flutter)**
```
lib/screens/auth/login_screen.dart     - OTP sign-in UI
lib/screens/auth/register_screen.dart  - OTP sign-up UI
lib/services/auth_service.dart         - OTP API calls
lib/widgets/custom_textfield.dart     - Enhanced input field
```

### **Backend (Firebase Functions)**
```
functions/index.js                     - OTP endpoints
functions/email-service.js             - Email delivery
```

### **Database (Firestore)**
```
emailOtps collection                   - OTP storage
users collection                       - User data
```

## API Endpoints

### **1. Request OTP**
```javascript
POST /requestEmailOtp
{
  "email": "user@example.com"
}
```

**Response:**
```javascript
{
  "ok": true,
  "message": "OTP sent successfully"
}
```

**Security Features:**
- 30-second rate limiting
- Email validation
- IP and user agent logging

### **2. Verify OTP**
```javascript
POST /verifyEmailOtp
{
  "email": "user@example.com",
  "code": "123456",
  "displayName": "John Doe"  // Optional for sign-up
}
```

**Response:**
```javascript
{
  "customToken": "firebase_custom_token",
  "user": { /* user data */ },
  "message": "Account verified successfully"
}
```

**Security Features:**
- 5 attempt limit
- 10-minute expiration
- Automatic cleanup
- Age verification (for sign-up)

## User Flow

### **Sign-In with OTP**
1. User enters email
2. Clicks "Send code" button
3. 6-digit code sent to email
4. User enters code in input field
5. Auto-submit when 6 digits complete
6. Firebase authentication
7. Navigation to home screen

### **Sign-Up with OTP**
1. User enters name, email, age confirmation
2. Clicks "Send code" button
3. 6-digit code sent to email
4. User enters code in input field
5. Auto-submit when 6 digits complete
6. Account creation + Firebase authentication
7. Referral system registration
8. Navigation to home screen

## Error Handling

### **Client-Side Validation**
- Empty email/code fields
- Invalid email format
- Code length validation
- Numeric-only input

### **Server-Side Validation**
- Rate limiting violations
- Expired codes
- Too many attempts
- Invalid email format
- Age verification (sign-up)

### **User Feedback**
- Clear error messages
- Success confirmations
- Loading indicators
- Progress feedback

## Security Considerations

### **Rate Limiting**
- 30 seconds between OTP requests
- Prevents spam and abuse

### **Attempt Limiting**
- Maximum 5 attempts per code
- Automatic code expiration after limit

### **Code Expiration**
- 10-minute TTL for all codes
- Automatic cleanup of expired codes

### **Input Sanitization**
- Email format validation
- Code format validation (6 digits only)
- XSS prevention through proper escaping

### **Audit Logging**
- IP address tracking
- User agent logging
- Timestamp logging
- Attempt counting

## Configuration

### **Environment Variables**
```bash
EMAIL_USER=your_gmail@gmail.com
EMAIL_PASSWORD=your_app_password
```

### **Firebase Configuration**
- Functions deployed to `us-central1`
- Firestore rules configured for OTP collection
- Authentication enabled for custom tokens

## Testing

### **Manual Testing Steps**
1. **Sign-In Flow:**
   - Enter valid email
   - Request OTP
   - Check email for code
   - Enter code and verify

2. **Sign-Up Flow:**
   - Enter name, email, confirm age
   - Request OTP
   - Check email for code
   - Enter code and verify account creation

3. **Error Scenarios:**
   - Invalid email format
   - Expired code
   - Too many attempts
   - Rate limiting

### **Debug Information**
- Console logs for all OTP operations
- Firebase Functions logs for backend debugging
- User state tracking in AuthWrapper

## Maintenance

### **Monitoring**
- Firebase Functions logs
- Firestore usage metrics
- Email delivery success rates

### **Updates**
- Deploy functions: `firebase deploy --only functions`
- Update Flutter app: `flutter build` and deploy

## Troubleshooting

### **Common Issues**
1. **OTP not received:**
   - Check email service configuration
   - Verify Gmail app password
   - Check spam folder

2. **Code verification fails:**
   - Verify code hasn't expired
   - Check attempt limits
   - Ensure correct email

3. **Rate limiting:**
   - Wait 30 seconds between requests
   - Check for existing pending OTPs

### **Debug Commands**
```bash
# Check deployed functions
firebase functions:list

# View function logs
firebase functions:log

# Deploy functions
firebase deploy --only functions
```

## Future Enhancements

### **Potential Improvements**
- SMS OTP support
- Biometric authentication
- Multi-factor authentication
- OTP history tracking
- Advanced rate limiting
- Geographic restrictions

### **Scalability Considerations**
- Redis for OTP storage
- CDN for global delivery
- Multiple email providers
- Load balancing for functions

## Conclusion

The OTP implementation provides a secure, user-friendly authentication system that balances security with usability. The comprehensive validation, rate limiting, and error handling ensure a robust user experience while maintaining security standards.

For questions or issues, refer to the Firebase Functions logs and Flutter console output for detailed debugging information.
