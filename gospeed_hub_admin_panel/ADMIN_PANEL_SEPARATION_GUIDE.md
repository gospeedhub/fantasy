# Admin Panel Separation Guide

This guide provides step-by-step instructions to separate the admin panel into its own independent Flutter codebase while maintaining full functionality.

## Overview

After separation, you will have:
- **Main App**: User-facing fantasy league app (no admin code)
- **Admin Panel**: Standalone admin management app (no user code)
- **Shared**: Same Firebase project and backend API

---

## Step 1: Create New Flutter Project

### 1.1 Create the Admin Panel Project

```bash
# Navigate to parent directory
cd /Users/Mwaka/flutter/GILGAL/fantasy\ league/

# Create new Flutter project
flutter create admin_panel

# Navigate into the new project
cd admin_panel
```

### 1.2 Initialize Project Structure

```bash
# Create necessary directories
mkdir -p lib/screens/admin
mkdir -p lib/services/admin
mkdir -p lib/models/admin
mkdir -p lib/controllers/admin
mkdir -p lib/widgets/admin
mkdir -p lib/utils
mkdir -p lib/theme
mkdir -p lib/services
mkdir -p lib/models
mkdir -p lib/constants
```

---

## Step 2: Copy Shared Dependencies

These files are needed by admin code but don't depend on user-specific code:

### 2.1 Copy Utility Files

```bash
# From main app to admin panel
cp ../fantasy_league/lib/utils/network_config.dart lib/utils/
cp ../fantasy_league/lib/utils/responsive.dart lib/utils/
cp ../fantasy_league/lib/theme/theme.dart lib/theme/
cp ../fantasy_league/lib/services/toast_service.dart lib/services/
```

### 2.2 Copy Constants

```bash
# Copy firestore collections (you can simplify this to only admin collections)
cp ../fantasy_league/lib/constants/firestore_collections.dart lib/constants/
```

**Note**: You can simplify `firestore_collections.dart` to only include collections used by admin (see Step 3).

### 2.3 Copy Video-Related Files (for Videos Management Screen)

```bash
cp ../fantasy_league/lib/models/video_model.dart lib/models/
cp ../fantasy_league/lib/services/video_service.dart lib/services/
```

---

## Step 3: Copy Admin-Specific Code

### 3.1 Copy Admin Screens

```bash
# Copy entire admin screens directory
cp -r ../fantasy_league/lib/screens/admin lib/screens/
```

### 3.2 Copy Admin Services

```bash
# Copy entire admin services directory
cp -r ../fantasy_league/lib/services/admin lib/services/
```

### 3.3 Copy Admin Models

```bash
# Copy entire admin models directory
cp -r ../fantasy_league/lib/models/admin lib/models/
```

### 3.4 Copy Admin Controllers

```bash
# Copy entire admin controllers directory
cp -r ../fantasy_league/lib/controllers/admin lib/controllers/
```

### 3.5 Copy Admin Widgets

```bash
# Copy entire admin widgets directory
cp -r ../fantasy_league/lib/widgets/admin lib/widgets/
```

---

## Step 4: Update Dependencies (pubspec.yaml)

### 4.1 Copy Required Dependencies

Open `admin_panel/pubspec.yaml` and add these dependencies (copy from main app's `pubspec.yaml`):

```yaml
dependencies:
  flutter:
    sdk: flutter
  
  # Core dependencies
  get: ^4.7.2
  get_storage: ^2.1.1
  google_fonts: ^6.3.0
  
  # Firebase
  firebase_core: ^3.15.2
  firebase_auth: ^5.3.1
  firebase_database: ^11.1.4
  cloud_functions: ^5.3.1
  cloud_firestore: ^5.6.12
  firebase_storage: ^12.2.1
  firebase_analytics: ^11.3.3
  firebase_crashlytics: ^4.1.3
  
  # HTTP and networking
  http: ^1.1.0
  flutter_dotenv: ^5.1.0
  
  # UI components
  fl_chart: ^0.68.0
  intl: ^0.19.0
  
  # File handling (for video/image uploads)
  image_picker: ^1.0.7
  
  # Utilities
  device_info_plus: ^11.1.1
```

### 4.2 Install Dependencies

```bash
cd admin_panel
flutter pub get
```

---

## Step 5: Copy Configuration Files

### 5.1 Firebase Configuration - USE SAME WEB APP (Recommended)

**Important**: You should use the **SAME existing web app registration** from your Firebase project. Here's why:

- Both apps (main and admin) use the same Firebase project (`fantasy-league-b583f`)
- They share the same Firestore database, Authentication, Storage, etc.
- Using the same web app ID is simpler and works perfectly
- The app ID is mainly for analytics tracking - having separate IDs is optional

#### Option A: Use Same Web App (Recommended - Simplest)

```bash
# Just copy the firebase_options.dart file
cp ../fantasy_league/lib/firebase_options.dart lib/
```

This will use the existing web app ID: `1:513615214821:web:73572f0698187d5390bc0c`

**Benefits**:
- ✅ No need to register new app in Firebase Console
- ✅ Works immediately
- ✅ Same Firebase configuration
- ✅ Simpler setup

**Note**: Both apps will share analytics data (which is fine since they're part of the same system).

#### Option B: Register New Web App (Optional - For Separate Analytics)

If you want separate analytics tracking for admin vs user web apps:

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: `fantasy-league-b583f`
3. Click the gear icon → Project settings
4. Scroll to "Your apps" section
5. Click "Add app" → Select Web (</>) icon
6. Register name: "Fantasy League Admin Panel"
7. Copy the config
8. Run in admin_panel directory:
   ```bash
   flutterfire configure
   # Select: fantasy-league-b583f
   # Select: web (check it)
   # Select the NEW web app you just created
   ```

**When to use Option B**:
- You want separate analytics for admin vs user
- You want separate App Check configurations
- You prefer clear separation in Firebase Console

**Recommendation**: Use **Option A** (same web app) unless you specifically need separate analytics.

### 5.2 Copy Environment File

```bash
# Copy .env file
cp ../fantasy_league/.env .
```

### 5.3 Copy Web Configuration (if deploying to web)

```bash
# Copy web/index.html and modify
cp ../fantasy_league/web/index.html web/
```

### 5.4 Firebase Functions, Rules, and Indexes - NOT NEEDED ✅

**Important**: You do NOT need to copy these files to the admin panel:

- ❌ `functions/` directory - NOT needed
- ❌ `firestore.rules` - NOT needed
- ❌ `firestore.indexes.json` - NOT needed
- ❌ `firebase.json` (for Functions/Rules) - NOT needed

**Why?** Because these are deployed at the **Firebase PROJECT level**, not app level:

1. **Firebase Functions** (like `createAdminInvite`):
   - Deployed from main codebase: `firebase deploy --only functions`
   - Available to ALL apps in the same Firebase project
   - Admin panel automatically has access via the same Firebase project

2. **Firestore Security Rules**:
   - Deployed globally: `firebase deploy --only firestore:rules`
   - Apply to ALL apps connecting to the same Firebase project
   - Admin panel uses the same rules automatically

3. **Firestore Indexes**:
   - Deployed globally: `firebase deploy --only firestore:indexes`
   - Shared across ALL apps in the same Firebase project
   - Admin panel benefits from the same indexes

4. **firebase.json** (for Functions/Rules/Indexes):
   - Only needed in the codebase that DEPLOYS these resources
   - Admin panel doesn't deploy Functions/Rules - it's just a client app
   - Keep it in the main codebase for deployments

**Admin Panel Only Needs firebase.json for Hosting (Optional)**:

If you want to deploy admin panel to Firebase Hosting, create a minimal `firebase.json`:

```json
{
  "hosting": {
    "public": "build/web",
    "ignore": [
      "firebase.json",
      "**/.*",
      "**/node_modules/**"
    ],
    "rewrites": [
      {
        "source": "**",
        "destination": "/index.html"
      }
    ]
  }
}
```

**Summary**:
- ✅ Functions, Rules, Indexes: Keep in main codebase, deploy from there
- ✅ Admin panel: Just uses them automatically (same Firebase project)
- ✅ Admin panel firebase.json: Only needed if deploying to Firebase Hosting

---

## Step 6: Create Admin-Specific Main Entry Point

### 6.1 Create Minimal Main File

Create `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';
import 'theme/theme.dart';
import 'routes/app_router.dart';
import 'services/admin/admin_services_init.dart';
import 'config/app_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  try {
    await dotenv.load(fileName: ".env");
    print('[SUCCESS] Environment variables loaded');
  } catch (e) {
    print('[WARNING] Could not load .env file: $e');
  }

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('[SUCCESS] Firebase initialized');

    // Initialize Analytics and Crashlytics
    final analytics = FirebaseAnalytics.instance;
    await analytics.setAnalyticsCollectionEnabled(true);

    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    print('[ERROR] Error during Firebase initialization: $e');
  }

  // Initialize local storage
  try {
    await GetStorage.init();
    print('[SUCCESS] GetStorage initialized');
  } catch (e) {
    print('[ERROR] Error initializing GetStorage: $e');
  }

  // Initialize admin services
  initializeAdminServices();
  print('[SUCCESS] Admin services initialized');

  runApp(const AdminPanelApp());
}

class AdminPanelApp extends StatelessWidget {
  const AdminPanelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fantasy League Admin Panel',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      initialRoute: AppRoutes.adminLogin,
      getPages: AppRoutes.routes,
    );
  }
}
```

**Note**: You'll need to add `import 'dart:ui'` for `PlatformDispatcher` if needed.

---

## Step 7: Create Admin Routes

### 7.1 Create Router File

Create `lib/routes/app_router.dart`:

```dart
import 'package:get/get.dart';
import '../screens/admin/auth/admin_login_screen.dart';
import '../screens/admin/auth/admin_register_screen.dart';
import '../widgets/admin_wrapper.dart';
import '../screens/admin/admin_dashboard_screen.dart';

class AppRoutes {
  // Admin Routes
  static const adminLogin = '/admin/login';
  static const adminRegister = '/admin/register';
  static const adminDashboard = '/admin/dashboard';

  static final routes = [
    // Admin Routes
    GetPage(name: adminLogin, page: () => const AdminLoginScreen()),
    GetPage(name: adminRegister, page: () => const AdminRegisterScreen()),
    GetPage(name: adminDashboard, page: () => const AdminWrapper()),
  ];
}
```

### 7.2 Create Admin Wrapper

Create `lib/widgets/admin_wrapper.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/admin/admin_auth_service.dart';
import '../services/admin/admin_services_init.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../routes/app_router.dart';
import '../services/toast_service.dart';

/// Admin wrapper that checks if user is admin before showing admin dashboard
class AdminWrapper extends StatelessWidget {
  const AdminWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // Initialize all admin services
    initializeAdminServices();

    // Ensure AdminAuthService is available
    AdminAuthService adminAuthService;
    try {
      adminAuthService = Get.find<AdminAuthService>();
    } catch (e) {
      adminAuthService = Get.put(AdminAuthService(), permanent: true);
    }

    return Obx(() {
      if (adminAuthService.isLoading.value) {
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }

      if (adminAuthService.isAdmin.value) {
        return const AdminDashboardScreen();
      } else {
        // User is not admin, redirect to admin login
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed(AppRoutes.adminLogin);
          ToastService.showError('You do not have admin privileges. Please login as admin.');
        });
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      }
    });
  }
}
```

---

## Step 8: Fix Import Paths

After copying files, you'll need to update import paths. Run these commands to find and fix imports:

### 8.1 Find Files with Wrong Imports

```bash
# In admin_panel directory, check for import issues
grep -r "import.*\.\./\.\./\.\." lib/
```

### 8.2 Common Import Fixes

The admin code uses relative imports like `../../../`. After copying, the structure is flatter, so you'll need to update:

- `../../../utils/responsive.dart` → `../../utils/responsive.dart` or `package:admin_panel/utils/responsive.dart`
- `../../../theme/theme.dart` → `../../theme/theme.dart`
- `../../../services/toast_service.dart` → `../services/toast_service.dart`

**Better approach**: Use package imports instead of relative imports:

In admin panel files, change:
```dart
import '../../../utils/responsive.dart';
```

To:
```dart
import 'package:admin_panel/utils/responsive.dart';
```

### 8.3 Update Admin Screen Imports

You'll need to update all admin screens. Create a script or manually update:

```bash
# Example: Update responsive imports in all admin screens
find lib/screens/admin -name "*.dart" -exec sed -i '' 's|import.*utils/responsive\.dart|import "package:admin_panel/utils/responsive.dart"|g' {} \;
```

**Manual Approach (Recommended)**:
1. Open each admin screen file
2. Replace relative imports with package imports
3. Test compilation after each screen

---

## Step 9: Simplify Firestore Collections

Since admin panel doesn't need all collections, simplify `lib/constants/firestore_collections.dart`:

```dart
/// Firestore collection names for Admin Panel
class FirestoreCollections {
  // Admin collections
  static const String adminUsers = 'adminUsers';
  static const String adminActivityLogs = 'adminActivityLogs';
  static const String adminInvites = 'adminInvites';
  
  // User-related (for user management)
  static const String users = 'users';
  
  // System collections
  static const String awards = 'awards';
  static const String userAwards = 'userAwards';
  static const String systemConfig = 'systemConfig';
  static const String cronJobLogs = 'cronJobLogs';
  static const String serverMetrics = 'serverMetrics';
  static const String usageLogs = 'usageLogs';
  static const String apiUsage = 'apiUsage';
  
  // Video collections
  static const String tutorialVideos = 'tutorialVideos';
  static const String adVideos = 'adVideos';
  
  // Private constructor to prevent instantiation
  FirestoreCollections._();
}
```

---

## Step 10: Create App Config (if needed)

Create `lib/config/app_config.dart` (minimal version):

```dart
class AppConfig {
  static const String appName = 'Fantasy League Admin Panel';
  static const String firebaseProjectId = 'fantasy-league-b583f';
}
```

---

## Step 11: Test and Fix Issues

### 11.1 Try to Build

```bash
cd admin_panel
flutter analyze
flutter build web --release
```

### 11.2 Common Issues and Fixes

**Issue 1: Missing imports**
- Fix: Add package imports or copy missing files

**Issue 2: Wrong import paths**
- Fix: Update all relative imports to package imports

**Issue 3: Missing dependencies**
- Fix: Check `pubspec.yaml` and add missing packages

**Issue 4: Firebase not initialized**
- Fix: Ensure `firebase_options.dart` is correct

**Issue 5: Video model/service dependencies**
- Fix: If `video_service.dart` has dependencies, check and copy them or simplify

---

## Step 12: Remove Admin Code from Main App

**⚠️ IMPORTANT: Only do this after admin panel is working!**

### 12.1 Remove Admin Routes

Edit `lib/routes/app_router.dart` in main app:
- Remove admin route constants
- Remove admin route GetPages

### 12.2 Remove Admin Initialization

Edit `lib/main.dart`:
- Remove `initializeAdminServices()` call
- Remove admin service imports

### 12.3 Remove Admin Files (Optional - for clean separation)

```bash
# Backup first!
cd fantasy_league
cp -r lib/screens/admin ../admin_backup/
cp -r lib/services/admin ../admin_backup/
cp -r lib/models/admin ../admin_backup/
cp -r lib/controllers/admin ../admin_backup/
cp -r lib/widgets/admin ../admin_backup/

# Then remove (optional, you can keep them for reference)
rm -rf lib/screens/admin
rm -rf lib/services/admin
rm -rf lib/models/admin
rm -rf lib/controllers/admin
rm -rf lib/widgets/admin
```

---

## Step 13: Deploy Admin Panel

### 13.1 Build for Web

```bash
cd admin_panel
flutter build web --release
```

### 13.2 Deploy to Firebase Hosting (Recommended)

```bash
# Install Firebase CLI if not installed
npm install -g firebase-tools

# Login to Firebase
firebase login

# Initialize Firebase Hosting in admin_panel
firebase init hosting

# Select:
# - Use existing project: fantasy-league-b583f
# - Public directory: build/web
# - Single-page app: Yes
# - Set up automatic builds: No

# Deploy
firebase deploy --only hosting
```

### 13.3 Alternative: Deploy to Different Subdomain

You can deploy admin panel to:
- `admin.fantasy-league-b583f.web.app`
- `admin-panel.fantasy-league-b583f.web.app`
- Or custom domain: `admin.yourdomain.com`

Update `firebase.json`:
```json
{
  "hosting": {
    "site": "admin-panel",
    "public": "build/web",
    "ignore": [
      "firebase.json",
      "**/.*",
      "**/node_modules/**"
    ],
    "rewrites": [
      {
        "source": "**",
        "destination": "/index.html"
      }
    ]
  }
}
```

---

## Step 14: Update Main App (Remove Admin References)

After admin panel is deployed and working:

1. Remove admin routes from main app's router
2. Remove admin initialization from main app's main.dart
3. Build and test main app to ensure nothing broke
4. Deploy main app

---

## Verification Checklist

- [ ] Admin panel builds without errors
- [ ] Admin login works
- [ ] Admin dashboard loads
- [ ] All admin screens are accessible
- [ ] Admin services work (users, analytics, videos, etc.)
- [ ] Firebase authentication works
- [ ] Backend API calls work
- [ ] Admin panel deployed and accessible
- [ ] Main app still works (admin code removed)
- [ ] Main app builds smaller (without admin code)

---

## Benefits After Separation

1. **Smaller Main App**: ~30-40% smaller bundle size
2. **Faster Builds**: Less code to compile
3. **Independent Deployment**: Deploy admin and user apps separately
4. **Better Security**: Admin code not accessible to regular users
5. **Easier Maintenance**: Separate codebases are easier to manage
6. **Different Versions**: Can version admin and user apps independently

---

## Troubleshooting

### Issue: Admin services not found
**Solution**: Ensure `initializeAdminServices()` is called in `main.dart`

### Issue: Firebase errors
**Solution**: Check `firebase_options.dart` matches your Firebase project

### Issue: Import errors
**Solution**: Use package imports (`package:admin_panel/...`) instead of relative imports

### Issue: Missing models/services
**Solution**: Check what the admin code imports and copy those files too

### Issue: Backend API not working
**Solution**: Ensure `.env` file has correct `BACKEND_URL`

---

## Notes

- Keep both codebases in separate repositories or folders
- Share Firebase project and backend API
- Can share common utilities via a shared package (advanced)
- Admin panel can have different UI/theme than main app
- Consider creating a shared package for truly shared code (future improvement)

---

## Next Steps (Optional Improvements)

1. Create shared package for common utilities
2. Set up CI/CD for both apps
3. Create separate Firebase projects for staging/production
4. Add environment-specific configurations
5. Set up monitoring and analytics separately

