# Fantasy League - Mobile App

A comprehensive Premier League fantasy football application built with Flutter that allows users to create teams, compete in leagues, make predictions, and earn points through referrals and team performance. This app provides an engaging fantasy sports experience with real-time data integration and social features.

## 🚀 Features

### Core Functionality
- **User Authentication**: Email/password and Google Sign-In with Firebase Auth
- **Team Building**: Create Premier League fantasy teams with budget management and player selection

- **Real-time Scoring**: Live points calculation based on actual Premier League player performance
- **Predictions**: Make Premier League match predictions and season winner predictions
- **Leaderboards**: Track rankings across different leagues and time periods
- **Referral System**: Earn points by inviting friends with multi-level point rewards

### Advanced Features
- **Push Notifications**: Real-time updates for matches, scores, and league activities
- **Deep Linking**: Smart invite links with QR codes for easy sharing
- **Profile Management**: Customizable profiles with photo uploads
- **Points Analysis**: Detailed breakdown of points earned and performance metrics
- **Team Statistics**: Comprehensive Premier League team performance tracking
- **Points System**: Earn points through referrals, predictions, and team performance

## 🛠️ Technical Stack

### Frontend
- **Framework**: Flutter 3.8.1+
- **State Management**: GetX for reactive state management
- **UI Components**: Material Design with custom theming
- **Charts**: FL Chart for data visualization
- **Animations**: Flutter Animate for smooth transitions

### Backend Integration
- **Authentication**: Firebase Auth with Google Sign-In
- **Database**: Cloud Firestore for real-time data
- **Storage**: Firebase Storage for user uploads
- **Functions**: Cloud Functions for server-side logic
- **Analytics**: Firebase Analytics and Crashlytics
- **Notifications**: Firebase Cloud Messaging (FCM)

### External APIs
- **Premier League Data**: Integration with Premier League APIs for live match data
- **Player Statistics**: Real-time Premier League player performance data
- **League Standings**: Live Premier League table updates

## 📱 App Architecture

### Project Structure
```
lib/
├── assets/                 # Images, SVGs, and animations
├── config/                 # App configuration and constants
├── constants/              # App-wide constants
├── controllers/            # GetX controllers for state management
├── models/                 # Data models and DTOs
├── routes/                 # Navigation and routing
├── screens/                # UI screens organized by feature
├── services/               # Business logic and API services
├── theme/                  # App theming and styling
├── utils/                  # Utility functions and helpers
└── widgets/                # Reusable UI components
```

### Key Controllers
- **AuthService**: Handles authentication and user management
- **TeamController**: Manages fantasy team creation and management
- **ScoringController**: Handles points calculation and scoring logic
- **PredictionController**: Manages prediction functionality
- **ReferralController**: Handles referral system and rewards

### Service Layer
- **ApiService**: Unified API communication layer
- **NotificationService**: Push notification management
- **DeepLinkService**: Deep linking and invite system
- **PointsAnalysisService**: Points calculation and analysis

## 🎨 User Interface

### Design System
- **Primary Color**: Deep blue (#134D85) for professional sports aesthetic
- **Typography**: Inter for body text, BebasNeue for headlines
- **Components**: Material Design with custom styling
- **Responsive**: Optimized for various screen sizes

### Navigation Flow
1. **Splash Screen** → **Onboarding** → **Authentication**
2. **Main App** with bottom navigation (Home, Players, Team, Profile)
3. **Feature Screens**: Team Builder, Predictions, Leaderboards, Referrals

## 🔧 Setup and Installation

### Prerequisites
- Flutter SDK 3.8.1 or higher
- Dart SDK (included with Flutter)
- Android Studio / VS Code with Flutter extensions
- Firebase project configured

### Installation Steps

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd fantasy_league
   ```

2. **Install dependencies**
```bash
flutter pub get
   ```

3. **Configure Firebase**
   - Create a Firebase project
   - Download `google-services.json` (Android) and `GoogleService-Info.plist` (iOS)
   - Place them in the appropriate platform directories
   - Update `lib/firebase_options.dart` with your project configuration

4. **Environment Setup**
   - Copy `.env.example` to `.env`
   - Configure your API keys and environment variables

5. **Run the app**
   ```bash
   flutter run
   ```

### Platform-Specific Setup

#### Android
- Minimum SDK version: 21
- Target SDK version: 34
- Google Services plugin configured

#### iOS
- Minimum iOS version: 11.0
- Google Sign-In configured
- Push notification capabilities enabled

## 🏗️ Development

### Code Organization
- **MVC Pattern**: Controllers handle business logic, Models define data structures, Views are UI screens
- **Service Layer**: Centralized business logic and API communication
- **Reactive Programming**: GetX for state management and reactive updates
- **Dependency Injection**: GetX dependency injection for service management

### Key Dependencies
```yaml
dependencies:
  flutter: sdk: flutter
  get: ^4.7.2                    # State management
  firebase_core: ^3.15.2         # Firebase integration
  firebase_auth: ^5.3.1          # Authentication
  cloud_firestore: ^5.6.12       # Database
  google_sign_in: ^6.2.1         # Google authentication
  fl_chart: ^0.68.0              # Charts and graphs
  flutter_animate: ^4.5.2        # Animations
  firebase_messaging: ^15.1.3     # Push notifications
  qr_flutter: ^4.1.0             # QR code generation
  share_plus: ^10.0.0            # Social sharing
```

### Development Guidelines
- Follow Flutter/Dart best practices
- Use meaningful variable and function names
- Implement proper error handling
- Write unit tests for business logic
- Use consistent code formatting

## 📊 Features Deep Dive

### Premier League Team Building System

- **Formation Selection**: Multiple formation options (4-4-2, 3-5-2, etc.)
- **Player Categories**: Strikers (5 points), Midfielders (3 points), Defenders (2 points), Goalkeepers (1 point)


### Scoring System
- **Live Updates**: Real-time points based on actual Premier League match performance
- **Performance Metrics**: Goals, assists, clean sheets, saves, etc.
- **Weekly/Seasonal**: Multiple scoring periods
- **Detailed Analytics**: Comprehensive points breakdown

### Referral System
- **Multi-level Points**: 3-tier referral structure for earning points
- **Point Distribution**: 5 points (Level 1), 3 points (Level 2), 1 point (Level 3)
- **Smart Invites**: QR codes and deep links for easy sharing
- **Tracking**: Complete referral network visualization

### Prediction Features
- **Premier League Match Predictions**: Predict Premier League match outcomes and scores
- **Season Predictions**: Predict Premier League winners and top performers
- **Live Updates**: Real-time Premier League match updates and results
- **Performance Tracking**: Track prediction accuracy over time

## 🔒 Security and Privacy

### Data Protection
- **Firebase Security Rules**: Comprehensive Firestore security rules
- **User Authentication**: Secure authentication with Firebase Auth
- **Data Encryption**: All sensitive data encrypted in transit and at rest
- **Privacy Compliance**: GDPR and privacy policy compliance

### User Safety
- **Age Verification**: 18+ age requirement
- **Email Verification**: Required email verification for all accounts
- **Secure Storage**: Local data encrypted using GetStorage
- **Session Management**: Secure session handling and timeout

## 🚀 Deployment

### Build Configuration
- **Release Mode**: Optimized builds for production
- **Code Obfuscation**: Dart code obfuscation enabled
- **Asset Optimization**: Compressed images and assets
- **Performance Monitoring**: Firebase Performance Monitoring

### Distribution
- **Android**: Google Play Store deployment ready
- **iOS**: App Store deployment ready
- **Web**: Progressive Web App (PWA) support
- **CI/CD**: Automated build and deployment pipeline

## 📈 Performance Optimization

### App Performance
- **Lazy Loading**: On-demand screen loading
- **Image Optimization**: Compressed and cached images
- **State Management**: Efficient GetX state updates
- **Memory Management**: Proper disposal of controllers and streams

### Network Optimization
- **API Caching**: Intelligent data caching strategies
- **Offline Support**: Basic offline functionality
- **Request Optimization**: Efficient API call patterns
- **Error Handling**: Robust error handling and retry logic

## 🤝 Contributing

### Getting Started
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Workflow
- Follow the existing code style and patterns
- Write tests for new features
- Update documentation as needed
- Ensure all tests pass before submitting

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 📞 Support

For support, email ifemwireless@gmail.com or join our Discord community.

## 🙏 Acknowledgments

- Firebase team for excellent backend services
- Flutter team for the amazing framework
- Open source contributors and the community
- Premier League data providers for real-time statistics

---

**Built with ❤️ using Flutter and Firebase**