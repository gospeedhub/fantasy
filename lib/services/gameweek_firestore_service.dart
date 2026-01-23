import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';

/// Centralized Gameweek Management Service (Frontend)
/// Accesses current gameweek from Firestore (updated daily by backend)
class GameweekFirestoreService extends GetxService {
  static const String _collectionName = 'systemConfig';
  static const String _documentId = 'gameweekConfig';
  
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Reactive variables
  final RxInt _currentGameweek = 1.obs; // Default fallback
  final RxString _currentSeason = '2025/26'.obs;
  final RxString _lastUpdated = ''.obs;
  final RxString _source = 'Unknown'.obs;
  final RxBool _isInitialized = false.obs;
  
  // Getters
  int get currentGameweek => _currentGameweek.value;
  String get currentSeason => _currentSeason.value;
  String get lastUpdated => _lastUpdated.value;
  String get source => _source.value;
  bool get isInitialized => _isInitialized.value;
  
  // Reactive getters for UI
  RxInt get currentGameweekRx => _currentGameweek;
  RxString get currentSeasonRx => _currentSeason;
  RxString get lastUpdatedRx => _lastUpdated;
  RxString get sourceRx => _source;
  
  @override
  Future<void> onInit() async {
    super.onInit();
    debugPrint('[INFO] GameweekFirestoreService: Initializing...');
    
    try {
      // Initialize with cached value first
      await _loadGameweekFromCache();
      
      // Then load from Firestore
      await loadCurrentGameweek();
      
      // Set up real-time listener
      _setupRealtimeListener();
      
      _isInitialized.value = true;
      debugPrint('[SUCCESS] GameweekFirestoreService: Initialized successfully');
      
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Initialization failed: $e');
      _isInitialized.value = false;
    }
  }

  /// Load current gameweek from Firestore
  Future<int> loadCurrentGameweek() async {
    try {
      debugPrint('[INFO] GameweekFirestoreService: Loading current gameweek from Firestore...');
      
      final docRef = _firestore.collection(_collectionName).doc(_documentId);
      final doc = await docRef.get();
      
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        
        if (data != null) {
          _currentGameweek.value = data['currentGameweek'] ?? 1; // Default fallback
          _currentSeason.value = data['season'] ?? '2025/26';
          _source.value = data['source'] ?? 'Unknown';
          
          // Handle timestamp
          final lastUpdatedTimestamp = data['lastUpdated'] as Timestamp?;
          if (lastUpdatedTimestamp != null) {
            _lastUpdated.value = lastUpdatedTimestamp.toDate().toString();
          } else {
            _lastUpdated.value = 'Unknown';
          }
          
          // Cache the data
          await _cacheGameweekData(data);
          
          debugPrint('[SUCCESS] GameweekFirestoreService: Current gameweek loaded: ${_currentGameweek.value} (${_currentSeason.value})');
          debugPrint('[INFO] Source: ${_source.value}, Last Updated: ${_lastUpdated.value}');
          
          return _currentGameweek.value;
        }
      }
      
      debugPrint('[WARNING] GameweekFirestoreService: No gameweek config found, using default');
      _currentGameweek.value = 1; // Default fallback
      _currentSeason.value = '2025/26';
      _source.value = 'Default';
      _lastUpdated.value = DateTime.now().toString();
      
      return 1;
      
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Error loading gameweek: $e');
      
      // Try to load from cache
      final cachedGameweek = await _loadGameweekFromCache();
      return cachedGameweek;
    }
  }

  /// Set up real-time listener for gameweek changes
  void _setupRealtimeListener() {
    try {
      debugPrint('[INFO] GameweekFirestoreService: Setting up real-time listener...');
      
      _firestore
          .collection(_collectionName)
          .doc(_documentId)
          .snapshots()
          .listen(
        (DocumentSnapshot doc) {
          if (doc.exists) {
            final data = doc.data() as Map<String, dynamic>?;
            if (data != null) {
              _currentGameweek.value = data['currentGameweek'] ?? 1; // Default fallback
              _currentSeason.value = data['season'] ?? '2025/26';
              _source.value = data['source'] ?? 'Unknown';
              
              final lastUpdatedTimestamp = data['lastUpdated'] as Timestamp?;
              if (lastUpdatedTimestamp != null) {
                _lastUpdated.value = lastUpdatedTimestamp.toDate().toString();
              }
              
              debugPrint('[INFO] GameweekFirestoreService: Real-time update - Gameweek: ${_currentGameweek.value}');
              
              // Cache the updated data
              _cacheGameweekData(data);
            }
          }
        },
        onError: (error) {
          debugPrint('[ERROR] GameweekFirestoreService: Real-time listener error: $error');
        },
      );
      
      debugPrint('[SUCCESS] GameweekFirestoreService: Real-time listener set up');
      
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Failed to set up real-time listener: $e');
    }
  }

  /// Get next gameweek
  int getNextGameweek() {
    return (_currentGameweek.value + 1).clamp(1, 38);
  }

  /// Get previous gameweek
  int getPreviousGameweek() {
    return (_currentGameweek.value - 1).clamp(1, 38);
  }

  /// Check if gameweek data is stale (older than 25 hours)
  bool isGameweekStale() {
    try {
      if (_lastUpdated.value.isEmpty || _lastUpdated.value == 'Unknown') {
        return true;
      }
      
      final lastUpdatedDate = DateTime.parse(_lastUpdated.value);
      final now = DateTime.now();
      final hoursSinceUpdate = now.difference(lastUpdatedDate).inHours;
      
      return hoursSinceUpdate > 25;
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Error checking staleness: $e');
      return true; // Assume stale on error
    }
  }

  /// Force refresh gameweek data
  Future<void> forceRefresh() async {
    debugPrint('[INFO] GameweekFirestoreService: Force refresh requested...');
    await loadCurrentGameweek();
  }

  /// Cache gameweek data locally
  Future<void> _cacheGameweekData(Map<String, dynamic> data) async {
    try {
      // In a real implementation, you might use GetStorage or SharedPreferences
      // For now, we'll just log that caching would happen
      debugPrint('[DEBUG] GameweekFirestoreService: Caching gameweek data locally');
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Error caching data: $e');
    }
  }

  /// Load gameweek from cache
  Future<int> _loadGameweekFromCache() async {
    try {
      // In a real implementation, you would load from GetStorage or SharedPreferences
      // For now, return default value
      debugPrint('[DEBUG] GameweekFirestoreService: Loading from cache (default: 1)');
      return 1; // Default fallback
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Error loading from cache: $e');
      return 1; // Default fallback
    }
  }

  /// Get service status for debugging
  Map<String, dynamic> getServiceStatus() {
    return {
      'currentGameweek': _currentGameweek.value,
      'currentSeason': _currentSeason.value,
      'lastUpdated': _lastUpdated.value,
      'source': _source.value,
      'isInitialized': _isInitialized.value,
      'isStale': isGameweekStale(),
      'serviceHealth': isGameweekStale() ? 'WARNING' : 'HEALTHY',
    };
  }

  /// Dispose resources
  @override
  void onClose() {
    debugPrint('[INFO] GameweekFirestoreService: Disposing...');
    super.onClose();
  }
}
