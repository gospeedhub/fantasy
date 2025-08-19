# Fantasy League - Fullstack Project

Welcome to the **Fantasy League** project! This repository now contains both:

1. **Flutter Front-End** – Mobile app located at the repository root (default).  
2. **Node.js / Express Back-End** – Located in `backend/`.

---

## 📱 Flutter Front-End

### Prerequisites
- Flutter SDK 3.10+  
- Android Studio / Xcode / VS Code with Flutter extensions  
- Firebase project configured (see `lib/firebase_options.dart`)

### Running the App
```bash
flutter pub get
flutter run          # choose your device/emulator
```

Authentication is powered by **Firebase Auth** (email/password & Google). See `PROJECT_PROGRESS.md` for the complete implementation details.

---

## 📖 App Features & Navigation (Flutter)

### Core Screens
- **Splash** (`/`) → auto-navigates to Onboarding after 3s.
- **Onboarding** (`/onboarding`) → leads to Auth flow.
- **Auth Wrapper** (`/auth`) → decides between Login and Home based on auth state.
- **Login** (`/login`) → email/password and Google sign-in.
- **Register** (`/register`) → account creation.
- **Home** (`/home`) → dashboard, greeting, cards, fixtures, and actions.
- **Profile** (`/profile`) → account info, edit display name, about, logout.
- **Player Search** (`/player-search`) → filter/search players and add to team.
- **Fantasy Team Builder** (`/fantasy-team-builder`) → compose and preview your team.

### Bottom Navigation
A unified bottom bar, provided by `lib/widgets/main_bottom_nav.dart`, is used across main screens for consistent navigation without restarting the app:
- Tabs: Home, Players, Team, Profile
- Implementation uses `Get.offNamed(AppRoutes.*)` to swap tabs in-place.
- Adopted in: `HomeScreen` (index 0), `PlayerSearchScreen` (index 1), `FantasyTeamBuilderScreen` (index 2), `ProfileScreen` (index 3).

### Authentication & Reactivity
- `AuthService` (`lib/services/auth_service.dart`) binds to `FirebaseAuth.userChanges()` for reactive updates (e.g., display name changes) across the app.
- `refreshCurrentUser()` reloads profile and notifies listeners; used after editing display name and exposed for pull-to-refresh.

### Forgot Password Flow
- Screen: `lib/screens/auth/forgot_password_screen.dart`
- Action: Enter email → Send reset link → Snackbar feedback → Auto-return to Login on success.
- Service: `sendPasswordResetEmail(email)` toggles a loading state and returns a boolean result.
- Note: Ensure Firebase Auth password reset Action URL is configured in Firebase Console.

### Player Search
- Screen: `lib/screens/fantasy/player_search_screen.dart`
- UI: Price and position chips, search field, player cards with View statistics and Add to team CTA.
- Demo data included in-screen via `PlayerModel`; ready for integration with backend.

### Input & Theming
- Inputs use normal casing; body font switched to Inter for legibility.
- BebasNeue reserved for headlines to keep a bold sports aesthetic.

### Routes (`lib/routes/app_router.dart`)
```
/
/onboarding
/auth
/login
/register
/forgot-password
/home
/profile
/player-search
/fantasy-team-builder
```

### Developer Tips
- Use `AppRoutes` constants instead of string literals when navigating.
- Prefer `Get.offNamed` for tab switches (keeps auth flow intact). Use `Get.toNamed` to push a screen onto the stack.
- After profile edits, call `AuthService.refreshCurrentUser()` if you need an immediate refresh.

---

## 🧰 Fantasy Team Enhancements (Budget, Preview, Persistence)

### What’s new
- Budget bar on builder and preview screens showing used and remaining budget.
- Players are removed from the search list immediately after adding; the Add button disables and shows Added.
- Team Preview redesigned: grouped by position with clearer styling and remove actions.
- Team is saved locally and restored across app launches.

### Technical notes
- Storage: `get_storage` added to dependencies for lightweight local persistence.
- Controller: `TeamController` now:
  - Computes `usedBudgetMillions`, `remainingBudgetMillions`, and `usedBudgetPercent`.
  - Persists selected players to storage on every change and restores on startup.
  - Exposes `totalBudgetMillions` constant to calibrate the cap.
- Model: `PlayerModel` now has `toJson`/`fromJson` used by persistence.
- UI:
  - `FantasyTeamBuilderScreen`: adds `_BudgetBar`, filters out already-added players, and shows price chips and snackbars on add.
  - `TeamPreviewScreen`: adds `_BudgetHeader`, position sections, and a clear team action.

### Files touched
- `lib/controllers/team_controller.dart`
- `lib/models/player_model.dart`
- `lib/screens/fantasy/fantasy_team_builder_screen.dart`
- `lib/screens/fantasy/team_preview_screen.dart`
- `lib/main.dart` (init storage and controller)
- `pubspec.yaml` (adds `get_storage`)

---

## 🌐 Express Back-End

### 1. Structure
```
backend/
 ├─ index.js          # server entry point
 ├─ package.json      # dependencies & scripts
 └─ .env              # environment variables (optional)
```

### 2. Prerequisites
- Node.js ≥ 18

### 3. Installation
From the project root:
```bash
# Install server dependencies
cd backend
npm install
```

### 4. Running
```bash
# Development with hot-reload
npm run dev

# Production
npm start
```
The server defaults to **PORT 5000** (or the value set in `.env`).

### 5. API Endpoints
| Method | Endpoint    | Description                 |
| ------ | ----------- | --------------------------- |
| GET    | `/`         | Returns server status JSON  |
| GET    | `/health`   | Simple health-check (`OK`)   |

Feel free to add more routes/controllers under `backend/` as your app grows.

### 6. Environment Variables (`.env`)
```
PORT=5000
# Add other secrets here
```

---

## 🛠️ Contributing
1. Fork / clone the repo
2. Create a feature branch
3. Commit your changes
4. Open a pull request ✨

---

## License
This project is licensed under the MIT License.
