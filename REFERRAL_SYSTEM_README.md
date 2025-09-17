# 🎁 Referral Reward System

A comprehensive 3-level referral system built for the Fantasy League Flutter application with Node.js backend and Firebase integration.

## ✨ Features

### 🔗 Invite System
- **Unique 8-character invite codes** for each user
- **Shareable invite links** with QR code generation
- **Native sharing integration** for easy friend invitations
- **Real-time code validation** during registration

### 🏆 3-Level Reward Structure
- **Level 1 (Direct Referral)**: 5 points
- **Level 2 (Referral's Referral)**: 3 points  
- **Level 3 (Third Level)**: 1 point
- **Automatic point calculation** and distribution

### [STATUS] Analytics & Tracking
- **Real-time statistics dashboard**
- **Network hierarchy visualization**
- **Points transaction history**
- **Referral performance metrics**

### 🔒 Security & Validation
- **Duplicate referral prevention**
- **Self-referral blocking**
- **Rate limiting protection**
- **Firestore security rules**
- **Input validation and sanitization**

## 🚀 Quick Start

### Backend Setup
```bash
cd backend
npm install
cp env.example .env
# Configure your Firebase credentials
npm run dev
```

### Frontend Setup
```bash
flutter pub get
# Update backend URL in lib/services/referral_service.dart
flutter run
```

## 📱 User Journey

### 1. Registration
- User registers with optional referral code
- Real-time validation shows referrer info
- Points automatically awarded upon successful registration

### 2. Inviting Friends
- User gets unique invite code and shareable link
- QR code generation for easy sharing
- Native share dialog integration

### 3. Tracking Progress
- View total points and referral count
- See network breakdown by level
- Access detailed transaction history

## 🛠 Technical Architecture

### Backend (Node.js + Express)
- **Authentication**: Firebase Admin SDK
- **Database**: Firestore with optimized queries
- **Security**: Helmet, CORS, Rate limiting
- **Validation**: Joi schema validation

### Frontend (Flutter)
- **State Management**: GetX
- **HTTP Client**: Built-in http package
- **Sharing**: share_plus plugin
- **QR Codes**: qr_flutter plugin

### Database Schema
- **users**: User profiles with referral data
- **referrals**: Referral relationship tracking
- **inviteCodes**: Active invite code management
- **referralHierarchy**: Network structure
- **pointsTransactions**: Points history

## [STATUS] API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/auth/register` | Register with referral code |
| GET | `/api/referral/stats/:userId` | Get referral statistics |
| GET | `/api/referral/hierarchy/:userId` | Get network hierarchy |
| POST | `/api/referral/validate-code` | Validate invite code |
| GET | `/api/points/transactions/:userId` | Get points history |
| POST | `/api/referral/generate-code` | Generate new invite code |

## 🎨 UI Components

### Registration Screen
- Optional referral code field
- Real-time validation with visual feedback
- Referrer information display

### Invite Screen
- Prominent invite code display
- Share buttons and QR code
- Reward structure explanation
- Current statistics overview

### Stats Screen
- Points and referral overview cards
- Network breakdown visualization
- Recent transactions list
- Detailed hierarchy view

### Profile Integration
- Referral widget in profile
- Quick access to invite features
- Points display and sharing shortcuts

## 🔧 Configuration

### Environment Variables
```env
FIREBASE_PROJECT_ID=your-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
PORT=5000
ALLOWED_ORIGINS=http://localhost:3000,https://yourapp.com
```

### Flutter Configuration
```dart
// Update in lib/services/referral_service.dart
static const String baseUrl = 'https://your-backend-url.com';
```

## 🔐 Security Features

### Backend Security
- Firebase authentication middleware
- Rate limiting (100 requests/15min)
- Input validation with Joi
- CORS protection
- Helmet security headers

### Database Security
- Firestore security rules
- User data isolation
- Server-side validation
- Duplicate prevention

### Validation Checks
- Unique invite code generation
- Active referrer verification
- Maximum depth enforcement (3 levels)
- Self-referral blocking

## 📈 Monitoring & Analytics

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

## 🐛 Troubleshooting

### Common Issues

**Backend Issues:**
- Firebase initialization errors → Check credentials
- Rate limiting → Wait and retry
- Validation errors → Check input format

**Frontend Issues:**
- Network errors → Verify backend URL
- Authentication issues → Check Firebase config
- Share functionality → Verify plugin setup

### Debug Tips
- Enable debug logging in development
- Check Firestore console for data
- Monitor network requests in Flutter
- Use Firebase emulator for testing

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

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is part of the Fantasy League application. See the main project license for details.

## 📞 Support

For questions, issues, or feature requests:
- Check the setup guide: `REFERRAL_SYSTEM_SETUP_GUIDE.md`
- Review the database schema: `REFERRAL_SYSTEM_SCHEMA.md`
- Contact the development team

---

**Built with ❤️ for Fantasy League**
