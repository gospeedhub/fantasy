# Environment Variables Implementation

## 🎯 **Overview**

This document outlines the comprehensive implementation to remove hardcoded URLs and use environment variables throughout the codebase. The system now supports dynamic URL configuration based on environment variables, allowing seamless switching between local development and production environments.

---

## [REFRESHING] **Changes Made**

### **1. Frontend Network Configuration (`lib/utils/network_config.dart`)**

#### **Updated NetworkConfig Class**
- **Removed hardcoded URLs**: Eliminated `http://192.168.1.186:5000` hardcoding
- **Added dynamic URL methods**:
  ```dart
  // Get base URL for image endpoints
  static String get imageBaseUrl => backendUrl;
  
  // Get API endpoint for mock images
  static String get mockImagesApiUrl => '$backendUrl/api/mock/images';
  
  // Get static files endpoint
  static String get staticFilesUrl => '$backendUrl/static';
  ```

#### **Environment Variable Support**
- **`LOCALHOST_URL`**: For web/desktop development (default: `http://localhost:5000`)
- **`LOCAL_IP_URL`**: For mobile development (default: `http://192.168.1.186:5000`)
- **`BACKEND_URL`**: For hosted/production backend
- **`USE_HOSTED_SERVER`**: Boolean flag to switch between local and hosted servers

### **2. Backend Configuration (`backend/config/app_config.js`)**

#### **New AppConfig Class**
- **Centralized configuration management**
- **Environment variable validation**
- **URL generation utilities**
- **CORS and rate limiting configuration**

#### **Key Methods**
```javascript
// URL generation
getBaseUrl()           // Base application URL
getApiBaseUrl()        // API base URL
getMockApiBaseUrl()    // Mock API base URL
getMockImagesApiUrl()  // Mock images API URL
getStaticFilesUrl()    // Static files URL

// Image URL conversion
convertToFullImageUrl(imageUrl)  // Convert relative to full URLs

// Configuration
getCorsConfig()        // CORS configuration
getRateLimitConfig()    // Rate limiting configuration
```

### **3. Updated Models**

#### **PremierLeaguePlayer Model (`lib/models/premier_league_player_model.dart`)**
- **Added NetworkConfig import**
- **Updated `fullPhotoUrl` and `fullImageUrl` methods**:
  ```dart
  String get fullPhotoUrl {
    if (photoUrl?.startsWith('http') == true) return photoUrl!;
    if (photoUrl?.startsWith('images/') == true) {
      final parts = photoUrl!.split('/');
      if (parts.length >= 3) {
        final type = parts[1];
        final filename = parts[2];
        return '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      }
      return '${NetworkConfig.staticFilesUrl}/$photoUrl';
    }
    if (photoUrl?.startsWith('/static/') == true) {
      return '${NetworkConfig.imageBaseUrl}$photoUrl';
    }
    return photoUrl ?? '';
  }
  ```

#### **PremierLeagueTeam Model (`lib/models/premier_league_team_model.dart`)**
- **Added NetworkConfig import**
- **Updated `fullLogoUrl` and `fullCrestUrl` methods** with same pattern

#### **PlayerCard Widget (`lib/widgets/player_card.dart`)**
- **Added NetworkConfig import**
- **Updated `_getFullPhotoUrl` method** to use NetworkConfig

### **4. Backend Services**

#### **ScoringEngineService (`backend/services/ScoringEngineService.js`)**
- **Added AppConfig import**
- **Simplified `convertToFullPhotoUrl` method**:
  ```javascript
  convertToFullPhotoUrl(photoUrl) {
    return appConfig.convertToFullImageUrl(photoUrl);
  }
  ```

#### **Backend Index (`backend/index.js`)**
- **Added AppConfig import**
- **Updated CORS configuration**: `app.use(cors(appConfig.getCorsConfig()))`
- **Updated server startup**: Uses `appConfig.port`
- **Added configuration logging**: `appConfig.logConfiguration()`

---

## 🔧 **Environment Variables**

### **Frontend (.env)**
```env
# Local development URLs
LOCALHOST_URL=http://localhost:5000
LOCAL_IP_URL=http://192.168.1.186:5000

# Hosted backend URL
BACKEND_URL=https://your-hosted-backend.com

# Server preference (true = hosted, false = local)
USE_HOSTED_SERVER=false
```

### **Backend (.env)**
```env
# Server Configuration
PORT=5000
NODE_ENV=development

# App Configuration
APP_BASE_URL=http://192.168.1.186:5000

# Firebase Configuration
FIREBASE_PROJECT_ID=your-firebase-project-id
GOOGLE_APPLICATION_CREDENTIALS=path/to/serviceAccountKey.json

# Premier League API Configuration
PREMIER_LEAGUE_API_KEY=your-api-key-here
PREMIER_LEAGUE_API_BASE_URL=https://api.football-data.org/v4

# Security Configuration
JWT_SECRET=your-jwt-secret-key
RATE_LIMIT_WINDOW_MS=900000
RATE_LIMIT_MAX_REQUESTS=100

# CORS Configuration
ALLOWED_ORIGINS=http://localhost:3000,http://192.168.1.186:3000
```

---

## 🚀 **Usage Examples**

### **1. Switching Between Environments**

#### **Local Development**
```env
# Frontend .env
USE_HOSTED_SERVER=false
LOCAL_IP_URL=http://192.168.1.186:5000

# Backend .env
APP_BASE_URL=http://192.168.1.186:5000
NODE_ENV=development
```

#### **Production**
```env
# Frontend .env
USE_HOSTED_SERVER=true
BACKEND_URL=https://your-production-backend.com

# Backend .env
APP_BASE_URL=https://your-production-backend.com
NODE_ENV=production
```

### **2. URL Generation Examples**

#### **Frontend (Dart)**
```dart
// Get base URL
String baseUrl = NetworkConfig.backendUrl;

// Get image URLs
String playerImage = NetworkConfig.mockImagesApiUrl + '/players/1000.png';
String teamLogo = NetworkConfig.mockImagesApiUrl + '/badges/1_ARS.png';
String staticFile = NetworkConfig.staticFilesUrl + '/images/background.jpg';
```

#### **Backend (JavaScript)**
```javascript
// Get base URL
const baseUrl = appConfig.getBaseUrl();

// Convert image URLs
const playerImage = appConfig.convertToFullImageUrl('images/players/1000.png');
const teamLogo = appConfig.convertToFullImageUrl('images/badges/1_ARS.png');
```

---

## [STATUS] **URL Conversion Examples**

### **Input → Output Mapping**
| Input | Output |
|-------|--------|
| `"images/players/1000.png"` | `"${baseUrl}/api/mock/images/players/1000.png"` |
| `"images/badges/1_ARS.png"` | `"${baseUrl}/api/mock/images/badges/1_ARS.png"` |
| `"http://example.com/image.jpg"` | `"http://example.com/image.jpg"` (unchanged) |
| `"/static/images/player.jpg"` | `"${baseUrl}/static/images/player.jpg"` |

### **Environment-Specific Examples**

#### **Local Development**
- **Base URL**: `http://192.168.1.186:5000`
- **Player Image**: `http://192.168.1.186:5000/api/mock/images/players/1000.png`
- **Team Logo**: `http://192.168.1.186:5000/api/mock/images/badges/1_ARS.png`

#### **Production**
- **Base URL**: `https://your-production-backend.com`
- **Player Image**: `https://your-production-backend.com/api/mock/images/players/1000.png`
- **Team Logo**: `https://your-production-backend.com/api/mock/images/badges/1_ARS.png`

---

## [SUCCESS] **Benefits**

### **1. Flexibility**
- **Environment Switching**: Easy switching between local and production
- **Dynamic Configuration**: URLs adapt to environment variables
- **No Code Changes**: Environment switching requires only .env changes

### **2. Maintainability**
- **Centralized Configuration**: Single source of truth for URLs
- **Consistent Patterns**: Uniform URL generation across codebase
- **Easy Updates**: URL changes only require environment variable updates

### **3. Security**
- **No Hardcoded URLs**: Eliminates security risks from hardcoded URLs
- **Environment Isolation**: Production and development environments are properly separated
- **Configurable CORS**: Dynamic CORS configuration based on environment

### **4. Developer Experience**
- **Clear Configuration**: Easy to understand and modify
- **Validation**: Environment variable validation with helpful warnings
- **Logging**: Configuration logging for debugging

---

## 🔍 **Testing Checklist**

### **1. Environment Switching**
- [ ] Local development works with `USE_HOSTED_SERVER=false`
- [ ] Production mode works with `USE_HOSTED_SERVER=true`
- [ ] URLs change correctly between environments
- [ ] No hardcoded URLs remain in codebase

### **2. Image Loading**
- [ ] Player images load correctly in all environments
- [ ] Team logos load correctly in all environments
- [ ] Static files load correctly in all environments
- [ ] Fallback behavior works when images fail to load

### **3. API Endpoints**
- [ ] All API endpoints work with new configuration
- [ ] CORS configuration works correctly
- [ ] Rate limiting configuration works correctly
- [ ] Environment-specific settings are applied

### **4. Configuration Validation**
- [ ] Missing environment variables show warnings
- [ ] Configuration logging shows correct information
- [ ] Default values work when environment variables are missing

---

## 🚀 **Deployment Notes**

### **1. Environment Setup**
- **Copy `.env.example`** to `.env` in both frontend and backend
- **Update environment variables** for your specific environment
- **Test configuration** before deployment

### **2. Production Deployment**
- **Set `NODE_ENV=production`** in backend
- **Set `USE_HOSTED_SERVER=true`** in frontend
- **Update `APP_BASE_URL`** to production URL
- **Configure CORS** with production domains

### **3. Development Setup**
- **Set `NODE_ENV=development`** in backend
- **Set `USE_HOSTED_SERVER=false`** in frontend
- **Update `LOCAL_IP_URL`** to your local IP address
- **Ensure local network access** for mobile testing

The codebase now fully supports environment variable configuration, eliminating all hardcoded URLs and providing flexible deployment options!
