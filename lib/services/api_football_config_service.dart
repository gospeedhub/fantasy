// Note: This service uses in-memory storage instead of SharedPreferences
// to avoid dependency conflicts. You can replace with SharedPreferences later if needed.

/// Service to manage API-Football configuration specifically
/// Separate from firestore connection to avoid conflicts
class ApiFootballConfigService {
  // Note: These constants are kept for future SharedPreferences integration
  // static const String _useRealDataKey = 'api_football_use_real_data';
  // static const String _apiFootballKeyKey = 'api_football_key';
  // static const String _lastSyncKey = 'api_football_last_sync';
  
  static bool _useRealData = false;
  static String? _apiFootballKey;
  static DateTime? _lastSync;
  
  /// Initialize the API-Football configuration service
  static Future<void> initialize() async {
    try {
      // Using in-memory storage for now to avoid dependency conflicts
      // You can replace with SharedPreferences later if needed
      _useRealData = false; // Default to mock data (disable API Football)
      _apiFootballKey = null; // No key needed (backend handles it)
      _lastSync = null;
      
      print('[REFRESHING] ApiFootballConfigService: Initialized with useRealData=$_useRealData');
      if (_apiFootballKey != null && _apiFootballKey!.isNotEmpty) {
        print('[SUCCESS] ApiFootballConfigService: API-Football key configured');
      } else {
        print('[WARNING] ApiFootballConfigService: API-Football key not configured');
      }
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to initialize: $e');
    }
  }
  
  /// Get current API-Football data source status
  static bool get useRealData => _useRealData;
  
  /// Get API-Football key
  static String? get apiFootballKey => _apiFootballKey;
  
  /// Get last sync time
  static DateTime? get lastSync => _lastSync;
  
  /// Set API-Football key
  static Future<void> setApiFootballKey(String key) async {
    try {
      // Using in-memory storage for now
      _apiFootballKey = key;
      print('[SUCCESS] ApiFootballConfigService: API-Football key updated');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to set API-Football key: $e');
    }
  }
  
  /// Toggle API-Football data source
  static Future<void> toggleDataSource() async {
    try {
      // Using in-memory storage for now
      _useRealData = !_useRealData;
      
      print('[REFRESHING] ApiFootballConfigService: Switched to ${_useRealData ? 'real data' : 'mock data'} mode');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to toggle data source: $e');
    }
  }
  
  /// Set API-Football data source
  static Future<void> setDataSource(bool useRealData) async {
    try {
      // Using in-memory storage for now
      _useRealData = useRealData;
      
      print('[REFRESHING] ApiFootballConfigService: Set data source to ${_useRealData ? 'real data' : 'mock data'}');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to set data source: $e');
    }
  }
  
  /// Update last sync time
  static Future<void> updateLastSync() async {
    try {
      // Using in-memory storage for now
      _lastSync = DateTime.now();
      
      print('[SUCCESS] ApiFootballConfigService: Last sync time updated');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to update last sync: $e');
    }
  }
  
  /// Get API-Football configuration info
  static Map<String, dynamic> getConfigInfo() {
    return {
      'useRealData': _useRealData,
      'dataSource': _useRealData ? 'Backend (API-Football)' : 'Mock Data',
      'apiKeyConfigured': true, // Backend handles API key
      'canUseRealData': true, // Backend handles API key
      'lastSync': _lastSync?.toIso8601String(),
      'daysSinceLastSync': _lastSync != null 
          ? DateTime.now().difference(_lastSync!).inDays 
          : null,
    };
  }
  
  /// Check if API-Football can be used (backend handles API key)
  static bool get canUseRealData => true; // Backend handles API key
  
  /// Check if data needs sync (for free plan with 100 requests/day limit)
  static bool get needsSync {
    if (_lastSync == null) return true;
    final daysSinceLastSync = DateTime.now().difference(_lastSync!).inDays;
    return daysSinceLastSync >= 1; // Sync once per day for free plan
  }
  
  /// Clear API-Football key
  static Future<void> clearApiFootballKey() async {
    try {
      // Using in-memory storage for now
      _apiFootballKey = null;
      
      // If we were using real data, switch back to mock data
      if (_useRealData) {
        await setDataSource(false);
      }
      
      print('[SUCCESS] ApiFootballConfigService: API-Football key cleared');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to clear API-Football key: $e');
    }
  }
  
  /// Clear all API-Football configuration
  static Future<void> clearAllConfig() async {
    try {
      // Using in-memory storage for now
      _useRealData = false;
      _apiFootballKey = null;
      _lastSync = null;
      
      print('[SUCCESS] ApiFootballConfigService: All configuration cleared');
    } catch (e) {
      print('[ERROR] ApiFootballConfigService: Failed to clear all configuration: $e');
    }
  }
  
  /// Validate API-Football key format
  static bool isValidApiKey(String key) {
    // Basic validation - API-Football keys are typically long strings
    return key.trim().length > 20 && key.trim().isNotEmpty;
  }
  
  /// Get API usage info for free plan
  static Map<String, dynamic> getApiUsageInfo() {
    final config = getConfigInfo();
    final daysSinceLastSync = config['daysSinceLastSync'] as int?;
    
    return {
      'plan': 'Free',
      'dailyLimit': 100,
      'requestsUsed': 0, // Would need to track this separately
      'requestsRemaining': 100, // Would need to track this separately
      'lastSync': config['lastSync'],
      'daysSinceLastSync': daysSinceLastSync,
      'canMakeRequests': daysSinceLastSync != null && daysSinceLastSync >= 1,
      'nextSyncAvailable': daysSinceLastSync != null 
          ? DateTime.now().add(Duration(days: 1 - daysSinceLastSync))
          : DateTime.now(),
    };
  }
}
