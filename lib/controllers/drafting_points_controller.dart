import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

class DraftingPointsController extends GetxController {
  // Observable variables for new point system
  final RxInt signupBonus = 0.obs;
  final RxInt draftBonus = 0.obs;
  final RxInt totalPoints = 0.obs;
  final RxBool hasReceivedSignupBonus = false.obs;
  final RxBool hasReceivedDraftBonus = false.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  
  // Legacy variables for compatibility (deprecated)
  final RxInt availableDraftingPoints = 0.obs;
  final RxInt usedDraftingPoints = 0.obs;
  final RxInt totalDraftingPoints = 50.obs;
  final RxBool hasReceivedTeamDraftingPoints = false.obs;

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

  /// Load user's points status from backend
  Future<void> loadDraftingPointsStatus() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      // Check if AuthService is available
      final user = _authService.currentUser;
      if (user == null) {
        print('DraftingPointsController: User not authenticated');
        // Set default values and return gracefully
        _setDefaultValues();
        isLoading.value = false;
        return;
      }

      print('DraftingPointsController: Loading points status for user ${user.uid}');
      
      // Get user data from the main user endpoint instead of drafting points endpoint
      final response = await _apiService.get('/api/auth/user/${user.uid}');
      
      if (response.success) {
        final userData = response.data;
        
        // Update new point system values
        signupBonus.value = userData['signupBonus'] ?? 0;
        draftBonus.value = userData['draftBonus'] ?? 0;
        totalPoints.value = userData['totalPoints'] ?? 0;
        hasReceivedSignupBonus.value = userData['hasReceivedSignupBonus'] ?? false;
        hasReceivedDraftBonus.value = userData['hasReceivedDraftBonus'] ?? false;
        
        // Update legacy values for compatibility
        totalDraftingPoints.value = 50; // Fixed budget for team building
        usedDraftingPoints.value = 0; // Not used in new system
        availableDraftingPoints.value = 50; // Fixed budget for team building
        hasReceivedTeamDraftingPoints.value = userData['hasReceivedTeamDraftingPoints'] ?? false;
        
        print('[SUCCESS] DraftingPointsController: Loaded points - Signup: ${signupBonus.value}, Draft: ${draftBonus.value}, Total: ${totalPoints.value}');
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] DraftingPointsController: Error loading points status: $error');
      errorMessage.value = error.toString();
      
      // Set default values on error
      _setDefaultValues();
    } finally {
      isLoading.value = false;
    }
  }

  /// Set default values for both new and legacy systems
  void _setDefaultValues() {
    signupBonus.value = 0;
    draftBonus.value = 0;
    totalPoints.value = 0;
    hasReceivedSignupBonus.value = false;
    hasReceivedDraftBonus.value = false;
    
    // Legacy values
    totalDraftingPoints.value = 50;
    usedDraftingPoints.value = 0;
    availableDraftingPoints.value = 50;
    hasReceivedTeamDraftingPoints.value = false;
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

      print('[ATTEMPTING] DraftingPointsController: Attempting to use $points drafting points for player $playerId');
      
      final response = await _apiService.post('/api/drafting-points/use', body: {
        'points': points,
        'playerId': playerId,
        'reason': reason,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value - points;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value + points;
        
        print('[SUCCESS] DraftingPointsController: Successfully used $points drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] DraftingPointsController: Error using drafting points: $error');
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

      print('[ATTEMPTING] DraftingPointsController: Attempting to refund $points drafting points for player $playerId');
      
      final response = await _apiService.post('/api/drafting-points/refund', body: {
        'points': points,
        'playerId': playerId,
        'reason': reason,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value + points;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value - points;
        
        print('[SUCCESS] DraftingPointsController: Successfully refunded $points drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] DraftingPointsController: Error refunding drafting points: $error');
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
      print('[ERROR] DraftingPointsController: Error getting transaction history: $error');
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

      print('[ATTEMPTING] DraftingPointsController: Attempting bulk refund for ${players.length} players');
      
      final response = await _apiService.post('/api/drafting-points/refund-all', body: {
        'userId': user.uid,
        'players': players,
      });
      
      if (response.success) {
        final data = response.data;
        availableDraftingPoints.value = data['remainingPoints'] ?? availableDraftingPoints.value;
        usedDraftingPoints.value = data['usedPoints'] ?? usedDraftingPoints.value;
        
        print('[SUCCESS] DraftingPointsController: Successfully refunded ${data['totalRefunded']} drafting points. Remaining: ${availableDraftingPoints.value}');
        return true;
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] DraftingPointsController: Error in bulk refund: $error');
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

      print('[ATTEMPTING] DraftingPointsController: Validating drafting points for user ${user.uid}');
      
      final response = await _apiService.post('/api/drafting-points/validate', body: {
        'userId': user.uid,
      });
      
      if (response.success) {
        final data = response.data;
        if (data['corrected'] == true) {
          print('[SUCCESS] DraftingPointsController: Drafting points corrected from ${data['oldPoints']} to ${data['newPoints']}');
          // Reload status to get updated values
          await loadDraftingPointsStatus();
          return true;
        } else {
          print('[SUCCESS] DraftingPointsController: Drafting points validation passed - no correction needed');
          return false;
        }
      } else {
        throw Exception(response.message);
      }
    } catch (error) {
      print('[ERROR] DraftingPointsController: Error validating drafting points: $error');
      errorMessage.value = error.toString();
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Reset controller state
  void reset() {
    _setDefaultValues();
    isLoading.value = false;
    errorMessage.value = '';
  }

  // New methods for the updated point system

  /// Get formatted signup bonus string
  String get formattedSignupBonus => signupBonus.value.toString();

  /// Get formatted draft bonus string
  String get formattedDraftBonus => draftBonus.value.toString();

  /// Get formatted total points string
  String get formattedTotalPoints => totalPoints.value.toString();

  /// Check if user has received signup bonus
  bool get hasSignupBonus => hasReceivedSignupBonus.value;

  /// Check if user has received draft bonus
  bool get hasDraftBonus => hasReceivedDraftBonus.value;

  /// Get total available points (signup + draft bonuses)
  int get totalAvailablePoints => signupBonus.value + draftBonus.value;

  /// Get formatted total available points string
  String get formattedTotalAvailablePoints => totalAvailablePoints.toString();

  /// Get points breakdown for display
  Map<String, int> get pointsBreakdown => {
    'signupBonus': signupBonus.value,
    'draftBonus': draftBonus.value,
    'totalPoints': totalPoints.value,
  };

  /// Get points status message
  String get pointsStatus {
    if (hasReceivedSignupBonus.value && hasReceivedDraftBonus.value) {
      return 'All Bonuses Received';
    } else if (hasReceivedSignupBonus.value) {
      return 'Signup Bonus Received - Draft Team for More Points!';
    } else {
      return 'Welcome! Complete signup for bonus points.';
    }
  }
}