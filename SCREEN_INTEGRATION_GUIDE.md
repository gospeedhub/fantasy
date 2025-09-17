# Screen Integration Guide: API-Football Integration

## 🎯 **Overview**

This guide explains how the API-Football integration has been implemented across the key screens in your Fantasy League application. The integration maintains backward compatibility while adding real data capabilities.

## 📱 **Updated Screens**

### **1. Premier League Teams Screen**
**File:** `lib/screens/premier_league/premier_league_teams_screen.dart`

**Changes Made:**
- [SUCCESS] Updated to use `EnhancedPremierLeagueService`
- [SUCCESS] Added data source configuration initialization
- [SUCCESS] Added data source indicator in app bar
- [SUCCESS] Added toggle button for switching data sources
- [SUCCESS] Added success/error notifications with data source info

**Key Features:**
- **Data Source Indicator**: Shows current data source (API-Football/Mock Data)
- **Toggle Button**: Allows switching between real and mock data
- **Fallback Handling**: Automatically falls back to mock data if API fails
- **User Feedback**: Shows which data source was used to load teams

### **2. Team Details Screen**
**File:** `lib/screens/premier_league/team_details_screen.dart`

**Changes Made:**
- [SUCCESS] Updated to use `EnhancedPremierLeagueService`
- [SUCCESS] Added data source configuration initialization
- [SUCCESS] Enhanced error handling with data source info
- [SUCCESS] Added success notifications showing data source

**Key Features:**
- **Team Statistics**: Real team stats from API-Football
- **Player Lists**: Real players from API-Football
- **Fallback Support**: Falls back to mock data if API unavailable
- **Data Source Logging**: Shows which source provided the data

### **3. Player Details Screen**
**File:** `lib/screens/premier_league/player_details_screen.dart`

**Changes Made:**
- [SUCCESS] Updated to use `EnhancedPremierLeagueService`
- [SUCCESS] Added data source configuration initialization
- [SUCCESS] Enhanced player statistics loading
- [SUCCESS] Added data source notifications

**Key Features:**
- **Detailed Player Stats**: Real statistics from API-Football
- **Player Information**: Real player data (age, nationality, etc.)
- **Performance Metrics**: Real performance data
- **Fallback Support**: Uses mock data if API unavailable

### **4. Team Builder Screen**
**File:** `lib/screens/fantasy_team/team_builder_screen.dart`

**Changes Made:**
- [SUCCESS] Updated to use `EnhancedPremierLeagueService`
- [SUCCESS] Added data source configuration initialization
- [SUCCESS] Enhanced player loading with data source info
- [SUCCESS] Added success notifications

**Key Features:**
- **All Players**: Real players from API-Football
- **Team-Specific Players**: Real players for selected team
- **Formations & Coaches**: Still uses mock data (as intended)
- **Data Source Feedback**: Shows which source provided players

### **5. Data Source Settings Screen**
**File:** `lib/screens/settings/data_source_settings_screen.dart`

**New Screen Created:**
- [SUCCESS] Complete API-Football key management
- [SUCCESS] Data source toggle functionality
- [SUCCESS] Configuration status display
- [SUCCESS] User-friendly setup instructions

**Key Features:**
- **API Key Management**: Save, clear, and validate API keys
- **Data Source Toggle**: Switch between real and mock data
- **Status Display**: Shows current configuration
- **Setup Instructions**: Guides users through API key setup

## 🔧 **New Services Created**

### **1. Enhanced Premier League Service**
**File:** `lib/services/enhanced_premier_league_service.dart`

**Purpose:** Unified service that can switch between API-Football and mock data

**Key Methods:**
```dart
// Initialize with configuration
static void initialize({bool useRealData = false, String? apiFootballKey});

// Get teams (with fallback)
Future<List<PremierLeagueTeam>> getAllTeams();

// Get players (with fallback)
Future<List<PremierLeaguePlayer>> getAllPlayers();

// Get team players (with fallback)
Future<List<PremierLeaguePlayer>> getTeamPlayers(String teamId);

// Get player details (with fallback)
Future<PremierLeaguePlayer> getPlayerDetails(String playerId);

// Get team statistics (with fallback)
Future<Map<String, dynamic>> getTeamStats(String teamId);
```

**Fallback Strategy:**
1. Try API-Football if `useRealData = true`
2. Fall back to mock data if API fails
3. Always use mock data if `useRealData = false`

### **2. Data Source Configuration Service**
**File:** `lib/services/data_source_config_service.dart`

**Purpose:** Manages data source configuration and persistence

**Key Methods:**
```dart
// Initialize service
static Future<void> initialize();

// Get current status
static bool get useRealData;
static String? get apiFootballKey;

// Set API key
static Future<void> setApiFootballKey(String key);

// Toggle data source
static Future<void> toggleDataSource();

// Get configuration info
static Map<String, dynamic> getDataSourceInfo();
```

## 🎮 **How It Works**

### **Data Flow:**
```
User Action → Screen → EnhancedPremierLeagueService → DataSourceConfigService
                                                      ↓
                                              Check Configuration
                                                      ↓
                                              API-Football (if enabled)
                                                      ↓
                                              Mock Data (fallback)
```

### **Configuration Flow:**
```
App Start → DataSourceConfigService.initialize() → Load saved preferences
                                                      ↓
                                              EnhancedPremierLeagueService.initialize()
                                                      ↓
                                              Set data source and API key
```

## [REFRESHING] **Toggle Functionality**

### **How to Toggle Data Sources:**

1. **From Premier League Teams Screen:**
   - Tap the cloud icon in the app bar
   - System checks if API key is configured
   - If configured: toggles between real/mock data
   - If not configured: shows setup prompt

2. **From Data Source Settings Screen:**
   - Navigate to Settings → Data Source Settings
   - Configure API key if needed
   - Use toggle switch to change data source
   - See real-time status updates

### **Toggle Behavior:**
- **Real Data → Mock Data**: Immediate switch, no API calls
- **Mock Data → Real Data**: Requires valid API key
- **No API Key**: Shows setup instructions
- **API Failure**: Automatically falls back to mock data

## [STATUS] **Data Source Indicators**

### **Visual Indicators:**
- **Green Badge**: "API-Football" (real data)
- **Orange Badge**: "Mock Data" (development data)
- **Cloud Icon**: Shows current data source
- **Notifications**: Confirm data source used

### **Status Information:**
- **Data Source**: Current source (API-Football/Mock Data)
- **API Key Status**: Configured/Not Configured
- **Can Use Real Data**: Yes/No
- **Last Update**: When data was loaded

## 🚀 **Setup Instructions**

### **For Users:**

1. **Get API-Football Key:**
   - Visit https://rapidapi.com/api-sports/api/api-football
   - Sign up for free account
   - Subscribe to free plan (100 requests/day)
   - Copy API key from dashboard

2. **Configure in App:**
   - Go to Settings → Data Source Settings
   - Paste API key and save
   - Toggle to "Use Real Data"
   - Enjoy real football data!

### **For Developers:**

1. **Add Dependencies:**
   ```yaml
   dependencies:
     shared_preferences: ^2.2.2
     http: ^1.1.0
   ```

2. **Initialize Services:**
   ```dart
   // In main.dart or app initialization
   await DataSourceConfigService.initialize();
   ```

3. **Use Enhanced Service:**
   ```dart
   final service = EnhancedPremierLeagueService();
   final teams = await service.getAllTeams();
   ```

## 🔧 **Configuration Options**

### **Environment Variables:**
```env
# Optional: Set default API key
API_FOOTBALL_KEY=your-key-here

# Optional: Set default data source
USE_REAL_DATA=true
```

### **Runtime Configuration:**
```dart
// Set API key
await DataSourceConfigService.setApiFootballKey('your-key');

// Toggle data source
await DataSourceConfigService.toggleDataSource();

// Get current status
final info = DataSourceConfigService.getDataSourceInfo();
```

## 🎯 **Benefits**

### **For Users:**
- [SUCCESS] **Real Data**: Actual football statistics and information
- [SUCCESS] **Offline Support**: Works with cached/mock data
- [SUCCESS] **Easy Toggle**: Switch between data sources easily
- [SUCCESS] **No Breaking Changes**: Existing functionality preserved

### **For Developers:**
- [SUCCESS] **Backward Compatible**: All existing code works unchanged
- [SUCCESS] **Fallback Support**: Automatic fallback to mock data
- [SUCCESS] **Easy Testing**: Can test with mock data easily
- [SUCCESS] **Flexible Configuration**: Runtime data source switching

## 🚨 **Important Notes**

### **API Limits:**
- **Free Plan**: 100 requests/day
- **Rate Limiting**: Built into the service
- **Fallback**: Automatic fallback to mock data

### **Data Quality:**
- **Real Data**: Professional-grade, up-to-date
- **Mock Data**: Consistent, reliable for testing
- **Hybrid Approach**: Best of both worlds

### **Performance:**
- **Real Data**: Network dependent, slower
- **Mock Data**: Instant, local
- **Caching**: Consider implementing for better performance

## 🔍 **Testing**

### **Test Scenarios:**

1. **Mock Data Mode:**
   - All screens work with mock data
   - No API calls made
   - Fast loading times

2. **Real Data Mode (with API key):**
   - All screens use real data
   - API calls made to API-Football
   - Fallback to mock data on failure

3. **Real Data Mode (without API key):**
   - Shows setup prompt
   - Falls back to mock data
   - User can configure API key

4. **Toggle Functionality:**
   - Switch between modes
   - Data reloads with new source
   - Status updates correctly

## 🎉 **Summary**

The API-Football integration provides:

- [SUCCESS] **Real Football Data**: Professional-grade data from API-Football
- [SUCCESS] **Backward Compatibility**: All existing features work unchanged
- [SUCCESS] **Easy Toggle**: Switch between real and mock data
- [SUCCESS] **Fallback Support**: Automatic fallback to mock data
- [SUCCESS] **User-Friendly**: Simple setup and configuration
- [SUCCESS] **Developer-Friendly**: Easy to test and maintain

The integration maintains the existing user experience while adding powerful real data capabilities. Users can choose between real data for production use or mock data for development and testing.
