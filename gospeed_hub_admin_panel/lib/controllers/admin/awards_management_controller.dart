import 'dart:async';
import 'package:get/get.dart';
import '../../services/admin/awards_admin_service.dart';
import '../../services/admin/admin_api_service.dart';
import '../../models/admin/award_model.dart';
import '../../services/toast_service.dart';
import '../../constants/firestore_collections.dart';

/// Controller for award management
class AwardsManagementController extends GetxController {
  final AwardsAdminService _service = Get.find<AwardsAdminService>();
  final AdminApiService _apiService = AdminApiService();

  final RxList<AwardModel> awards = <AwardModel>[].obs;
  final RxBool isLoading = false.obs;
  String? selectedCategory; // 'weekly' or 'season'

  // Winners data
  final RxList<Map<String, dynamic>> weeklyWinners =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> seasonalWinners =
      <Map<String, dynamic>>[].obs;
  final RxList<int> availableGameweeks = <int>[].obs;
  final RxInt selectedGameweek = 0.obs;
  final RxBool isLoadingWinners = false.obs;
  final RxBool isTriggeringWinner = false.obs;
  final RxString winnersType = 'weekly'.obs; // 'weekly' or 'season'
  final RxBool isSeasonComplete = false.obs;
  final RxBool isWinnerFinalized = false.obs;
  final RxInt currentGameweek = 1.obs;
  final RxInt totalGameweeks = 38.obs; // Premier League has 38 gameweeks

  // Prediction winners data
  final RxList<Map<String, dynamic>> predictionWinners =
      <Map<String, dynamic>>[].obs;
  final RxBool isLoadingPredictionWinner = false.obs;
  final RxBool isTriggeringPredictionWinner = false.obs;
  // Admin inputs the actual PL champion when finalizing prediction winner
  final RxString actualChampionTeamId = ''.obs;
  final RxString actualChampionTeamName = ''.obs;

  // Bracket/Tournament winners data
  final RxList<Map<String, dynamic>> bracketWinners =
      <Map<String, dynamic>>[].obs;
  final RxBool isLoadingBracketWinner = false.obs;
  final RxBool isTriggeringBracketWinner = false.obs;
  final RxMap<String, dynamic> lastBracketSelectionResult = <String, dynamic>{}.obs;
 
  
  StreamSubscription<List<AwardModel>>? _awardsSubscription;

  @override
  void onInit() {
    super.onInit();
    _listenToAwards();
    loadAvailableGameweeks();
    _checkSeasonStatus();
  }

  @override
  void onClose() {
    _awardsSubscription?.cancel();
    super.onClose();
  }

  /// Check if season is complete by comparing current gameweek with total gameweeks
  Future<void> _checkSeasonStatus() async {
    try {
      final config = await _service.getGameweekConfig();
      currentGameweek.value = config['current'] ?? 1;
      totalGameweeks.value = config['total'] ?? 38;
      isSeasonComplete.value = currentGameweek.value >= totalGameweeks.value;
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error checking season status: $e');
      isSeasonComplete.value = false;
    }
  }

  void _listenToAwards({String? category}) {
    isLoading.value = true;
    selectedCategory = category;
    _awardsSubscription?.cancel();
    
    _awardsSubscription = _service.awardsStream(category: category).listen((awardsList) {
      awardsList.sort((a, b) {
        final aCatOrder = _getCategoryOrder(a.category);
        final bCatOrder = _getCategoryOrder(b.category);
        if (aCatOrder != bCatOrder) {
          return aCatOrder.compareTo(bCatOrder);
        }
        final aPos = a.position ?? 999;
        final bPos = b.position ?? 999;
        return aPos.compareTo(bPos);
      });

      awards.value = awardsList;
      isLoading.value = false;
    }, onError: (e) {
      print('Error in awards stream: $e');
      isLoading.value = false;
    });
  }

  // Backwards compatibility
  Future<void> loadAwards({String? category}) async {
    _listenToAwards(category: category);
  }

  int _getCategoryOrder(String category) {
    final categoryLower = category.toLowerCase().trim();
    if (categoryLower == 'tournament') return 0;
    if (categoryLower == 'season') return 1;
    if (categoryLower == 'prediction') return 2;
    if (categoryLower == 'weekly') return 3;
    return 4;
  }

  Future<void> createAward(AwardModel award) async {
    try {
      await _service.createAward(award);
      ToastService.showSuccess('Award created successfully');
    } catch (e) {
      ToastService.showError('Failed to create award');
      rethrow;
    }
  }

  Future<void> updateAward(String awardId, AwardModel award) async {
    try {
      print('[INFO] AwardsManagementController: Updating award $awardId');
      await _service.updateAward(awardId, award);
      ToastService.showSuccess('Award updated successfully');
    } catch (e) {
      print('[ERROR] AwardsManagementController: Failed to update award: $e');
      final errorMessage = e.toString().contains('HTTP')
          ? 'Failed to update award. Please check your connection and try again.'
          : 'Failed to update award: ${e.toString().replaceAll('Exception: ', '')}';
      ToastService.showError(errorMessage);
      rethrow;
    }
  }

  Future<void> deleteAward(String awardId) async {
    try {
      print('[INFO] AwardsManagementController: Deleting award $awardId');
      final success = await _service.deleteAward(awardId);
      if (success) {
        ToastService.showSuccess('Award deleted successfully');
      } else {
        ToastService.showError('Failed to delete award. Please try again.');
      }
    } catch (e) {
      print('[ERROR] AwardsManagementController: Failed to delete award: $e');
      final errorMessage = e.toString().contains('HTTP')
          ? 'Failed to delete award. Please check your connection and try again.'
          : 'Failed to delete award: ${e.toString().replaceAll('Exception: ', '')}';
      ToastService.showError(errorMessage);
      rethrow;
    }
  }

  // ============================================================================
  // WINNERS MANAGEMENT
  // ============================================================================

  /// Load available gameweeks that have rankings data
  Future<void> loadAvailableGameweeks({String season = '2025/26'}) async {
    try {
      final gameweeks = await _service.getAvailableGameweeks(season: season);
      availableGameweeks.value = gameweeks;
      if (gameweeks.isNotEmpty && selectedGameweek.value == 0) {
        selectedGameweek.value = gameweeks.last;
      }
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading available gameweeks: $e');
    }
  }

  /// Load the finalized weekly winner for the selected gameweek.
  /// Reads from `weekly_winners` — written by WinnerSelectionService.
  Future<void> loadWeeklyWinners({
    int? gameweek,
    String season = '2025/26',
  }) async {
    try {
      isLoadingWinners.value = true;
      isWinnerFinalized.value = false;
      weeklyWinners.clear();
      final targetGameweek = gameweek ?? selectedGameweek.value;

      if (targetGameweek == 0) {
        weeklyWinners.clear();
        return;
      }

      final winners = await _service.getWeeklyWinners(targetGameweek, season: season);
      if (winners.isNotEmpty) {
        isWinnerFinalized.value = true;
        weeklyWinners.value = winners;
        return;
      }

      // Live contenders logic omitted for brevity in this replace chunk 
      // but I should really move that too or handle it carefully.
      // Actually, I'll just keep the live contenders logic here but use _service if possible.


      // 2. If no finalized winner, mark as NOT finalized and load live rankings
      final liveRankings = await _service.getLiveGameweekRankings(targetGameweek, season: season);
      
      if (liveRankings.isNotEmpty) {
        weeklyWinners.value = liveRankings;
      } else {
        weeklyWinners.clear();
      }

    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error loading weekly winner: $e',
      );
      ToastService.showError('Failed to load weekly winner');
      weeklyWinners.clear();
    } finally {
      isLoadingWinners.value = false;
    }
  }

  /// Load the finalized season winner or current top 3 leaders.
  Future<void> loadSeasonalWinners({String season = '2025/26'}) async {
    try {
      isLoadingWinners.value = true;
      final winners = await _service.getSeasonalWinners(season: season);
      
      if (winners.isNotEmpty) {
        seasonalWinners.value = winners;
        isWinnerFinalized.value = !(winners.first['isOngoing'] ?? true);
      } else {
        seasonalWinners.clear();
        isWinnerFinalized.value = false;
      }
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading season winner: $e');
      ToastService.showError('Failed to load season winner');
      seasonalWinners.clear();
    } finally {
      isLoadingWinners.value = false;
    }
  }


  /// Change selected gameweek and reload winners
  void changeGameweek(int gameweek) {
    selectedGameweek.value = gameweek;
    if (winnersType.value == 'weekly') {
      loadWeeklyWinners(gameweek: gameweek);
    }
  }

  /// Switch between weekly, seasonal, and tournament winners
  void switchWinnersType(String type) {
    winnersType.value = type;
    if (type == 'weekly') {
      loadWeeklyWinners();
    } else if (type == 'season') {
      loadSeasonalWinners();
      loadPredictionWinner(); // also load prediction winner when viewing season tab
    } else if (type == 'tournament') {
      loadBracketWinners();
    }
  }

  // ============================================================================
  // WINNER FINALIZATION — calls backend WinnerSelectionService
  // ============================================================================

  /// Trigger the backend to calculate and permanently record the weekly winner.
  /// This calls POST /api/admin/winners/weekly/:gameweek
  Future<void> triggerWeeklyWinner({String season = '2025/26'}) async {
    final gameweek = selectedGameweek.value;
    if (gameweek == 0) {
      ToastService.showError('Please select a gameweek first.');
      return;
    }
    try {
      isTriggeringWinner.value = true;
      final result = await _apiService.post(
        '/api/admin/winners/weekly/$gameweek',
        {'season': season},
      );
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winnerName =
            data?['winnerDisplayName'] ?? data?['winnerUserId'] ?? 'Unknown';
        ToastService.showSuccess('✅ GW$gameweek winner saved: $winnerName');
        // Refresh winners list
        await loadWeeklyWinners(gameweek: gameweek, season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ?? 'Failed to finalize winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerWeeklyWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringWinner.value = false;
    }
  }

  /// Trigger the backend to calculate and permanently record the season winner.
  /// This calls POST /api/admin/winners/season
  Future<void> triggerSeasonWinner({String season = '2025/26'}) async {
    try {
      isTriggeringWinner.value = true;
      final result = await _apiService.post('/api/admin/winners/season', {
        'season': season,
      });
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winnerTeam =
            data?['winnerTeamName'] ?? data?['winnerUserId'] ?? 'Unknown';
        ToastService.showSuccess('🏆 Season winner saved: $winnerTeam');
        // Refresh seasonal winners
        await loadSeasonalWinners(season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ?? 'Failed to finalize season winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerSeasonWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringWinner.value = false;
    }
  }

  /// Get award for a specific position and category
  AwardModel? getAwardForPosition(int rank, String category) {
    try {
      for (final award in awards) {
        if (award.isActive && award.category == category) {
          // For prediction, we usually only have one award with position null
          if (category == 'prediction') {
            return award;
          }
          if (award.position == rank) {
            return award;
          }
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ============================================================================
  /// Load the finalized seasonal prediction winner from `season_prediction_winners`.
  Future<void> loadPredictionWinner({String season = '2025/26'}) async {
    try {
      isLoadingPredictionWinner.value = true;
      final winners = await _service.getPredictionWinners(season: season);
      predictionWinners.value = winners;
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading prediction winner: $e');
      ToastService.showError('Failed to load prediction winner');
      predictionWinners.clear();
    } finally {
      isLoadingPredictionWinner.value = false;
    }
  }
  /// Trigger the backend to finalize and record the seasonal prediction winner.
  /// Calls POST /api/admin/winners/season-prediction
  /// The backend auto-detects the PL champion from standings/{season}/teams (position=1).
  Future<void> triggerPredictionWinner({String season = '2025/26'}) async {
    try {
      isTriggeringPredictionWinner.value = true;
      final result = await _apiService.post(
        '/api/admin/winners/season-prediction',
        {'season': season},
      );
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winner =
            data?['winnerDisplayName'] ?? data?['winnerUserId'] ?? 'Unknown';
        final champion = data?['actualWinnerTeamName'] ?? '';
        ToastService.showSuccess(
          '🔮 Winner saved: $winner (predicted $champion)',
        );
        await loadPredictionWinner(season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ??
              'Failed to finalize prediction winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerPredictionWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringPredictionWinner.value = false;
    }
  }

  // ============================================================================
  // BRACKET/TOURNAMENT WINNER — calls backend BracketSelectionService
  // ============================================================================

  /// Load the finalized bracket winner from `bracket_winners`.
  Future<void> loadBracketWinners({String season = '2026'}) async {
    try {
      isLoadingBracketWinner.value = true;
      isWinnerFinalized.value = false; // Reset to prevent hiding the button based on other tabs
      final winners = await _service.getTournamentWinners(season: season);
      bracketWinners.value = winners;
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading bracket winner: $e');
      ToastService.showError('Failed to load tournament winner');
      bracketWinners.clear();
    } finally {
      isLoadingBracketWinner.value = false;
    }
  }

  /// Trigger the backend to finalize and record the bracket winner.
  /// This calls POST /api/admin/winners/bracket
  Future<void> triggerBracketWinner({String season = '2026'}) async {
    try {
      isTriggeringBracketWinner.value = true;
      
      // Call the dedicated backend route directly
      final result = await _apiService.post(
        '/api/admin/winners/bracket',
        {'season': season, 'dryRun': false},
      );

      if (result['success'] == true) {
        lastBracketSelectionResult.value = result;
        ToastService.showSuccess(result['message'] ?? '🏆 Bracket selection completed');
        // Poll for results after a delay
        Future.delayed(const Duration(seconds: 3), () => loadBracketWinners(season: season));
      } else {
        lastBracketSelectionResult.clear();
        ToastService.showError(result['error']?.toString() ?? 'Failed to trigger selection');
      }
    } catch (e) {
      print('[ERROR] triggerBracketWinner: $e');
      ToastService.showError('Error: ${e.toString()}');
    } finally {
      isTriggeringBracketWinner.value = false;
    }
  }
}
