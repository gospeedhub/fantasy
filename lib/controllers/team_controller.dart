import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/premier_league_player_model.dart';
import '../models/team_buildbudget_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../models/user_team_model.dart';
import '../models/draft_team_model.dart';
import '../services/premier_league_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'drafting_points_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

class TeamController extends GetxController {
  static const String _storageKey = 'fantasy_team_selected_players_v3';
  static const String _formationStorageKey = 'fantasy_team_formation_v2';
  static const String _coachStorageKey = 'fantasy_team_coach_v1';
  static const String _teamNameStorageKey = 'fantasy_team_name_v1';
  
  // Budget system (50 points for all team building)
  static const int totalBudget = ScoringSystem.leagueBudget;
  
  // League mode tracking (now always true since we use 50-point system)
  final RxBool isLeagueMode = true.obs;

  final RxList<PremierLeaguePlayer> selected = <PremierLeaguePlayer>[].obs;
  final RxList<PremierLeaguePlayer> substitutes = <PremierLeaguePlayer>[].obs;
  final Rx<Formation?> selectedFormation = Rx<Formation?>(null);
  final Rx<Coach?> selectedCoach = Rx<Coach?>(null);
  final RxString teamName = 'My Team'.obs;
  final RxBool isViewMode = false.obs; // True when user can only view, not edit
  final Rx<UserTeam?> currentSavedTeam = Rx<UserTeam?>(null);
  final RxBool hasTeam = false.obs; // Observable for team existence state
  final Rx<DraftTeam?> currentDraftTeam = Rx<DraftTeam?>(null);
  final RxBool hasDraftTeam = false.obs; // Observable for draft team existence
  final Rx<Map<String, dynamic>?> draftTeamInfo = Rx<Map<String, dynamic>?>(null); // Reactive draft team info
  final Rx<String?> selectedTeamId = Rx<String?>(null); // Track which team is being drafted from
  
  final GetStorage _box = GetStorage();
  final ApiService _apiService = ApiService();
  
  // Drafting points controller
  late DraftingPointsController _draftingController;

  // Budget calculations using position-based costs (50-point system)
  int get usedBudget {
    return selected.fold(0, (sum, p) => sum + ScoringSystem.getPlayerCost(p.position));
  }
  
  int get remainingBudget {
    return (totalBudget - usedBudget).clamp(0, totalBudget);
  }
  
  double get usedBudgetPercent {
    return (usedBudget / totalBudget).clamp(0.0, 1.0);
  }

  // Budget status
  String get budgetStatus {
    if (remainingBudget == 0) return 'Points Budget Full';
    if (selected.length >= ScoringSystem.maxTeamSize) return 'Starting XI Full';
    if (selected.length + substitutes.length >= ScoringSystem.totalMaxTeamSize) return 'Team Full';
    if (usedBudgetPercent >= 0.9) return 'Points Budget Critical';
    if (usedBudgetPercent >= 0.7) return 'Points Budget High';
    return 'Points Budget Healthy';
  }

  Color get budgetStatusColor {
    if (remainingBudget == 0 || selected.length >= ScoringSystem.maxTeamSize) return Colors.red;
    if (selected.length + substitutes.length >= ScoringSystem.totalMaxTeamSize) return Colors.red;
    if (usedBudgetPercent >= 0.9) return Colors.orange;
    if (usedBudgetPercent >= 0.7) return Colors.yellow;
    return Colors.green;
  }

  // Formation validation using points system
  bool get isValidFormation {
    final gkCount = selected.where((p) => p.position == 'GK').length;
    final defCount = selected.where((p) => p.position == 'DEF').length;
    final midCount = selected.where((p) => p.position == 'MID').length;
    final fwdCount = selected.where((p) => p.position == 'FWD').length;
    
    return ScoringSystem.isValidFormation(
      goalkeeperCount: gkCount,
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }

  String get formationDisplay {
    if (!isValidFormation) return 'Invalid Formation';
    
    final defCount = selected.where((p) => p.position == 'DEF').length;
    final midCount = selected.where((p) => p.position == 'MID').length;
    final fwdCount = selected.where((p) => p.position == 'FWD').length;
    
    return ScoringSystem.getFormationDisplay(
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }

  // Team statistics
  double get averagePlayerPoints => selected.isEmpty ? 0.0 : usedBudget / selected.length;
  int get totalTeamPoints => usedBudget;
  
  // Points tier distribution
  Map<String, int> get pointsTierDistribution {
    final distribution = <String, int>{};
    for (final player in selected) {
      final tier = player.pointsTier;
      distribution[tier] = (distribution[tier] ?? 0) + 1;
    }
    return distribution;
  }

  @override
  void onInit() {
    super.onInit();
    
    // Initialize drafting points controller
    _draftingController = Get.find<DraftingPointsController>();
    
    _restoreFromStorage();
    _restoreFormationFromStorage();
    _restoreCoachFromStorage();
    _restoreTeamNameFromStorage();
    
    // Initialize team state
    _initializeTeamState();
    
    // Persist on every change
    ever<List<PremierLeaguePlayer>>(selected, (_) => _persistToStorage());
    ever<List<PremierLeaguePlayer>>(substitutes, (_) => _persistToStorage());
    ever<Formation?>(selectedFormation, (_) => _persistFormationToStorage());
    ever<Coach?>(selectedCoach, (_) => _persistCoachToStorage());
    ever<String>(teamName, (_) => _persistTeamNameToStorage());
  }

  // Initialize team state on startup
  Future<void> _initializeTeamState() async {
    try {
      await loadGeneralFantasyTeam();
      debugPrint('✅ TeamController: Team state initialized');
    } catch (e) {
      debugPrint('❌ TeamController: Error initializing team state: $e');
    }
  }

  // Validate team integrity - ensure all players are from the same team
  bool validateTeamIntegrity(String? expectedTeamId) {
    if (expectedTeamId == null) {
      // For general team building, allow mixed teams
      return true;
    }
    
    // Check if all selected players are from the same team
    for (final player in selected) {
      if (player.teamId != expectedTeamId) {
        debugPrint('❌ TeamController: Team integrity violation - player ${player.name} is from team ${player.teamId}, expected ${expectedTeamId}');
        return false;
      }
    }
    
    // Check substitutes as well
    for (final player in substitutes) {
      if (player.teamId != expectedTeamId) {
        debugPrint('❌ TeamController: Team integrity violation - substitute ${player.name} is from team ${player.teamId}, expected ${expectedTeamId}');
        return false;
      }
    }
    
    debugPrint('✅ TeamController: Team integrity validated - all players from team $expectedTeamId');
    return true;
  }

  // Get the team ID of the current team (returns null if mixed teams)
  String? getCurrentTeamId() {
    if (selected.isEmpty) return null;
    
    final firstTeamId = selected.first.teamId;
    
    // Check if all players are from the same team
    for (final player in selected) {
      if (player.teamId != firstTeamId) {
        return null; // Mixed teams
      }
    }
    
    // Check substitutes as well
    for (final player in substitutes) {
      if (player.teamId != firstTeamId) {
        return null; // Mixed teams
      }
    }
    
    return firstTeamId;
  }

  bool isInTeam(String playerId) => selected.any((p) => p.id == playerId);
  bool isInSubstitutes(String playerId) => substitutes.any((p) => p.id == playerId);
  bool isInAnyTeam(String playerId) => isInTeam(playerId) || isInSubstitutes(playerId);

  Future<void> addPlayer(PremierLeaguePlayer player) async {
    // Prevent concurrent player operations
    if (isPlayerOperationLoading.value) {
      print('TeamController: Player operation already in progress');
      return;
    }
    
    isPlayerOperationLoading.value = true;
    
    try {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (isInTeam(player.id) || isInSubstitutes(player.id)) return;
    
    // Check team integrity - prevent adding players from different teams
    final currentTeamId = getCurrentTeamId();
    if (currentTeamId != null && player.teamId != currentTeamId) {
      Get.snackbar(
        'Different Team Player',
        'You can only select players from ${player.teamName}. Clear your team first to select players from a different team.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
      debugPrint('❌ TeamController: Cannot add player ${player.name} from team ${player.teamId} to team $currentTeamId');
      return;
    }
    
    // Check if we already have 11 players in starting XI
    if (selected.length >= ScoringSystem.maxTeamSize) {
      Get.snackbar(
        'Starting XI Full', 
        'You can only have ${ScoringSystem.maxTeamSize} players in your starting lineup.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    // NEW: Check drafting points instead of hardcoded budget
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    final availablePoints = _draftingController.availableDraftingPoints.value;
    
    if (!_draftingController.canAffordPlayer(playerCost)) {
      Get.snackbar(
        'Insufficient Drafting Points',
        'You need $playerCost drafting points to add ${player.name}. You have $availablePoints drafting points remaining.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
      return;
    }
    
    // Check position limits
    if (!_canAddPlayerToPosition(player.position)) {
      Get.snackbar(
        'Position Limit', 
        'Cannot add more ${player.positionDisplay}s to your team.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    // NEW: Use drafting points before adding player
    final success = await _draftingController.useDraftingPoints(playerCost, player.id);
    if (!success) {
      Get.snackbar(
        'Failed to Use Drafting Points',
        'Could not deduct drafting points. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
      return;
    }
    
    // Add player
    selected.add(player);
    
    // Enhanced snackbar showing remaining positions and drafting points
    String message = '${player.name} (${playerCost} drafting points) added to your starting XI!';
    
    if (selectedFormation.value != null) {
      final remaining = remainingPositions;
      final remainingList = remaining.entries
          .where((entry) => entry.value > 0)
          .map((entry) => '${entry.value} ${entry.key}')
          .join(', ');
      if (remainingList.isNotEmpty) {
        message += '\nRemaining positions: $remainingList';
      }
    }
    
    message += '\nDrafting points remaining: ${_draftingController.availableDraftingPoints.value}';
    
    Get.snackbar(
      'Player Added', 
      message,
      duration: const Duration(milliseconds: 2000),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
    
    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      _updateDraftTeamInfo();
    }
    
    } catch (error) {
      print('TeamController: Error adding player: $error');
      Get.snackbar(
        'Error',
        'Failed to add player: $error',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isPlayerOperationLoading.value = false;
    }
  }

  Future<void> removePlayer(String playerId) async {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final player = selected.firstWhere((p) => p.id == playerId);
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    
    // NEW: Refund drafting points before removing player
    final success = await _draftingController.refundDraftingPoints(playerCost, player.id);
    if (!success) {
      Get.snackbar(
        'Failed to Refund Drafting Points',
        'Could not refund drafting points. Player not removed.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
      return;
    }
    
    selected.removeWhere((p) => p.id == playerId);
    
    Get.snackbar(
      'Player Removed', 
      '${player.name} (${playerCost} drafting points) removed from your starting XI.\nDrafting points refunded: ${_draftingController.availableDraftingPoints.value} remaining.', 
      duration: const Duration(milliseconds: 1500),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
    
    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      _updateDraftTeamInfo();
    }
  }

  Future<void> addSubstitute(PremierLeaguePlayer player) async {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (isInAnyTeam(player.id)) return;
    
    // Check if we already have max substitutes
    if (substitutes.length >= ScoringSystem.maxSubstitutes) {
      Get.snackbar(
        'Substitutes Full', 
        'You can only have ${ScoringSystem.maxSubstitutes} substitute players.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    // NEW: Check drafting points instead of hardcoded budget
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    final availablePoints = _draftingController.availableDraftingPoints.value;
    
    if (!_draftingController.canAffordPlayer(playerCost)) {
      Get.snackbar(
        'Insufficient Drafting Points',
        'You need $playerCost drafting points to add ${player.name}. You have $availablePoints drafting points remaining.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
      return;
    }
    
    // NEW: Use drafting points before adding substitute
    final success = await _draftingController.useDraftingPoints(playerCost, player.id);
    if (!success) {
      Get.snackbar(
        'Failed to Use Drafting Points',
        'Could not deduct drafting points. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
      return;
    }
    
    substitutes.add(player);
    Get.snackbar(
      'Substitute Added', 
      '${player.name} (${playerCost} drafting points) added to your substitutes!\nDrafting points remaining: ${_draftingController.availableDraftingPoints.value}', 
      duration: const Duration(milliseconds: 1500),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
    
    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      _updateDraftTeamInfo();
    }
  }

  Future<void> removeSubstitute(String playerId) async {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final player = substitutes.firstWhere((p) => p.id == playerId);
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    
    // NEW: Refund drafting points before removing substitute
    final success = await _draftingController.refundDraftingPoints(playerCost, player.id);
    if (!success) {
      Get.snackbar(
        'Failed to Refund Drafting Points',
        'Could not refund drafting points. Substitute not removed.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
      return;
    }
    
    substitutes.removeWhere((p) => p.id == playerId);
    
    Get.snackbar(
      'Substitute Removed', 
      '${player.name} (${playerCost} drafting points) removed from your substitutes.\nDrafting points refunded: ${_draftingController.availableDraftingPoints.value} remaining.', 
      duration: const Duration(milliseconds: 1500),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
    
    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      _updateDraftTeamInfo();
    }
  }

  /// Swap a player between starting XI and substitutes
  void substitutePlayer(String playerId, {required bool toStartingXI}) {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (toStartingXI) {
      // Move from substitutes to starting XI
      final player = substitutes.firstWhere((p) => p.id == playerId);
      
      // Check if we can add to starting XI (formation constraints)
      if (!canAddPlayerToPosition(player.position)) {
        Get.snackbar(
          'Cannot Promote Player',
          'Position ${player.position} is full in your starting XI.',
          duration: const Duration(milliseconds: 1000),
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
        return;
      }
      
      // Remove from substitutes and add to starting XI
      substitutes.removeWhere((p) => p.id == playerId);
      selected.add(player);
      
      Get.snackbar(
        'Player Promoted',
        '${player.name} moved from substitutes to starting XI!',
        duration: const Duration(milliseconds: 1000),
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } else {
      // Move from starting XI to substitutes
      final player = selected.firstWhere((p) => p.id == playerId);
      
      // Remove from starting XI and add to substitutes
      selected.removeWhere((p) => p.id == playerId);
      substitutes.add(player);
      
      Get.snackbar(
        'Player Demoted',
        '${player.name} moved from starting XI to substitutes!',
        duration: const Duration(milliseconds: 1000),
        backgroundColor: Colors.blue,
        colorText: Colors.white,
      );
    }
  }

  /// Perform a substitution: swap a starting XI player with a substitute
  void performSubstitution(String startingXIPlayerId, String substitutePlayerId) {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final startingXIPlayer = selected.firstWhere((p) => p.id == startingXIPlayerId);
    final substitutePlayer = substitutes.firstWhere((p) => p.id == substitutePlayerId);
    
    // Check if positions are compatible
    if (startingXIPlayer.position != substitutePlayer.position) {
      Get.snackbar(
        'Position Mismatch',
        'Can only substitute players of the same position.',
        duration: const Duration(milliseconds: 1000),
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }
    
    // Perform the swap
    selected.removeWhere((p) => p.id == startingXIPlayerId);
    substitutes.removeWhere((p) => p.id == substitutePlayerId);
    
    selected.add(substitutePlayer);
    substitutes.add(startingXIPlayer);
    
    Get.snackbar(
      'Substitution Made',
      '${substitutePlayer.name} ↔ ${startingXIPlayer.name}',
      duration: const Duration(milliseconds: 1000),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  // Add a flag to prevent concurrent clear operations
  bool _isClearingTeam = false;
  
  // Loading state for UI
  final RxBool isLoading = false.obs;
  
  // Loading state for player operations to prevent race conditions
  final RxBool isPlayerOperationLoading = false.obs;

  Future<void> clearTeam() async {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }
    
    // Prevent concurrent clear operations
    if (_isClearingTeam) {
      print('TeamController: Clear team operation already in progress');
      return;
    }
    
    _isClearingTeam = true;
    isLoading.value = true;
    
    try {
      // Refund drafting points for all players (starting XI + substitutes) before clearing
      final allPlayers = [...selected, ...substitutes];
      if (allPlayers.isNotEmpty) {
        print('TeamController: Starting to clear ${selected.length} starting XI + ${substitutes.length} substitutes');
        
        // Calculate total points to refund
        int totalPointsToRefund = 0;
        final playersToRefund = <Map<String, dynamic>>[];
        
        // Refund starting XI players
        for (final player in selected) {
          final playerCost = ScoringSystem.getPlayerCost(player.position);
          totalPointsToRefund += playerCost;
          playersToRefund.add({
            'playerId': player.id,
            'playerName': player.name,
            'cost': playerCost,
          });
        }
        
        // Refund substitute players
        for (final player in substitutes) {
          final playerCost = ScoringSystem.getPlayerCost(player.position);
          totalPointsToRefund += playerCost;
          playersToRefund.add({
            'playerId': player.id,
            'playerName': player.name,
            'cost': playerCost,
          });
        }
        
        print('TeamController: Total points to refund: $totalPointsToRefund (${selected.length} starting XI + ${substitutes.length} substitutes)');
        
        // Call backend bulk refund endpoint
        final success = await _draftingController.refundAllDraftingPoints(playersToRefund);
        
        if (success) {
          Get.snackbar(
            'Team Cleared', 
            'All players removed and $totalPointsToRefund drafting points refunded.',
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: const Duration(seconds: 2),
          );
        } else {
          Get.snackbar(
            'Refund Failed', 
            'Team cleared but drafting points refund failed. Please contact support.',
            backgroundColor: Colors.red,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );
        }
      }
      
      // Clear the team (both starting XI and substitutes)
      selected.clear();
      substitutes.clear();
      print('TeamController: Team cleared successfully');
      
    } catch (error) {
      print('TeamController: Error clearing team: $error');
      Get.snackbar(
        'Error', 
        'Failed to clear team: $error',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    } finally {
      _isClearingTeam = false;
      isLoading.value = false;
    }
  }

  /// Clear all team data and reset to clean state
  Future<void> clearAllTeamData() async {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    // Refund drafting points for all players (starting XI + substitutes) before clearing
    final allPlayers = [...selected, ...substitutes];
    if (allPlayers.isNotEmpty) {
      print('TeamController: Refunding drafting points for ${selected.length} starting XI + ${substitutes.length} substitutes in clearAllTeamData');
      
      // Calculate total points to refund
      int totalPointsToRefund = 0;
      final playersToRefund = <Map<String, dynamic>>[];
      
      // Refund starting XI players
      for (final player in selected) {
        final playerCost = ScoringSystem.getPlayerCost(player.position);
        totalPointsToRefund += playerCost;
        playersToRefund.add({
          'playerId': player.id,
          'playerName': player.name,
          'cost': playerCost,
        });
      }
      
      // Refund substitute players
      for (final player in substitutes) {
        final playerCost = ScoringSystem.getPlayerCost(player.position);
        totalPointsToRefund += playerCost;
        playersToRefund.add({
          'playerId': player.id,
          'playerName': player.name,
          'cost': playerCost,
        });
      }
      
      print('TeamController: Total points to refund in clearAllTeamData: $totalPointsToRefund (${selected.length} starting XI + ${substitutes.length} substitutes)');
      
      // Call backend bulk refund endpoint
      final refundSuccess = await _draftingController.refundAllDraftingPoints(playersToRefund);
      
      if (refundSuccess) {
        print('TeamController: Successfully refunded $totalPointsToRefund drafting points in clearAllTeamData');
        Get.snackbar(
          'Team Cleared', 
          'All team data cleared and $totalPointsToRefund drafting points refunded.',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        print('TeamController: Warning - Failed to refund drafting points in clearAllTeamData, but continuing with team clearing');
        Get.snackbar(
          'Partial Refund', 
          'Team cleared but drafting points refund failed. Please contact support.',
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
    }

    _clearTeamDataInternal();
  }

  // Force clear all team data (used during deletion)
  void forceClearAllTeamData() {
    _clearTeamDataInternal();
  }

  // Clear team data for fresh team building (when switching teams)
  void clearTeamForNewSelection() {
    debugPrint('🔄 TeamController: Clearing team data for new team selection');
    _clearTeamDataInternal();
    hasTeam.value = false; // Reset team state
  }

  // Internal method to clear team data
  void _clearTeamDataInternal() {
    selected.clear();
    substitutes.clear();
    selectedFormation.value = null;
    selectedCoach.value = null;
    teamName.value = 'My Team';
    
    // Clear storage
    _box.remove(_storageKey);
    _box.remove(_formationStorageKey);
    _box.remove(_coachStorageKey);
    _box.remove(_teamNameStorageKey);
    
    print('Team data cleared successfully');
  }

  // Team naming functionality
  void setTeamName(String name) {
    if (name.trim().isEmpty) {
      Get.snackbar(
        'Invalid Name', 
        'Team name cannot be empty.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    if (name.length > 30) {
      Get.snackbar(
        'Name Too Long', 
        'Team name must be 30 characters or less.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }
    
    teamName.value = name.trim();
    Get.snackbar(
      'Team Named', 
      'Team name updated to: ${teamName.value}',
      duration: const Duration(milliseconds: 1500),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  // Formation management
  void selectFormation(Formation formation) {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    selectedFormation.value = formation;
  }

  Formation? get currentFormation => selectedFormation.value;

  // Coach management
  void selectCoach(Coach coach) {
    // Check if in view mode
    if (isViewMode.value) {
      Get.snackbar(
        'View Mode', 
        'You can only view your team during non-drafting periods.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    selectedCoach.value = coach;
  }

  Coach? get currentCoach => selectedCoach.value;

  // Get remaining positions based on effective formation (selected or default)
  Map<String, int> get remainingPositions {
    final formation = effectiveFormation;
    final current = <String, int>{};
    
    for (final player in selected) {
      current[player.position] = (current[player.position] ?? 0) + 1;
    }
    
    final remaining = <String, int>{};
    for (final entry in formation.positions.entries) {
      final remainingCount = (entry.value - (current[entry.key] ?? 0)).clamp(0, entry.value);
      if (remainingCount > 0) {
        remaining[entry.key] = remainingCount;
      }
    }
    
    return remaining;
  }

  // Get filled positions based on effective formation (selected or default)
  Map<String, int> get filledPositions {
    final formation = effectiveFormation;
    final current = <String, int>{};
    
    for (final player in selected) {
      current[player.position] = (current[player.position] ?? 0) + 1;
    }
    
    final filled = <String, int>{};
    for (final entry in formation.positions.entries) {
      final filledCount = (current[entry.key] ?? 0).clamp(0, entry.value);
      filled[entry.key] = filledCount;
    }
    
    return filled;
  }

  // Formation progress
  double get formationProgress {
    final formation = effectiveFormation;
    int totalRequired = 0;
    int totalFilled = 0;
    
    for (final entry in formation.positions.entries) {
      totalRequired += entry.value;
      totalFilled += selected.where((p) => p.position == entry.key).length;
    }
    
    return totalRequired > 0 ? totalFilled / totalRequired : 0.0;
  }

  // Check if formation is complete
  bool get isFormationComplete {
    final formation = effectiveFormation;
    for (final entry in formation.positions.entries) {
      final currentCount = selected.where((p) => p.position == entry.key).length;
      if (currentCount != entry.value) return false;
    }
    
    return true;
  }

  // Get formation validation message
  String get formationValidationMessage {
    if (selectedFormation.value == null) return 'Default formation (4-4-2) applied automatically';
    
    if (isFormationComplete) return 'Formation complete! Your team is ready.';
    
    final formation = selectedFormation.value!;
    final issues = <String>[];
    
    for (final entry in formation.positions.entries) {
      final currentCount = selected.where((p) => p.position == entry.key).length;
      if (currentCount < entry.value) {
        final needed = entry.value - currentCount;
        issues.add('Need $needed more ${entry.key}${needed > 1 ? 's' : ''}');
      } else if (currentCount > entry.value) {
        final excess = currentCount - entry.value;
        issues.add('Too many ${entry.key}s (remove $excess)');
      }
    }
    
    if (issues.isEmpty) return 'Formation complete!';
    return issues.join(', ');
  }

  // Get default formation (4-4-2)
  Formation get defaultFormation {
    return Formation(
      id: '4-4-2',
      name: '4-4-2',
      positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
      description: 'Classic balanced formation (default)',
    );
  }

  // Get effective formation (selected or default)
  Formation get effectiveFormation {
    return selectedFormation.value ?? defaultFormation;
  }

  // Get formation status color
  Color get formationStatusColor {
    if (isFormationComplete) return Colors.green;
    if (formationProgress >= 0.7) return Colors.orange;
    return Colors.red;
  }

  bool _canAddPlayerToPosition(String position) {
    final formation = effectiveFormation;
    final currentCount = selected.where((p) => p.position == position).length;
    final maxCount = formation.positions[position] ?? 0;
    
    return currentCount < maxCount;
  }

  // Public method to check if a player can be added to a position
  bool canAddPlayerToPosition(String position) {
    final formation = effectiveFormation;
    final currentCount = selected.where((p) => p.position == position).length;
    final maxCount = formation.positions[position] ?? 0;
    
    return currentCount < maxCount;
  }

  // Get players by position
  List<PremierLeaguePlayer> getPlayersByPosition(String position) {
    return selected.where((p) => p.position == position).toList();
  }

  // Get team value (now in points)
  int get teamValue => usedBudget;

  // Team size getters
  int get startingXISize => selected.length;
  int get substitutesSize => substitutes.length;
  int get totalTeamSize => selected.length + substitutes.length;
  
  // Check if team is full
  bool get isStartingXIFull => selected.length >= ScoringSystem.maxTeamSize;
  bool get isSubstitutesFull => substitutes.length >= ScoringSystem.maxSubstitutes;
  bool get isTeamFull => totalTeamSize >= ScoringSystem.totalMaxTeamSize;

  // Get budget breakdown
  Map<String, dynamic> get budgetBreakdown {
    return {
      'totalBudget': totalBudget,
      'usedBudget': usedBudget,
      'remainingBudget': remainingBudget,
      'usagePercentage': usedBudgetPercent,
      'budgetStatus': budgetStatus,
      'budgetStatusColor': budgetStatusColor,
      'averagePlayerPoints': averagePlayerPoints,
      'pointsTierDistribution': pointsTierDistribution,
      'startingXISize': startingXISize,
      'substitutesSize': substitutesSize,
      'totalTeamSize': totalTeamSize,
      'isStartingXIFull': isStartingXIFull,
      'isSubstitutesFull': isSubstitutesFull,
      'isTeamFull': isTeamFull,
      'isLeagueMode': true,
    };
  }
  
  // Save general fantasy team (without league ID)
  Future<bool> saveGeneralFantasyTeam() async {
    try {
      if (!isFormationComplete) {
        print('❌ TeamController: Cannot save - team formation incomplete');
        return false;
      }

      // Validate team integrity - check if all players are from the same team
      final currentTeamId = getCurrentTeamId();
      if (currentTeamId == null && selected.isNotEmpty) {
        Get.snackbar(
          'Mixed Team Detected',
          'Your team contains players from multiple clubs. Please select players from only one team.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
        );
        print('❌ TeamController: Cannot save - mixed team detected');
        return false;
      }

      final userId = _getCurrentUserId();
      print('🔍 TeamController: Creating team data with userId: $userId');
      
      final teamData = UserTeam(
        userId: userId, // Get actual user ID from auth service
        leagueId: null, // null for general fantasy team
        teamName: teamName.value,
        formation: selectedFormation.value ?? defaultFormation,
        selectedPlayers: selected.map((p) => p.id).toList(),
        substitutes: substitutes.map((p) => p.id).toList(),
        captain: null, // TODO: Implement captain selection
        viceCaptain: null, // TODO: Implement vice-captain selection
        totalTeamValue: usedBudget,
        remainingBudget: remainingBudget,
        lastUpdatedAt: DateTime.now(),
        isComplete: isFormationComplete,
      );
      
      print('🔍 TeamController: Team data created:');
      print('🔍 TeamController: - userId: ${teamData.userId}');
      print('🔍 TeamController: - teamName: ${teamData.teamName}');
      print('🔍 TeamController: - selectedPlayers: ${teamData.selectedPlayers.length}');
      
      final teamJson = teamData.toJson();
      print('🔍 TeamController: Team JSON userId: ${teamJson['userId']}');
      
      final savedTeamData = await _apiService.saveGeneralFantasyTeam(teamJson);
      print('Save result: ${savedTeamData.toString()}');
      
      if (savedTeamData.isNotEmpty) {
        final savedTeam = UserTeam.fromJson(savedTeamData);
        currentSavedTeam.value = savedTeam;
        isViewMode.value = true; // Set to view mode after saving
        hasTeam.value = true; // Update team state
        
        // Clear draft team since we now have a saved team
        await _clearDraftTeamState();
        
        // Don't show snackbar here - let the calling screen handle it
        return true;
      } else {
        // Don't show snackbar here - let the calling screen handle it
        return false;
      }
    } catch (e) {
      // Don't show snackbar here - let the calling screen handle it
      print('❌ TeamController: Error saving team: $e');
      return false;
    }
  }

  // Load general fantasy team
  Future<bool> loadGeneralFantasyTeam() async {
    try {
      final existingTeamData = await _apiService.getGeneralFantasyTeam();
      
      if (existingTeamData.isNotEmpty) {
        final existingTeam = UserTeam.fromJson(existingTeamData);
        // Load team data into controller
        teamName.value = existingTeam.teamName;
        selectedFormation.value = existingTeam.formation;
        selected.clear();
        substitutes.clear();
        
        // Load selected players
        for (final playerId in existingTeam.selectedPlayers) {
          try {
            final service = Get.find<PremierLeagueService>();
            final player = await service.getPlayerDetails(playerId);
            selected.add(player);
          } catch (e) {
            print('Could not load player $playerId: $e');
          }
        }
        
        // Load substitutes
        for (final playerId in existingTeam.substitutes) {
          try {
            final service = Get.find<PremierLeagueService>();
            final player = await service.getPlayerDetails(playerId);
            substitutes.add(player);
          } catch (e) {
            print('Could not load player $playerId: $e');
          }
        }
        
        // Set current saved team
        currentSavedTeam.value = existingTeam;
        isViewMode.value = existingTeam.isComplete;
        hasTeam.value = true; // Update team state
        
        return true;
      } else {
        currentSavedTeam.value = null;
        isViewMode.value = false;
        hasTeam.value = false; // Update team state
        return false;
      }
    } catch (e) {
      print('Error loading general fantasy team: $e');
      return false;
    }
  }

  // Delete general fantasy team
  Future<bool> deleteGeneralFantasyTeam() async {
    try {
      if (currentSavedTeam.value == null) {
        Get.snackbar(
          'No Team', 
          'No general fantasy team to delete.',
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
        return false;
      }

      // Refund drafting points for all selected players before deletion
      if (selected.isNotEmpty) {
        print('TeamController: Refunding drafting points for ${selected.length} players before team deletion');
        
        // Calculate total points to refund
        int totalPointsToRefund = 0;
        final playersToRefund = <Map<String, dynamic>>[];
        
        for (final player in selected) {
          final playerCost = ScoringSystem.getPlayerCost(player.position);
          totalPointsToRefund += playerCost;
          playersToRefund.add({
            'playerId': player.id,
            'playerName': player.name,
            'cost': playerCost,
          });
        }
        
        print('TeamController: Total points to refund: $totalPointsToRefund');
        
        // Call backend bulk refund endpoint
        final refundSuccess = await _draftingController.refundAllDraftingPoints(playersToRefund);
        
        if (refundSuccess) {
          print('TeamController: Successfully refunded $totalPointsToRefund drafting points');
        } else {
          print('TeamController: Warning - Failed to refund drafting points, but continuing with team deletion');
          // Continue with deletion even if refund fails - we don't want to block team deletion
        }
      }

      await _apiService.deleteGeneralFantasyTeam();
      
      // Always clear the team data after deletion attempt
      currentSavedTeam.value = null;
      isViewMode.value = false;
      hasTeam.value = false; // Update team state
      forceClearAllTeamData(); // Force clear regardless of view mode
      
      // Reset to draft state - clear any existing draft and allow new drafting
      await _resetToDraftState();
      
      print('✅ TeamController: General fantasy team deleted successfully');
      return true;
    } catch (e) {
      print('❌ TeamController: Failed to delete general fantasy team: $e');
      return false;
    }
  }

  // Toggle view mode (for testing purposes - in real app this would be controlled by drafting windows)
  void toggleViewMode() {
    isViewMode.value = !isViewMode.value;
    Get.snackbar(
      isViewMode.value ? 'View Mode' : 'Edit Mode', 
      isViewMode.value ? 'Team is now in view-only mode' : 'Team is now in edit mode',
      backgroundColor: isViewMode.value ? Colors.orange : Colors.green,
      colorText: Colors.white,
    );
  }

  // Get budget display (50-point system)
  String get remainingBudgetDisplay {
    return '${remainingBudget} points';
  }

  // Get used budget display (50-point system)
  String get usedBudgetDisplay {
    return '${usedBudget} points';
  }

  void _persistToStorage() {
    final data = {
      'selected': selected.map((p) => p.toJson()).toList(),
      'substitutes': substitutes.map((p) => p.toJson()).toList(),
    };
    _box.write(_storageKey, jsonEncode(data));
  }

  void _restoreFromStorage() {
    final raw = _box.read(_storageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(raw) as Map<String, dynamic>;
        
        // Restore selected players
        if (data['selected'] != null) {
          final List<dynamic> selectedList = data['selected'] as List<dynamic>;
          final players = selectedList.map((e) => PremierLeaguePlayer.fromJson(Map<String, dynamic>.from(e as Map))).toList();
          selected.assignAll(players);
        }
        
        // Restore substitutes
        if (data['substitutes'] != null) {
          final List<dynamic> substitutesList = data['substitutes'] as List<dynamic>;
          final subPlayers = substitutesList.map((e) => PremierLeaguePlayer.fromJson(Map<String, dynamic>.from(e as Map))).toList();
          substitutes.assignAll(subPlayers);
        }
      } catch (_) {
        // ignore corrupted cache
      }
    }
  }

  void _persistFormationToStorage() {
    if (selectedFormation.value != null) {
      final formation = selectedFormation.value!;
      _box.write(_formationStorageKey, jsonEncode(formation.toJson()));
    }
  }

  void _restoreFormationFromStorage() {
    final raw = _box.read(_formationStorageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(raw) as Map<String, dynamic>;
        final formation = Formation.fromJson(data);
        selectedFormation.value = formation;
      } catch (_) {
        // ignore corrupted cache
      }
    }
  }

  void _persistCoachToStorage() {
    if (selectedCoach.value != null) {
      final coach = selectedCoach.value!;
      _box.write(_coachStorageKey, jsonEncode(coach.toJson()));
    }
  }

  void _restoreCoachFromStorage() {
    final raw = _box.read(_coachStorageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(raw) as Map<String, dynamic>;
        final coach = Coach.fromJson(data);
        selectedCoach.value = coach;
      } catch (_) {
        // ignore corrupted cache
      }
    }
  }

  void _persistTeamNameToStorage() {
    _box.write(_teamNameStorageKey, teamName.value);
  }

  void _restoreTeamNameFromStorage() {
    final savedName = _box.read(_teamNameStorageKey);
    if (savedName is String && savedName.isNotEmpty) {
      teamName.value = savedName;
    }
  }

  /// Clear all team data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('🧹 TeamController: Clearing all team data...');
      
      // Clear all reactive variables
      selected.clear();
      substitutes.clear();
      selectedFormation.value = null;
      selectedCoach.value = null;
      teamName.value = 'My Team';
      isViewMode.value = false;
      currentSavedTeam.value = null;
      
      // Clear local storage
      _box.remove(_storageKey);
      _box.remove(_formationStorageKey);
      _box.remove(_coachStorageKey);
      _box.remove(_teamNameStorageKey);
      
      print('✅ TeamController: All team data cleared');
    } catch (e) {
      print('❌ TeamController: Error clearing data: $e');
    }
  }

  // Get current user ID from AuthService
  String _getCurrentUserId() {
    try {
      print('🔍 TeamController: Attempting to get current user ID...');
      final authService = Get.find<AuthService>();
      print('🔍 TeamController: AuthService found: true');
      
      final currentUser = authService.currentUser;
      print('🔍 TeamController: Current user: ${currentUser?.email ?? 'null'}');
      print('🔍 TeamController: User UID: ${currentUser?.uid ?? 'null'}');
      print('🔍 TeamController: Is signed in: ${authService.isSignedIn}');
      
      if (currentUser != null) {
        final userId = currentUser.uid;
        print('✅ TeamController: Using authenticated user ID: $userId');
        return userId;
      } else {
        print('⚠️ TeamController: No authenticated user found, using fallback ID');
        return 'current_user_id'; // Fallback for development/testing
      }
    } catch (e) {
      print('❌ TeamController: Error getting user ID: $e');
      print('❌ TeamController: Error stack trace: ${StackTrace.current}');
      return 'current_user_id'; // Fallback for development/testing
    }
  }

  // ==================== DRAFT TEAM FUNCTIONALITY ====================

  /// Initialize draft team from saved data
  Future<void> initializeDraftTeam() async {
    try {
      // First try to load from Firebase
      final draftTeam = await _loadDraftTeamFromFirebase();
      if (draftTeam != null) {
        // Defer reactive updates to avoid build phase conflicts
        WidgetsBinding.instance.addPostFrameCallback((_) {
          currentDraftTeam.value = draftTeam;
          hasDraftTeam.value = true;
          selectedTeamId.value = draftTeam.teamId;
        });
        
        // Restore team state from draft
        await _restoreFromDraftTeam(draftTeam);
        
        // Update reactive draft team info
        await _updateDraftTeamInfo();
        
        print('✅ Draft team initialized from Firebase: ${draftTeam.teamName}');
      } else {
        // Fallback to local storage
        final localDraftTeam = await DraftTeamService.loadDraftTeam();
        if (localDraftTeam != null) {
          // Defer reactive updates to avoid build phase conflicts
          WidgetsBinding.instance.addPostFrameCallback((_) {
            currentDraftTeam.value = localDraftTeam;
            hasDraftTeam.value = true;
            selectedTeamId.value = localDraftTeam.teamId;
          });
          
          // Restore team state from draft
          await _restoreFromDraftTeam(localDraftTeam);
          
          // Update reactive draft team info
          await _updateDraftTeamInfo();
          
          print('✅ Draft team initialized from local storage: ${localDraftTeam.teamName}');
        } else {
          // Defer reactive updates to avoid build phase conflicts
          WidgetsBinding.instance.addPostFrameCallback((_) {
            hasDraftTeam.value = false;
          });
          print('ℹ️ No draft team found');
        }
      }
    } catch (e) {
      print('❌ Error initializing draft team: $e');
      // Defer reactive updates to avoid build phase conflicts
      WidgetsBinding.instance.addPostFrameCallback((_) {
        hasDraftTeam.value = false;
      });
    }
  }

  /// Auto-save current team state as draft
  Future<void> autoSaveDraftTeam() async {
    try {
      final draftTeam = DraftTeam(
        teamId: selectedTeamId.value,
        teamName: teamName.value,
        selectedPlayerIds: selected.map((p) => p.id).toList(),
        substitutePlayerIds: substitutes.map((p) => p.id).toList(),
        formation: selectedFormation.value,
        coach: selectedCoach.value,
        totalTeamValue: usedBudget,
        remainingBudget: remainingBudget,
        lastSavedAt: DateTime.now(),
        isComplete: _isTeamComplete(),
      );

      // Save to Firebase first
      await _saveDraftTeamToFirebase(draftTeam);
      
      // Also save to local storage as backup
      await DraftTeamService.saveDraftTeam(draftTeam);
      
      currentDraftTeam.value = draftTeam;
      hasDraftTeam.value = true;
      
      // Update reactive draft team info immediately
      await _updateDraftTeamInfo();
      
      print('✅ Draft team auto-saved to Firebase: ${draftTeam.teamName}');
    } catch (e) {
      print('❌ Error auto-saving draft team: $e');
    }
  }

  /// Set the team being drafted from
  void setSelectedTeam(String teamId) {
    selectedTeamId.value = teamId;
    print('✅ Selected team for drafting: $teamId');
  }

  /// Check if user is switching to a different team and clear state if needed
  Future<bool> handleTeamChange(String newTeamId) async {
    final currentTeamId = selectedTeamId.value;
    
    // If no current team or same team, no change needed
    if (currentTeamId == null || currentTeamId == newTeamId) {
      return false;
    }
    
    // User is switching teams - clear all previous state
    print('🔄 TeamController: User switching from team $currentTeamId to $newTeamId');
    
    try {
      // Clear draft team from Firebase and local storage
      await clearDraftTeam();
      
      // Clear all team data
      clearTeamForNewSelection();
      
      // Set new team
      setSelectedTeam(newTeamId);
      
      print('✅ TeamController: Successfully cleared previous team state and set new team');
      return true;
    } catch (e) {
      print('❌ TeamController: Error handling team change: $e');
      return false;
    }
  }

  /// Restore team state from draft team
  Future<void> _restoreFromDraftTeam(DraftTeam draftTeam) async {
    try {
      // Defer reactive updates to avoid build phase conflicts
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Restore basic info
        teamName.value = draftTeam.teamName;
        selectedTeamId.value = draftTeam.teamId;
        
        // Restore formation
        if (draftTeam.formation != null) {
          selectedFormation.value = draftTeam.formation;
        }
        
        // Restore coach
        if (draftTeam.coach != null) {
          selectedCoach.value = draftTeam.coach;
        }
      });
      
      // Restore players (this doesn't trigger reactive updates)
      await _restorePlayersFromDraft(draftTeam);
      
      print('✅ Team state restored from draft');
    } catch (e) {
      print('❌ Error restoring from draft team: $e');
    }
  }

  /// Restore players from draft team
  Future<void> _restorePlayersFromDraft(DraftTeam draftTeam) async {
    try {
      final service = Get.find<PremierLeagueService>();
      
      // Defer reactive updates to avoid build phase conflicts
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Clear current selections
        selected.clear();
        substitutes.clear();
      });
      
      // Load selected players
      for (final playerId in draftTeam.selectedPlayerIds) {
        try {
          final player = await service.getPlayerDetails(playerId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            selected.add(player);
          });
        } catch (e) {
          print('❌ Error loading player $playerId: $e');
        }
      }
      
      // Load substitute players
      for (final playerId in draftTeam.substitutePlayerIds) {
        try {
          final player = await service.getPlayerDetails(playerId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            substitutes.add(player);
          });
        } catch (e) {
          print('❌ Error loading substitute $playerId: $e');
        }
      }
      
      print('✅ Players restored: ${draftTeam.selectedPlayerIds.length} selected, ${draftTeam.substitutePlayerIds.length} substitutes');
    } catch (e) {
      print('❌ Error restoring players from draft: $e');
    }
  }

  /// Check if current team is complete
  bool _isTeamComplete() {
    return selected.length == 11 && 
           selectedFormation.value != null && 
           selectedCoach.value != null &&
           remainingBudget >= 0;
  }

  /// Complete draft team and save as final team
  Future<bool> completeDraftTeam() async {
    try {
      if (!_isTeamComplete()) {
        Get.snackbar(
          'Team Incomplete',
          'Please complete your team before finishing the draft.',
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
        return false;
      }

      // Save as final team
      final success = await saveGeneralFantasyTeam();
      
      if (success) {
        // Clear draft team
        await DraftTeamService.clearDraftTeam();
        currentDraftTeam.value = null;
        hasDraftTeam.value = false;
        selectedTeamId.value = null;
        
        Get.snackbar(
          'Team Complete',
          'Your fantasy team has been saved successfully!',
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        
        return true;
      } else {
        Get.snackbar(
          'Error',
          'Failed to save team. Please try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }
    } catch (e) {
      print('❌ Error completing draft team: $e');
      Get.snackbar(
        'Error',
        'Failed to complete team: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  /// Clear draft team
  Future<void> clearDraftTeam() async {
    try {
      // Clear from Firebase
      await _deleteDraftTeamFromFirebase();
      
      // Clear from local storage
      await DraftTeamService.clearDraftTeam();
      
      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      selectedTeamId.value = null;
      draftTeamInfo.value = null; // Clear reactive draft team info
      
      // Clear current team state (this will handle the refund)
      await clearAllTeamData();
      
      print('✅ Draft team cleared from Firebase and local storage');
    } catch (e) {
      print('❌ Error clearing draft team: $e');
    }
  }

  /// Get draft team status info
  Future<Map<String, dynamic>?> getDraftTeamInfo() async {
    return await DraftTeamService.getDraftTeamInfo();
  }

  /// Update reactive draft team info
  Future<void> _updateDraftTeamInfo() async {
    try {
      final info = await DraftTeamService.getDraftTeamInfo();
      draftTeamInfo.value = info;
    } catch (e) {
      print('❌ Error updating draft team info: $e');
      draftTeamInfo.value = null;
    }
  }

  /// Check if user has incomplete draft
  bool get hasIncompleteDraft {
    return hasDraftTeam.value && 
           currentDraftTeam.value != null && 
           !currentDraftTeam.value!.isComplete;
  }

  /// Get draft completion percentage
  double get draftCompletionPercentage {
    if (currentDraftTeam.value == null) return 0.0;
    return currentDraftTeam.value!.completionPercentage;
  }

  /// Get draft status message
  String get draftStatusMessage {
    if (currentDraftTeam.value == null) return 'No Draft';
    return currentDraftTeam.value!.statusMessage;
  }

  // ==================== FIREBASE API METHODS ====================

  /// Load draft team from Firebase
  Future<DraftTeam?> _loadDraftTeamFromFirebase() async {
    try {
      final response = await _apiService.getDraftTeam();
      if (response == null) {
        return null; // No draft team found
      }
      return DraftTeam.fromJson(response);
    } catch (e) {
      print('❌ Error loading draft team from Firebase: $e');
      return null;
    }
  }

  /// Save draft team to Firebase
  Future<void> _saveDraftTeamToFirebase(DraftTeam draftTeam) async {
    try {
      await _apiService.saveDraftTeam(draftTeam.toJson());
    } catch (e) {
      print('❌ Error saving draft team to Firebase: $e');
      throw e;
    }
  }

  /// Delete draft team from Firebase
  Future<void> _deleteDraftTeamFromFirebase() async {
    try {
      await _apiService.deleteDraftTeam();
    } catch (e) {
      print('❌ Error deleting draft team from Firebase: $e');
      throw e;
    }
  }

  // ==================== STATE MANAGEMENT HELPERS ====================

  /// Clear draft team state when team is saved
  Future<void> _clearDraftTeamState() async {
    try {
      // Clear from Firebase
      await _deleteDraftTeamFromFirebase();
      
      // Clear from local storage
      await DraftTeamService.clearDraftTeam();
      
      // Clear reactive state
      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      selectedTeamId.value = null;
      
      print('✅ Draft team state cleared after team save');
    } catch (e) {
      print('❌ Error clearing draft team state: $e');
    }
  }

  /// Reset to draft state when team is deleted
  Future<void> _resetToDraftState() async {
    try {
      // Clear any existing draft
      await _clearDraftTeamState();
      
      // Reset team building state
      selected.clear();
      substitutes.clear();
      selectedFormation.value = null;
      selectedCoach.value = null;
      teamName.value = 'My Team';
      selectedTeamId.value = null;
      
      // Ensure we're in draft mode
      hasDraftTeam.value = false;
      currentDraftTeam.value = null;
      
      print('✅ Reset to draft state after team deletion');
    } catch (e) {
      print('❌ Error resetting to draft state: $e');
    }
  }
}


