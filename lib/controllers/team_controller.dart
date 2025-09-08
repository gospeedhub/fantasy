import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/premier_league_player_model.dart';
import '../models/team_buildbudget_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../models/user_team_model.dart';
import '../services/premier_league_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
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
  
  final GetStorage _box = GetStorage();
  final ApiService _apiService = ApiService();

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

  void addPlayer(PremierLeaguePlayer player) {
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
    
    // Check budget using position-based costs (50-point system)
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    if (remainingBudget < playerCost) {
      Get.snackbar(
        'Budget Limit', 
        'Adding ${player.name} (${playerCost} points) exceeds your remaining budget.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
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
    
    // Add player
    selected.add(player);
    
    // Enhanced snackbar showing remaining positions
    String message = '${player.name} (${playerCost} points) added to your starting XI!';
    
    if (selectedFormation.value != null) {
      final remaining = remainingPositions;
      final remainingList = remaining.entries
          .where((entry) => entry.value > 0)
          .map((entry) => '${entry.value} ${entry.key}')
          .join(', ');
      if (remainingList.isNotEmpty) {
        message += '\nRemaining: $remainingList';
      }
    }
    
    Get.snackbar(
      'Player Added', 
      message,
      duration: const Duration(milliseconds: 1000),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void removePlayer(String playerId) {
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
    selected.removeWhere((p) => p.id == playerId);
    
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    Get.snackbar(
      'Player Removed', 
      '${player.name} (${playerCost} points) removed from your starting XI.', 
      duration: const Duration(milliseconds: 700),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
  }

  void addSubstitute(PremierLeaguePlayer player) {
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
    
    // Check budget using position-based costs
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    if (remainingBudget < playerCost) {
      Get.snackbar(
        'Budget Limit', 
        'Adding ${player.name} (${playerCost} points) exceeds your remaining budget.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }
    
    substitutes.add(player);
    Get.snackbar(
      'Substitute Added', 
      '${player.name} (${playerCost} points) added to your substitutes!', 
      duration: const Duration(milliseconds: 700),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void removeSubstitute(String playerId) {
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
    substitutes.removeWhere((p) => p.id == playerId);
    
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    Get.snackbar(
      'Substitute Removed', 
      '${player.name} (${playerCost} points) removed from your substitutes.', 
      duration: const Duration(milliseconds: 500),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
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

  void clearTeam() {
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
    
    selected.clear();
  }

  /// Clear all team data and reset to clean state
  void clearAllTeamData() {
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

      await _apiService.deleteGeneralFantasyTeam();
      
      // Always clear the team data after deletion attempt
      currentSavedTeam.value = null;
      isViewMode.value = false;
      hasTeam.value = false; // Update team state
      forceClearAllTeamData(); // Force clear regardless of view mode
      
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
}


