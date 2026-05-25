# gospeed_hub_admin_panel

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Project Scope

This is the GoSpeed Hub administrative console for the Fantasy League platform. It is a separate Flutter application from the user-facing mobile app and is intended for trusted administrators who manage users, operational data, rewards, analytics, API-Football usage, cron jobs, server metrics, prediction controls, videos, and knockout bracket data.

The admin panel uses Firebase Authentication for sign-in, Cloud Firestore/Firebase Storage for selected direct data operations, and authenticated calls to the Firebase Functions backend for server-side administrative workflows.

## Current Feature Areas

- **Admin authentication**: email/password, Google sign-in, invite-based registration, password reset, forced password change, role checks, session tracking, and admin presence.
- **Dashboard**: high-level metrics, active user summaries, recent activity, top users, server/API status, and responsive desktop/mobile navigation.
- **User management**: user listing, filtering, detail views, account actions, admin invite handling, and user data inspection.
- **Awards and winners**: award CRUD, weekly winner selection, season winner selection, season prediction winners, and bracket winner workflows.
- **Leaderboards**: admin views for fantasy rankings and standings-related data.
- **Data management**: active season teams, players, fixtures, standings, Firestore document editing, master data services, and API-Football sync controls.
- **API-Football operations**: quota/usage visibility, request tracking, and sync entry points for teams, fixtures, full syncs, and statistics.
- **Cron jobs**: Firestore-backed cron job listing/state, enable/disable controls, manual triggers through backend endpoints, schedule updates, queue status, and execution logs.
- **Analytics and logs**: usage analytics, date-range filtering, admin/user usage logs, session analytics, and charts.
- **Server monitoring**: health checks, metrics history, status cards, and heatmap/chart visualizations.
- **Predictions and knockout**: prediction toggles/notifications and knockout bracket management.
- **Video management**: Firebase-backed video metadata and upload workflows.

## Architecture

```
lib/
├── config/                 # Admin app configuration
├── constants/              # Shared collection names and constants
├── controllers/admin/      # GetX controllers for admin screens
├── models/admin/           # Admin DTOs and analytics/API/server models
├── models/football/        # Football and knockout reference models
├── routes/                 # Admin routes
├── screens/admin/          # Admin UI modules
├── services/admin/         # Auth, API, Firestore, analytics, cron, data services
├── services/               # Shared services used by admin flows
├── theme/                  # Admin theme
├── utils/                  # Network, logging, responsive helpers
└── widgets/admin/          # Reusable admin UI components
```

Key entry points:

- `lib/main.dart` initializes Firebase, GetStorage, analytics/crashlytics where supported, admin services, usage logging, and `GetMaterialApp`.
- `lib/widgets/admin_wrapper.dart` resolves the Firebase/admin session and redirects non-admin users to login.
- `lib/screens/admin/admin_dashboard_screen.dart` owns the shell navigation and loads each admin module.
- `lib/services/admin/admin_services_init.dart` registers the permanent GetX services used across the admin panel.
- `lib/services/admin/admin_api_service.dart` adds Firebase ID tokens to backend requests.
- `lib/utils/network_config.dart` selects local, hosted, and production backend URLs using `--dart-define` values.

## Backend Dependencies

The admin panel expects the Firebase Functions backend in `../functions` to be available for server-side routes such as:

- `/api/admin/analytics`
- `/api/admin/awards`
- `/api/admin/logs`
- `/api/admin/server`
- `/api/admin/cron-jobs`
- `/api/admin/api-football`
- `/api/admin/users`
- `/api/admin/winners`
- `/api/admin/user-points`
- `/api/admin/master-data`
- `/api/admin/active-data`
- `/api/admin/predictions`
- `/api/predictions`

Some admin services also read or write Firestore collections directly, including `adminUsers`, `adminInvites`, `cronJobs`, `cronJobLogs`, usage/session collections, active season collections, awards, and video metadata.

Backend setup is documented further in `../functions/README.md`.

## Configuration

Environment-like values are passed with Flutter compile-time defines. The `.env` file is intentionally not bundled as an asset.

Common defines:

```bash
--dart-define=ENVIRONMENT=local
--dart-define=USE_HOSTED_SERVER=false
--dart-define=LOCALHOST_URL=http://127.0.0.1:5001/gospeed-hub/us-central1/api
--dart-define=LOCAL_IP_URL=http://192.168.1.108:5001/gospeed-hub/us-central1/api
--dart-define=BACKEND_URL=https://us-central1-gospeed-hub.cloudfunctions.net/api
```

Default backend behavior:

- Web in local mode uses `LOCALHOST_URL`; for the Firebase Functions emulator this should be `http://127.0.0.1:5001/gospeed-hub/us-central1/api`.
- Mobile in local mode uses `LOCAL_IP_URL`; for the Firebase Functions emulator this should include the project/function path, for example `http://192.168.1.108:5001/gospeed-hub/us-central1/api`.
- Hosted mode uses `BACKEND_URL`.
- Production fallback is `https://us-central1-gospeed-hub.cloudfunctions.net/api`.

## Running Locally

From this directory:

```bash
flutter pub get
flutter run -d chrome \
  --dart-define=ENVIRONMENT=local \
  --dart-define=USE_HOSTED_SERVER=false \
  --dart-define=LOCALHOST_URL=http://127.0.0.1:5001/gospeed-hub/us-central1/api
```

For a hosted backend:

```bash
flutter run -d chrome \
  --dart-define=ENVIRONMENT=production \
  --dart-define=USE_HOSTED_SERVER=true \
  --dart-define=BACKEND_URL=https://us-central1-gospeed-hub.cloudfunctions.net/api
```

Make sure Firebase configuration files are present and `lib/firebase_options.dart` points to the intended Firebase project.

## Admin Access Model

Admin access is enforced in two places:

- Firebase Auth provides the signed-in user and ID token.
- Firestore/admin backend checks validate that the user exists in `adminUsers`, is active, and has the required role/permissions for sensitive actions.

Registration is invite-based through admin invite records. Unauthorized Google accounts are signed out after the email check fails.

## Quality Checks

Useful local checks:

```bash
flutter analyze
flutter test
```
**Built with ❤️ using Flutter and Firebase**