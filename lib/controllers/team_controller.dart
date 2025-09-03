import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/premier_league_player_model.dart';
import '../models/team_buildbudget_model.dart';
import '../models/formation_model.dart';
import '../models/coach_model.dart';
import '../services/premier_league_service.dart';
import 'package:flutter/material.dart';

import '../controllers/league_controller.dart';

class TeamController extends GetxController {
  static const String _storageKey = 'fantasy_team_selected_players_v3';
  static const String _formationStorageKey = 'fantasy_team_formation_v2';
  static const String _coachStorageKey = 'fantasy_team_coach_v1';
  
  // Budget system (50 points for all team building)
  static const int totalBudget = ScoringSystem.leagueBudget;
  
  // League mode tracking (now always true since we use 50-point system)
  final RxBool isLeagueMode = true.obs;

  final RxList<PremierLeaguePlayer> selected = <PremierLeaguePlayer>[].obs;
  final RxList<PremierLeaguePlayer> substitutes = <PremierLeaguePlayer>[].obs;
  final Rx<Formation?> selectedFormation = Rx<Formation?>(null);
  final Rx<Coach?> selectedCoach = Rx<Coach?>(null);
  final GetStorage _box = GetStorage();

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
    // Persist on every change
    ever<List<PremierLeaguePlayer>>(selected, (_) => _persistToStorage());
    ever<List<PremierLeaguePlayer>>(substitutes, (_) => _persistToStorage());
    ever<Formation?>(selectedFormation, (_) => _persistFormationToStorage());
    ever<Coach?>(selectedCoach, (_) => _persistCoachToStorage());
  }

  bool isInTeam(String playerId) => selected.any((p) => p.id == playerId);
  bool isInSubstitutes(String playerId) => substitutes.any((p) => p.id == playerId);
  bool isInAnyTeam(String playerId) => isInTeam(playerId) || isInSubstitutes(playerId);

  void addPlayer(PremierLeaguePlayer player) {
    if (isInTeam(player.id) || isInSubstitutes(player.id)) return;
    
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
      duration: const Duration(seconds: 3),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void removePlayer(String playerId) {
    final player = selected.firstWhere((p) => p.id == playerId);
    selected.removeWhere((p) => p.id == playerId);
    
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    Get.snackbar(
      'Player Removed', 
      '${player.name} (${playerCost} points) removed from your starting XI.', 
      duration: const Duration(seconds: 2),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
  }

  void addSubstitute(PremierLeaguePlayer player) {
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
      duration: const Duration(seconds: 2),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void removeSubstitute(String playerId) {
    final player = substitutes.firstWhere((p) => p.id == playerId);
    substitutes.removeWhere((p) => p.id == playerId);
    
    final playerCost = ScoringSystem.getPlayerCost(player.position);
    Get.snackbar(
      'Substitute Removed', 
      '${player.name} (${playerCost} points) removed from your substitutes.', 
      duration: const Duration(seconds: 2),
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
  }

  /// Swap a player between starting XI and substitutes
  void substitutePlayer(String playerId, {required bool toStartingXI}) {
    if (toStartingXI) {
      // Move from substitutes to starting XI
      final player = substitutes.firstWhere((p) => p.id == playerId);
      
      // Check if we can add to starting XI (formation constraints)
      if (!canAddPlayerToPosition(player.position)) {
        Get.snackbar(
          'Cannot Promote Player',
          'Position ${player.position} is full in your starting XI.',
          duration: const Duration(seconds: 3),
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
        duration: const Duration(seconds: 2),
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
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.blue,
        colorText: Colors.white,
      );
    }
  }

  /// Perform a substitution: swap a starting XI player with a substitute
  void performSubstitution(String startingXIPlayerId, String substitutePlayerId) {
    final startingXIPlayer = selected.firstWhere((p) => p.id == startingXIPlayerId);
    final substitutePlayer = substitutes.firstWhere((p) => p.id == substitutePlayerId);
    
    // Check if positions are compatible
    if (startingXIPlayer.position != substitutePlayer.position) {
      Get.snackbar(
        'Position Mismatch',
        'Can only substitute players of the same position.',
        duration: const Duration(seconds: 3),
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
      duration: const Duration(seconds: 2),
      backgroundColor: Colors.green,
      colorText: Colors.white,
    );
  }

  void clearTeam() => selected.clear();

  /// Clear all team data and reset to clean state
  void clearAllTeamData() {
    selected.clear();
    substitutes.clear();
    selectedFormation.value = null;
    selectedCoach.value = null;
    
    // Clear storage
    _box.remove(_storageKey);
    _box.remove(_formationStorageKey);
    _box.remove(_coachStorageKey);
    
    print('Team data cleared successfully');
  }

  // Formation management
  void selectFormation(Formation formation) {
    selectedFormation.value = formation;
  }

  Formation? get currentFormation => selectedFormation.value;

  // Coach management
  void selectCoach(Coach coach) {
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

  // Load team for specific league
  Future<void> loadLeagueTeam(String leagueId) async {
    try {
      final leagueController = Get.find<LeagueController>();
      await leagueController.loadLeagueTeam(leagueId);
      
      // If there's an existing team for this league, load it into the team controller
      final existingTeam = leagueController.currentTeam.value;
      if (existingTeam != null) {
        // Load formation
        if (existingTeam.formation != null) {
          selectedFormation.value = existingTeam.formation;
        }
        
        // Load selected players
        if (existingTeam.selectedPlayers.isNotEmpty) {
          // Get player details from the service
          final service = Get.find<PremierLeagueService>();
          final allPlayers = await service.getAllPlayers();
          
          final selectedPlayers = allPlayers.where((p) => 
            existingTeam.selectedPlayers.contains(p.id)
          ).toList();
          
          selected.assignAll(selectedPlayers);
        }
        
        // Load substitutes
        if (existingTeam.substitutes.isNotEmpty) {
          final service = Get.find<PremierLeagueService>();
          final allPlayers = await service.getAllPlayers();
          
          final substitutePlayers = allPlayers.where((p) => 
            existingTeam.substitutes.contains(p.id)
          ).toList();
          
          substitutes.assignAll(substitutePlayers);
        }
      } else {
        // No existing team, clear current data
        clearAllTeamData();
      }
    } catch (e) {
      print('Error loading league team: $e');
      // If there's an error, just clear team data
      clearAllTeamData();
    }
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

}


