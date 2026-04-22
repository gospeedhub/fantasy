import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class FixturesController extends GetxController {
  // Get ApiService lazily to avoid initialization order issues
  ApiService get _apiService => Get.find<ApiService>();
  
  // Observable state
  final RxList<Map<String, dynamic>> upcomingFixtures = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt currentGameweek = 1.obs;
  
  AuthService? _authService;
  StreamSubscription? _authSubscription;
  bool _hasTriedInitialLoad = false;

  @override
  void onInit() {
    super.onInit();
    _initializeAuthListener();
  }
  
  /// Initialize authentication listener to wait for user authentication before loading fixtures
  void _initializeAuthListener() {
    try {
      _authService = Get.find<AuthService>();
      
      // Listen to authentication state changes
      _authSubscription = _authService!.user.listen((user) {
        if (user != null && !_hasTriedInitialLoad) {
          _hasTriedInitialLoad = true;
          debugPrint('[INFO] FixturesController: User authenticated, loading fixtures...');
          loadUpcomingFixtures();
        } else if (user == null) {
          // Clear fixtures when user logs out
          upcomingFixtures.clear();
          errorMessage.value = '';
          _hasTriedInitialLoad = false;
        }
      });
      
      // If user is already authenticated, load fixtures immediately
      final currentUser = _authService!.user.value;
      if (currentUser != null && !_hasTriedInitialLoad) {
        _hasTriedInitialLoad = true;
        debugPrint('[INFO] FixturesController: User already authenticated, loading fixtures...');
        // Add a small delay to ensure services are ready
        Future.delayed(const Duration(milliseconds: 200), () {
          loadUpcomingFixtures();
        });
      } else {
        debugPrint('[INFO] FixturesController: Waiting for authentication before loading fixtures...');
      }
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Failed to initialize auth listener: $e');
      // Retry after delay
      Future.delayed(const Duration(milliseconds: 500), () {
        _initializeAuthListener();
      });
    }
  }
  
  @override
  void onClose() {
    _authSubscription?.cancel();
    super.onClose();
  }

  /// Load upcoming fixtures for home screen display
  Future<void> loadUpcomingFixtures({int limit = 3}) async {
    try {
      
      if (upcomingFixtures.isEmpty) {
        isLoading.value = true;
      }
      errorMessage.value = '';
      
      debugPrint('[LOADING] FixturesController: Loading upcoming fixtures (limit: $limit)');
      
      final fixtures = await _apiService.getUpcomingFixtures(limit: limit);
      
      // Backend already sorts fixtures by kickoff time, no need to sort again
      upcomingFixtures.assignAll(fixtures);
      
      debugPrint('[SUCCESS] FixturesController: Loaded ${fixtures.length} upcoming fixtures');
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Error loading upcoming fixtures: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Load all upcoming fixtures (no limit)
  Future<void> loadAllUpcomingFixtures() async {
    try {
      if (upcomingFixtures.isEmpty) {
        isLoading.value = true;
      }
      errorMessage.value = '';
      
      debugPrint('[LOADING] FixturesController: Loading all upcoming fixtures');
      
      final fixtures = await _apiService.getUpcomingFixtures(); // No limit
      
      // Backend already sorts fixtures by kickoff time, no need to sort again
      upcomingFixtures.assignAll(fixtures);
      
      debugPrint('[SUCCESS] FixturesController: Loaded ${fixtures.length} upcoming fixtures');
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Error loading all upcoming fixtures: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Format kickoff time for display with proper timezone handling
  String formatKickoffTime(String kickoffString) {
    try {
      // Parse the kickoff time (it should already be in proper timezone format from backend)
      final kickoff = DateTime.parse(kickoffString);
      
      // Convert to local timezone for display
      final localKickoff = kickoff.toLocal();
      final now = DateTime.now();
      final difference = localKickoff.difference(now);
      
      // Format month names for better readability
      const monthNames = [
        '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      
      if (difference.inDays > 7) {
        // More than a week away - show full date
        return '${localKickoff.day} ${monthNames[localKickoff.month]} ${localKickoff.hour.toString().padLeft(2, '0')}:${localKickoff.minute.toString().padLeft(2, '0')}';
      } else if (difference.inDays > 1) {
        // Multiple days away - show day and time
        final dayName = _getDayName(localKickoff.weekday);
        return '$dayName ${localKickoff.hour.toString().padLeft(2, '0')}:${localKickoff.minute.toString().padLeft(2, '0')}';
      } else if (difference.inDays == 1 || (difference.inHours > 0 && localKickoff.day != now.day)) {
        // Tomorrow or different day within 24 hours
        return 'Tomorrow ${localKickoff.hour.toString().padLeft(2, '0')}:${localKickoff.minute.toString().padLeft(2, '0')}';
      } else if (difference.inHours > 0) {
        // Today
        return 'Today ${localKickoff.hour.toString().padLeft(2, '0')}:${localKickoff.minute.toString().padLeft(2, '0')}';
      } else if (difference.inMinutes > 0) {
        // Within the hour
        return '${localKickoff.hour.toString().padLeft(2, '0')}:${localKickoff.minute.toString().padLeft(2, '0')}';
      } else {
        // Started or past
        return 'Live';
      }
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Error formatting kickoff time: $e');
      return 'TBD';
    }
  }

  /// Get day name from weekday number
  String _getDayName(int weekday) {
    const dayNames = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return dayNames[weekday];
  }

  /// Get time until kickoff
  String getTimeUntilKickoff(String kickoffString) {
    try {
      final kickoff = DateTime.parse(kickoffString);
      final now = DateTime.now();
      final difference = kickoff.difference(now);
      
      if (difference.isNegative) {
        return 'Started';
      }
      
      if (difference.inDays > 0) {
        return '${difference.inDays}d ${difference.inHours % 24}h';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ${difference.inMinutes % 60}m';
      } else {
        return '${difference.inMinutes}m';
      }
    } catch (e) {
      return 'TBD';
    }
  }

  /// Check if prediction is locked for a fixture
  bool isPredictionLocked(Map<String, dynamic> fixture) {
    try {
      final kickoff = DateTime.parse(fixture['kickoff']);
      final lockTime = kickoff.subtract(const Duration(minutes: 5));
      return DateTime.now().isAfter(lockTime);
    } catch (e) {
      return true; // Lock if we can't parse the time
    }
  }

  /// Refresh fixtures data
  Future<void> refreshFixtures() async {
    await loadUpcomingFixtures();
  }

}
