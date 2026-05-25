# Fantasy League - Mobile App

A comprehensive Premier League fantasy football application built with Flutter that allows users to create teams, compete in leagues, make predictions, and earn points through referrals and team performance. This app provides an engaging fantasy sports experience with real-time data integration and social features.

## 🚀 Features

### Core Functionality
- **User Authentication**: Email/password and Google Sign-In with Firebase Auth
- **Team Building**: Create Premier League fantasy teams with budget management and player selection

- **Scoring**: Live points calculation based on actual Premier League player performance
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

## 📞 Support

For support, email gospeedhub@gmail.com or join our Discord community.

## 🙏 Acknowledgments

- Firebase team for excellent backend services
- Flutter team for the amazing framework
- Premier League data providers for real-time statistics

## Repository Scope

This repository contains more than the user-facing Flutter app described above. The current codebase is organized as a multi-part Fantasy League platform:

- `lib/`: the main Flutter user app for fantasy teams, predictions, leaderboards, referrals, notifications, profiles, points analysis, legal/support pages, and Premier League data views.
- `functions/`: the active Firebase Functions backend. It contains the Node.js/Express API, Firebase callable functions, scheduled jobs, Pub/Sub workers, Firestore triggers, API-Football integration, scoring automation, cron scheduling, admin routes, points services, prediction services, mock EPL data, tests, maintenance scripts, migrations, and backfills.
- `gospeed_hub_admin_panel/`: a separate Flutter admin console for managing users, awards, leaderboards, active season data, API-Football usage, cron jobs, analytics, server metrics, usage logs, videos, predictions, knockout brackets, and admin profiles.
- `docs/` and `functions/README.md`: human-facing guides, integration notes, API documentation, architecture notes, automation guides, backend setup, and troubleshooting material.

## Platform Components

### Main Flutter App

The main app is the user product. It uses GetX, Firebase Auth, Firestore, Firebase Storage, Firebase Messaging, analytics/crash reporting, and backend/API services to power team building, scoring, predictions, referrals, rankings, awards, onboarding, support, and account flows.

Important directories:

- `lib/controllers/`: GetX controllers for feature state.
- `lib/services/`: Firebase, backend API, scoring, prediction, referral, notification, presence, deep-link, and data services.
- `lib/screens/`: user-facing screens grouped by feature.
- `lib/models/`: app data models for users, teams, predictions, points, leagues, awards, standings, and referrals.
- `lib/routes/`: app routing and auth/onboarding guards.

### Firebase Functions Backend

The backend lives in `functions/`. It is a Firebase Functions project with an Express API, Firebase Admin integration, callable functions, scheduled functions, Pub/Sub workers, and Firestore triggers. It exposes user and admin APIs, serves static/mock EPL assets, runs football data syncs, manages scoring and prediction automation, tracks API-Football usage, and registers/runs cron-based jobs.

Common backend route groups include:

- `/api/auth`
- `/api/referral`
- `/api/api-football`
- `/api/predictions`
- `/api/scoring`
- `/api/weekly`
- `/api/user-points`
- `/api/team-scores`
- `/api/admin/predictions`
- `/api/admin/analytics`
- `/api/admin/awards`
- `/api/admin/logs`
- `/api/admin/server`
- `/api/admin/cron-jobs`
- `/api/admin/api-football`
- `/api/admin/users`
- `/api/admin/winners`
- `/api/admin/user-points`

Backend setup is documented further in `functions/README.md`.

### Admin Panel

The admin panel is a separate Flutter project in `gospeed_hub_admin_panel/`. It is not a starter app; it is the operational console for GoSpeed Hub administrators. It uses Firebase Auth for admin sessions, Firestore for selected direct admin operations, and authenticated backend calls for privileged workflows.

See `gospeed_hub_admin_panel/README.md` for its feature scope, architecture, backend dependencies, configuration, access model, and local run commands.

## Local Development Map

Run the main Flutter app:

```bash
flutter pub get
flutter run
```

Run the backend:

```bash
cd functions
npm install
npm run serve
```

Run the admin panel:

```bash
cd gospeed_hub_admin_panel
flutter pub get
flutter run -d chrome \
  --dart-define=ENVIRONMENT=local \
  --dart-define=USE_HOSTED_SERVER=false \
  --dart-define=LOCALHOST_URL=http://127.0.0.1:5001/gospeed-hub/us-central1/api
```

Run checks:

```bash
flutter analyze
flutter test
cd functions && npm test
cd ../gospeed_hub_admin_panel && flutter analyze && flutter test
```

## Configuration Notes

- The main app and admin panel both rely on `lib/firebase_options.dart` files generated for the intended Firebase project.
- The backend requires Firebase Admin credentials or a Firebase runtime environment. For local development, configure `functions/.env` from `functions/env.example` and use the Firebase Functions emulator or secure local application default credentials.
- The admin panel intentionally uses Flutter `--dart-define` values for backend URL selection instead of bundling `.env` as an app asset.
- Keep Firebase service account files, production API keys, and local `.env` values out of source control.

## Documentation Map

- `functions/README.md`: active backend setup, route groups, Firebase Functions exports, scripts, deployment, and configuration notes.
- `gospeed_hub_admin_panel/README.md`: admin panel scope and runbook.

---

**Built with ❤️ using Flutter and Firebase**
