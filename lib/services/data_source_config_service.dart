import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Configuration service to switch between API and Direct Firestore data sources
class DataSourceConfigService extends GetxService {
  static const String _storageKey = 'data_source_preference';
  static const String _apiSource = 'api';
  static const String _firestoreSource = 'firestore';

  final GetStorage _storage = GetStorage();
  
  // Observable data source preference
  final RxString _currentDataSource = ''.obs;
  
  // Getter for current data source
  String get currentDataSource => _currentDataSource.value;
  
  // Getters for easy checking
  bool get isUsingApi => _currentDataSource.value == _apiSource;
  bool get isUsingFirestore => _currentDataSource.value == _firestoreSource;
  
  @override
  void onInit() {
    super.onInit();
    _loadDataSourcePreference();
  }

  /// Load data source preference from storage
  void _loadDataSourcePreference() {
    final savedPreference = _storage.read(_storageKey);
    
    if (savedPreference != null && 
        (savedPreference == _apiSource || savedPreference == _firestoreSource)) {
      _currentDataSource.value = savedPreference;
    } else {
      // Default to API for backward compatibility
      _currentDataSource.value = _apiSource;
      _saveDataSourcePreference(_apiSource);
    }
    
    print('[STATUS] DataSourceConfigService: Current data source = ${_currentDataSource.value}');
  }

  /// Switch to API data source
  void switchToApi() {
    _currentDataSource.value = _apiSource;
    _saveDataSourcePreference(_apiSource);
    print('[REFRESHING] DataSourceConfigService: Switched to API data source');
  }

  /// Switch to Direct Firestore data source
  void switchToFirestore() {
    _currentDataSource.value = _firestoreSource;
    _saveDataSourcePreference(_firestoreSource);
    print('[REFRESHING] DataSourceConfigService: Switched to Direct Firestore data source');
  }

  /// Toggle between data sources
  void toggleDataSource() {
    if (isUsingApi) {
      switchToFirestore();
    } else {
      switchToApi();
    }
  }

  /// Save data source preference to storage
  void _saveDataSourcePreference(String source) {
    _storage.write(_storageKey, source);
  }

  /// Get data source display name
  String get dataSourceDisplayName {
    switch (_currentDataSource.value) {
      case _apiSource:
        return 'Backend API';
      case _firestoreSource:
        return 'Direct Firestore';
      default:
        return 'Unknown';
    }
  }

  /// Get data source description
  String get dataSourceDescription {
    switch (_currentDataSource.value) {
      case _apiSource:
        return 'Uses backend API with server-side processing';
      case _firestoreSource:
        return 'Direct Firestore access for faster performance';
      default:
        return 'Unknown data source';
    }
  }

  /// Reset to default (API)
  void resetToDefault() {
    switchToApi();
  }

  /// Check if a specific data source is available
  bool isDataSourceAvailable(String source) {
    switch (source) {
      case _apiSource:
        return true; // API is always available
      case _firestoreSource:
        return true; // Firestore is available if Firebase is initialized
      default:
        return false;
    }
  }

  /// Get all available data sources
  List<String> get availableDataSources => [_apiSource, _firestoreSource];

  /// Get data source info for UI display
  Map<String, String> get dataSourceInfo {
    return {
      'current': dataSourceDisplayName,
      'description': dataSourceDescription,
      'performance': isUsingFirestore ? 'Faster' : 'Standard',
      'realtime': isUsingFirestore ? 'Yes' : 'No',
    };
  }
}
