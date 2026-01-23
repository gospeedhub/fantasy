import 'package:get/get.dart';
import 'direct_firestore_service.dart';
import 'data_source_config_service.dart';
import 'unified_data_service.dart';
import 'firestore_test_service.dart';

/// Initialize Firestore-related services
/// This should be called during app initialization
class FirestoreServicesInit {
  static bool _initialized = false;

  /// Initialize all Firestore services
  static Future<void> initialize() async {
    if (_initialized) {
      print('[WARNING] Firestore services already initialized');
      return;
    }

    try {
      print('[INFO] Initializing Firestore services...');

      // Initialize Direct Firestore Service
      Get.put(DirectFirestoreService(), permanent: true);
      print('[SUCCESS] DirectFirestoreService initialized');

      // Initialize Data Source Config Service
      Get.put(DataSourceConfigService(), permanent: true);
      print('[SUCCESS] DataSourceConfigService initialized');

      // Initialize Unified Data Service
      Get.put(UnifiedDataService(), permanent: true);
      print('[SUCCESS] UnifiedDataService initialized');

      // Initialize Firestore Test Service
      Get.put(FirestoreTestService(), permanent: true);
      print('[SUCCESS] FirestoreTestService initialized');

      _initialized = true;
      print('[SUCCESS] All Firestore services initialized successfully');
    } catch (e) {
      print('[ERROR] Error initializing Firestore services: $e');
      rethrow;
    }
  }

  /// Check if services are initialized
  static bool get isInitialized => _initialized;

  /// Get initialization status
  static Map<String, dynamic> get initializationStatus {
    return {
      'initialized': _initialized,
      'services': {
        'DirectFirestoreService': Get.isRegistered<DirectFirestoreService>(),
        'DataSourceConfigService': Get.isRegistered<DataSourceConfigService>(),
        'UnifiedDataService': Get.isRegistered<UnifiedDataService>(),
        'FirestoreTestService': Get.isRegistered<FirestoreTestService>(),
      },
    };
  }

  /// Run a quick test of all services
  static Future<Map<String, dynamic>> runQuickTest() async {
    if (!_initialized) {
      return {
        'status': 'Failed',
        'message': 'Services not initialized',
      };
    }

    try {
      final testService = Get.find<FirestoreTestService>();
      final results = await testService.runConnectionTest();
      
      return {
        'status': 'Success',
        'results': results,
        'recommendation': testService.getTestSummary(results)['recommendation'],
      };
    } catch (e) {
      return {
        'status': 'Failed',
        'error': e.toString(),
        'message': 'Quick test failed',
      };
    }
  }

  /// Dispose all services (for testing purposes)
  static void dispose() {
    if (!_initialized) return;

    try {
      Get.delete<DirectFirestoreService>();
      Get.delete<DataSourceConfigService>();
      Get.delete<UnifiedDataService>();
      Get.delete<FirestoreTestService>();
      
      _initialized = false;
      print('[INFO] Firestore services disposed');
    } catch (e) {
      print('[ERROR] Error disposing Firestore services: $e');
    }
  }
}
