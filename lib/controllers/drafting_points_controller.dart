import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class DraftingPointsController extends GetxController {
  // Observable variables
  final RxInt availableDraftingPoints = 0.obs;
  final RxInt usedDraftingPoints = 0.obs;
  final RxInt totalDraftingPoints = 50.obs;
  final RxBool isLoading = false.obs;
  final RxBool hasReceivedTeamDraftingPoints = false.obs;
  final RxString errorMessage = ''.obs;

  // Get services lazily to avoid initialization order issues
  ApiService get _apiService => Get.find<ApiService>();
  AuthService get _authService => Get.find<AuthService>();

  @override
  void onInit() {
    super.onInit();
    // Load drafting points status when controller initializes
    // Use a post-frame callback to ensure all dependencies are ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadDraftingPointsStatus();
    });
  }

  /// Load user's drafting points status from backend
  Future<void> loadDraftingPointsStatus() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      // Check if AuthService is available
      final user = _authService.currentUser;
      if (user == null) {
        print('DraftingPointsController: User not authenticated');
        // Set default values and return gracefully
        availableDraftingPoints.value = 50;
        usedDraftingPoints.value = 0;
        totalDraftingPoints.value = 50;
        hasReceivedTeamDraftingPoints.value = false;
        isLoading.value = false;
        return;
      }

      print('DraftingPointsController: Loading drafting points status for user ${user.uid}');
      
      final response = await _apiService.get('/api/drafting-points/status/${user.uid}');
      
      if (response.success) {
        final data = response.data;
        totalDraftingPoints.value = data['totalPoints'] ?? 50;
        usedDraftingPoints.value = data['usedPoints'] ?? 0;
        availableDraftingPoints.value = data['availablePoints'] ?? 50;
        hasReceivedTeamDraftingPoints.value = data['hasReceivedTeamDraftingPoints'] ?? false;
        
        print('DraftingPointsController: Loaded drafting points - Total: ${totalDraftingPoints.value}, Used: ${usedDraftingPoints.value}, Available: ${availableDraftingPoints.value}');
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error loading drafting points status: $error');
      errorMessage.value = error.toString();
      
      // Set default values on error
      totalDraftingPoints.value = 50;
      usedDraftingPoints.value = 0;
      availableDraftingPoints.value = 50;
    } finally {
      isLoading.value = false;
    }
  }

  /// Use drafting points for team building
  Future<bool> useDraftingPoints(int points, String playerId, {String reason = 'Team Building'}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      print('DraftingPointsController: Attempting to use $points drafting points for player $playerId');
      
      final response = await _apiService.post('/api/drafting-points/use', body: {
        'points': points,
        'playerId': playerId,
        'reason': reason,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value - points;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value + points;
        
        print('DraftingPointsController: Successfully used $points drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error using drafting points: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Refund drafting points when removing players
  Future<bool> refundDraftingPoints(int points, String playerId, {String reason = 'Player Removed'}) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      print('DraftingPointsController: Attempting to refund $points drafting points for player $playerId');
      
      final response = await _apiService.post('/api/drafting-points/refund', body: {
        'points': points,
        'playerId': playerId,
        'reason': reason,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value + points;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value - points;
        
        print('DraftingPointsController: Successfully refunded $points drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error refunding drafting points: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Get drafting transaction history
  Future<List<Map<String, dynamic>>> getTransactionHistory({int limit = 20}) async {
    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      final response = await _apiService.get('/api/drafting-points/transactions/${user.uid}?limit=$limit');
      
      if (response.success) {
        return List<Map<String, dynamic>>.from(response.data['transactions'] ?? []);
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error getting transaction history: $error');
      return [];
    }
  }

  /// Check if user can afford a player
  bool canAffordPlayer(int playerCost) {
    return availableDraftingPoints.value >= playerCost;
  }

  /// Get formatted available points string
  String get formattedAvailablePoints => availableDraftingPoints.value.toString();

  /// Get formatted used points string
  String get formattedUsedPoints => usedDraftingPoints.value.toString();

  /// Get usage percentage
  double get usagePercentage => totalDraftingPoints.value > 0 ? usedDraftingPoints.value / totalDraftingPoints.value : 0.0;

  /// Get remaining percentage
  double get remainingPercentage => 1.0 - usagePercentage;

  /// Check if drafting points are fully used
  bool get isDraftingPointsFull => availableDraftingPoints.value == 0;

  /// Check if user has any drafting points
  bool get hasDraftingPoints => availableDraftingPoints.value > 0;

  /// Get drafting points status message
  String get draftingPointsStatus {
    if (isDraftingPointsFull) return 'Drafting Points Full';
    if (usagePercentage >= 0.9) return 'Drafting Points Critical';
    if (usagePercentage >= 0.7) return 'Drafting Points High';
    return 'Drafting Points Available';
  }

  /// Get drafting points status color
  String get draftingPointsStatusColor {
    if (isDraftingPointsFull) return 'red';
    if (usagePercentage >= 0.9) return 'orange';
    if (usagePercentage >= 0.7) return 'yellow';
    return 'green';
  }

  /// Refresh drafting points status
  Future<void> refresh() async {
    await loadDraftingPointsStatus();
  }

  /// Refund all drafting points for multiple players (bulk refund)
  Future<bool> refundAllDraftingPoints(List<Map<String, dynamic>> players) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      print('DraftingPointsController: Attempting bulk refund for ${players.length} players');
      
      final response = await _apiService.post('/api/drafting-points/refund-all', body: {
        'userId': user.uid,
        'players': players,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value;
        
        print('DraftingPointsController: Successfully refunded ${data['totalRefunded']} drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error in bulk refund: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Validate and fix drafting points if they exceed maximum
  Future<bool> validateAndFixDraftingPoints() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      print('DraftingPointsController: Validating drafting points for user ${user.uid}');
      
      final response = await _apiService.post('/api/drafting-points/validate', body: {
        'userId': user.uid,
      });
      
      if (response.success) {
        final data = response.data;
        if (data['corrected'] == true) {
          print('DraftingPointsController: Drafting points corrected from ${data['oldPoints']} to ${data['newPoints']}');
          // Reload status to get updated values
          await loadDraftingPointsStatus();
          return true;
        } else {
          print('DraftingPointsController: Drafting points validation passed - no correction needed');
          return false;
        }
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('DraftingPointsController: Error validating drafting points: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Reset controller state
  void reset() {
    availableDraftingPoints.value = 0;
    usedDraftingPoints.value = 0;
    totalDraftingPoints.value = 50;
    isLoading.value = false;
    hasReceivedTeamDraftingPoints.value = false;
    errorMessage.value = '';
  }
}