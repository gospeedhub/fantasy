import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import '../services/api_service.dart';

class FixturesController extends GetxController {
  // Get ApiService lazily to avoid initialization order issues
  ApiService get _apiService => Get.find<ApiService>();
  
  // Observable state
  final RxList<Map<String, dynamic>> upcomingFixtures = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt currentGameweek = 1.obs;

  @override
  void onInit() {
    super.onInit();
    loadUpcomingFixtures();
  }

  /// Load upcoming fixtures for home screen display
  Future<void> loadUpcomingFixtures({int limit = 3}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      debugPrint('[LOADING] FixturesController: Loading upcoming fixtures (limit: $limit)');
      
      final fixtures = await _apiService.getUpcomingFixtures(limit: limit);
      
      // Sort fixtures by kickoff time (nearest first)
      final sortedFixtures = _sortFixturesByKickoff(fixtures);
      
      upcomingFixtures.assignAll(sortedFixtures);
      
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
      isLoading.value = true;
      errorMessage.value = '';
      
      debugPrint('[LOADING] FixturesController: Loading all upcoming fixtures');
      
      final fixtures = await _apiService.getUpcomingFixtures(); // No limit
      
      // Sort fixtures by kickoff time (nearest first)
      final sortedFixtures = _sortFixturesByKickoff(fixtures);
      
      upcomingFixtures.assignAll(sortedFixtures);
      
      debugPrint('[SUCCESS] FixturesController: Loaded ${fixtures.length} upcoming fixtures');
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Error loading all upcoming fixtures: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Format kickoff time for display
  String formatKickoffTime(String kickoffString) {
    try {
      final kickoff = DateTime.parse(kickoffString);
      final now = DateTime.now();
      final difference = kickoff.difference(now);
      
      if (difference.inDays > 0) {
        return '${kickoff.day}/${kickoff.month} ${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
      } else if (difference.inHours > 0) {
        return 'Today ${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
      } else {
        return '${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
      }
    } catch (e) {
      return 'TBD';
    }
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

  /// Sort fixtures by kickoff time (nearest first)
  List<Map<String, dynamic>> _sortFixturesByKickoff(List<Map<String, dynamic>> fixtures) {
    try {
      final sortedFixtures = List<Map<String, dynamic>>.from(fixtures);
      
      sortedFixtures.sort((a, b) {
        try {
          final kickoffA = DateTime.parse(a['kickoff']);
          final kickoffB = DateTime.parse(b['kickoff']);
          return kickoffA.compareTo(kickoffB); // Ascending order (nearest first)
        } catch (e) {
          debugPrint('[ERROR] FixturesController: Error parsing kickoff time: $e');
          return 0; // Keep original order if parsing fails
        }
      });
      
      debugPrint('[SUCCESS] FixturesController: Sorted ${sortedFixtures.length} fixtures by kickoff time');
      return sortedFixtures;
    } catch (e) {
      debugPrint('[ERROR] FixturesController: Error sorting fixtures: $e');
      return fixtures; // Return original list if sorting fails
    }
  }
}
