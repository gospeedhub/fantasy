# 🎯 Auto-Fill Invite Code Setup Guide

This guide will help you set up the auto-fill invite code feature so that when friends download your app after being invited, their invite code is automatically populated during signup.

## 🚀 What We've Implemented

### [SUCCESS] **Deep Link Service** (`lib/services/deep_link_service.dart`)
- Handles incoming invite links
- Stores invite codes for later use
- Manages app store redirection

### [SUCCESS] **Auto-Fill Registration** (`lib/screens/auth/register_screen.dart`)
- Automatically checks for pending invite codes
- Pre-fills the referral code field
- Shows user notification when code is found

### [SUCCESS] **Web Landing Page** (`web/invite.html`)
- Beautiful invite link landing page
- Platform detection (Android/iOS)
- App store redirection
- Custom scheme handling

### [SUCCESS] **Enhanced Sharing** (`lib/screens/home/home_screen.dart`)
- Includes app store links
- Better user experience
- Clear instructions

## 🔧 Setup Instructions

### **Step 1: Update App Store URLs**

**File:** `lib/services/deep_link_service.dart`

Update these URLs with your actual app store URLs:

```dart
// App store URLs - Update these with your actual app store URLs
static const String _androidPlayStoreUrl = 'https://play.google.com/store/apps/details?id=YOUR_ACTUAL_PACKAGE_NAME';
static const String _iosAppStoreUrl = 'https://apps.apple.com/app/YOUR_ACTUAL_APP_ID';
```

**Example:**
```dart
static const String _androidPlayStoreUrl = 'https://play.google.com/store/apps/details?id=com.yourcompany.fantasyleague';
static const String _iosAppStoreUrl = 'https://apps.apple.com/app/fantasy-league/id1234567890';
```

### **Step 2: Host the Web Landing Page**

**File:** `web/invite.html`

1. **Upload to your web server** (e.g., Firebase Hosting, Netlify, GitHub Pages)
2. **Update the domain** in the deep link service

**File:** `lib/services/deep_link_service.dart`

```dart
/// Generate an invite link that redirects to app store if app not installed
String generateInviteLink(String referrerId) {
  // Update this URL to point to your hosted web landing page
  final baseUrl = 'https://yourdomain.com/invite.html';
  return '$baseUrl?ref=$referrerId';
}
```

**Example:**
```dart
final baseUrl = 'https://fantasyleague.com/invite.html';
// or
final baseUrl = 'https://yourproject.web.app/invite.html';
```

### **Step 3: Update Home Screen App Store URLs**

**File:** `lib/screens/home/home_screen.dart`

Update these URLs in the share functionality:

```dart
const String androidPlayStoreUrl = 'https://play.google.com/store/apps/details?id=YOUR_ACTUAL_PACKAGE_NAME';
const String iosAppStoreUrl = 'https://apps.apple.com/app/YOUR_ACTUAL_APP_ID';
```

## 🧪 How It Works

### **1. User Shares Invite**
```dart
// In your app
final deepLinkService = Get.find<DeepLinkService>();
final inviteLink = deepLinkService.generateInviteLink(userId);
Share.share('Join me on Fantasy League!\n$inviteLink');
```

### **2. Friend Clicks Link**
- **Web browser**: Opens landing page
- **Mobile device**: Tries to open app first, then landing page

### **3. Landing Page Actions**
- **Shows invite code**
- **Detects platform** (Android/iOS)
- **Tries to open app** (if installed)
- **Redirects to app store** (if not installed)

### **4. App Store Redirection**
- **Android**: Google Play Store
- **iOS**: App Store
- **Web**: Shows both options

### **5. Auto-Fill When App Opens**
- **Invite code is stored** from the link
- **Registration screen checks** for pending codes
- **Field is auto-populated** with the invite code
- **User gets notified** that the code was found

## 📱 Testing the Auto-Fill Feature

### **Test 1: Custom Scheme Links**
```
fantasyleague://invite?ref=TEST123&code=INVITE456
```
- **If app installed**: Opens the app with invite code stored
- **If app not installed**: Does nothing (expected behavior)

### **Test 2: Web Landing Page Links**
```
https://yourdomain.com/invite.html?ref=TEST123&code=INVITE456
```
- **Always works**: Shows the landing page
- **Platform detection**: Shows appropriate download button
- **App store redirection**: Redirects to Play Store/App Store

### **Test 3: Auto-Fill During Signup**
1. **Click invite link** from web landing page
2. **Download and install** the app
3. **Open the app** - invite code should be stored
4. **Go to registration** - invite code should be auto-filled
5. **Verify notification** appears

## 🌐 Hosting Options

### **Option 1: Firebase Hosting (Recommended)**
```bash
# Install Firebase CLI
npm install -g firebase-tools

# Login to Firebase
firebase login

# Initialize hosting
firebase init hosting

# Deploy
firebase deploy
```

### **Option 2: GitHub Pages**
1. Create a new repository
2. Upload `invite.html`
3. Enable GitHub Pages in settings

### **Option 3: Netlify**
1. Drag and drop `invite.html`
2. Get your URL automatically

## 🔍 Troubleshooting

### **Problem: Auto-fill not working**
**Solution:** 
1. Check that deep link service is initialized in `main.dart`
2. Verify invite links contain the correct parameters
3. Check console logs for error messages

### **Problem: Links not working**
**Solution:** 
1. Check that your web landing page is accessible
2. Verify app store URLs are correct
3. Test on different devices and platforms

### **Problem: Deep links not working**
**Solution:** 
1. Ensure your Android manifest and iOS Info.plist are properly configured
2. Check Firebase project setup
3. Verify domain configuration

## 📋 Complete Configuration Checklist

- [ ] Update Android Play Store URL in `deep_link_service.dart`
- [ ] Update iOS App Store URL in `deep_link_service.dart`
- [ ] Update Android Play Store URL in `home_screen.dart`
- [ ] Update iOS App Store URL in `home_screen.dart`
- [ ] Host `invite.html` on your web server
- [ ] Update web landing page URL in `deep_link_service.dart`
- [ ] Test custom scheme links on mobile devices
- [ ] Test web landing page links in browsers
- [ ] Verify app store redirection works
- [ ] Test auto-fill functionality during signup

## 🎯 Expected Results

After setup, when someone clicks an invite link:

1. **If app installed**: Opens directly with invite code stored
2. **If app not installed**: 
   - Shows beautiful landing page
   - Displays invite code
   - Redirects to appropriate app store
   - User can download and install app
3. **When app opens**: 
   - Invite code is automatically stored
   - Registration screen pre-fills the code
   - User gets notification about the auto-filled code

## 🚀 Next Steps

1. **Update all URLs** with your actual app store information
2. **Host the web landing page** on your preferred platform
3. **Test thoroughly** on different devices and platforms
4. **Share invite links** with friends to test the complete flow
5. **Verify auto-fill** works during signup

---

**Need Help?** Check the logs for error messages and ensure all URLs are accessible from the internet.
