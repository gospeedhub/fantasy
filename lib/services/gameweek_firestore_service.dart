import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'unified_points_service.dart';

/// Centralized Gameweek Management Service (Frontend)
/// Proxies data from UnifiedPointsService to avoid redundant Firestore listeners.
class GameweekFirestoreService extends GetxService {
  // Dependencies
  UnifiedPointsService? _unifiedPointsService;

  // Reactive variables (proxied from UnifiedPointsService)
  final RxInt _currentGameweek = 1.obs;
  final RxInt _maxResultsWeek = 1.obs;
  final RxString _currentSeason = ''.obs;
  final RxString _lastUpdated = ''.obs;
  final RxString _source = 'Unified'.obs;
  final RxBool _isInitialized = false.obs;

  // Getters
  int get currentGameweek => _currentGameweek.value;
  int get maxResultsWeek => _maxResultsWeek.value;
  String get currentSeason => _currentSeason.value;
  String get lastUpdated => _lastUpdated.value;
  String get source => _source.value;
  bool get isInitialized => _isInitialized.value;

  // Reactive getters for UI
  RxInt get currentGameweekRx => _currentGameweek;
  RxInt get maxResultsWeekRx => _maxResultsWeek;
  RxString get currentSeasonRx => _currentSeason;
  RxString get lastUpdatedRx => _lastUpdated;
  RxString get sourceRx => _source;

  @override
  void onInit() {
    super.onInit();
    debugPrint(
      '[INFO] GameweekFirestoreService: Initializing via UnifiedPointsService proxy...',
    );

    try {
      // Find UnifiedPointsService - it should be initialized permanent: true in main.dart
      if (Get.isRegistered<UnifiedPointsService>()) {
        _unifiedPointsService = Get.find<UnifiedPointsService>();
        _setupBindings();
        _isInitialized.value = true;
        debugPrint(
          '[SUCCESS] GameweekFirestoreService: Initialized successfully',
        );
      } else {
        debugPrint(
          '[WARNING] UnifiedPointsService not found. Waiting for initialization...',
        );
        // Retry logic could go here, but usually services are init at startup
      }
    } catch (e) {
      debugPrint('[ERROR] GameweekFirestoreService: Initialization failed: $e');
      _isInitialized.value = false;
    }
  }

  /// Setup bindings to sync with UnifiedPointsService
  void _setupBindings() {
    if (_unifiedPointsService == null) return;

    // init values
    _currentGameweek.value = _unifiedPointsService!.currentGameweek.value;
    _maxResultsWeek.value = _unifiedPointsService!.maxResultsWeek.value;
    _currentSeason.value = _unifiedPointsService!.currentSeason.value;
    _source.value = 'UnifiedPointsService';
    _lastUpdated.value = DateTime.now().toString();

    // Listen for changes
    ever(_unifiedPointsService!.currentGameweek, (int gw) {
      _currentGameweek.value = gw;
      _lastUpdated.value = DateTime.now().toString();
      debugPrint('[INFO] GameweekFirestoreService: Synced gameweek to $gw');
    });

    ever(_unifiedPointsService!.maxResultsWeek, (int mw) {
      _maxResultsWeek.value = mw;
      debugPrint('[INFO] GameweekFirestoreService: Synced maxResultsWeek to $mw');
    });

    ever(_unifiedPointsService!.currentSeason, (String season) {
      _currentSeason.value = season;
    });
  }

  /// Load current gameweek (now just ensures sync)
  Future<int> loadCurrentGameweek() async {
    // If we are not connected, try to find the service again
    if (_unifiedPointsService == null) {
      if (Get.isRegistered<UnifiedPointsService>()) {
        _unifiedPointsService = Get.find<UnifiedPointsService>();
        _setupBindings();
      }
    }

    // In the new architecture, this is instantaneous as data is streamed to UnifiedPointsService
    return _currentGameweek.value;
  }

  /// Get next gameweek
  int getNextGameweek() {
    return (_currentGameweek.value + 1).clamp(1, 38);
  }

  /// Get previous gameweek
  int getPreviousGameweek() {
    return (_currentGameweek.value - 1).clamp(1, 38);
  }

  /// Check if gameweek data is stale (legacy check, usually false now)
  bool isGameweekStale() {
    return false; // Real-time sync assumed fresh
  }

  /// Force refresh (legacy, refreshes the source)
  Future<void> forceRefresh() async {
    debugPrint(
      '[INFO] GameweekFirestoreService: Force refresh requested (proxying to UnifiedPointsService)...',
    );
    await _unifiedPointsService?.refreshData();
  }

  /// Get service status for debugging
  Map<String, dynamic> getServiceStatus() {
    return {
      'currentGameweek': _currentGameweek.value,
      'currentSeason': _currentSeason.value,
      'lastUpdated': _lastUpdated.value,
      'source': _source.value,
      'isInitialized': _isInitialized.value,
      'proxyTarget': 'UnifiedPointsService',
      'serviceHealth': _unifiedPointsService != null
          ? 'HEALTHY'
          : 'DISCONNECTED',
    };
  }

  @override
  void onClose() {
    super.onClose();
  }
}
