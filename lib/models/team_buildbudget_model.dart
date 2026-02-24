import 'package:flutter/material.dart';

/// Represents the unified points system for the fantasy league
class ScoringSystem {
  // Budget allocation
  static const int leagueBudget = 50; // Budget for team drafting
  static const int maxTeamSize = 11; // Maximum players in starting lineup
  static const int maxSubstitutes =
      5; // Maximum substitute players (Updated to 5)
  static const int totalMaxTeamSize =
      maxTeamSize + maxSubstitutes; // Total team size (16)

  // Position limits for full squad (16 players)
  static const int maxGK = 2;
  static const int maxDEF = 5;
  static const int maxMID = 5;
  static const int maxFWD = 4;

  // Position-based point costs for league system
  static const Map<String, int> positionCosts = {
    'GK': 1, // Goalkeepers: 1 point
    'DEF': 2, // Defenders: 2 points
    'MID': 3, // Midfielders: 3 points
    'FWD': 5, // Forwards: 5 points
  };

  /// Get cost for player position in league system
  static int getPlayerCost(String position) {
    return positionCosts[position] ?? 1;
  }

  /// Calculate total team cost using league position costs
  static int calculateTeamCost(List<dynamic> players) {
    return players.fold(0, (sum, player) {
      if (player is Map<String, dynamic>) {
        return sum + getPlayerCost(player['position'] as String? ?? 'GK');
      } else if (player.hasProperty('position')) {
        return sum + getPlayerCost(player.position);
      }
      return sum + 1; // Default cost
    });
  }

  /// Check if can add player to team with league budget
  static bool canAddPlayerToTeam({
    required List<dynamic> currentTeam,
    required dynamic newPlayer,
    required int remainingBudget,
  }) {
    final newPlayerCost = getPlayerCost(
      newPlayer is Map<String, dynamic>
          ? (newPlayer['position'] as String? ?? 'GK')
          : (newPlayer.position ?? 'GK'),
    );
    return remainingBudget >= newPlayerCost;
  }

  /// Get remaining budget after adding player
  static int getRemainingBudgetAfterAdding({
    required int currentBudget,
    required dynamic player,
  }) {
    final playerCost = getPlayerCost(
      player is Map<String, dynamic>
          ? (player['position'] as String? ?? 'GK')
          : (player.position ?? 'GK'),
    );
    return currentBudget - playerCost;
  }

  /// Check if team formation is valid
  // Note: formation validation is for Starting XI (11 players)
  static bool isValidFormation({
    required int goalkeeperCount,
    required int defenderCount,
    required int midfielderCount,
    required int forwardCount,
  }) {
    return goalkeeperCount == 1 &&
        defenderCount >= 3 &&
        defenderCount <= 5 &&
        midfielderCount >= 3 &&
        midfielderCount <= 5 &&
        forwardCount >= 1 &&
        forwardCount <= 3 &&
        (goalkeeperCount + defenderCount + midfielderCount + forwardCount) ==
            maxTeamSize;
  }

  /// Get formation display string
  static String getFormationDisplay({
    required int defenderCount,
    required int midfielderCount,
    required int forwardCount,
  }) {
    return '$defenderCount-$midfielderCount-$forwardCount';
  }

  /// Validate FULL team composition (16 players)
  static bool isValidTeamComposition({
    required List<dynamic> allPlayers, // Starters + Subs
  }) {
    if (allPlayers.length != totalMaxTeamSize) return false;

    int gk = 0, def = 0, mid = 0, fwd = 0;

    for (final player in allPlayers) {
      final position = player is Map<String, dynamic>
          ? (player['position'] as String? ?? 'GK')
          : (player.position ?? 'GK');

      switch (position) {
        case 'GK':
          gk++;
          break;
        case 'DEF':
          def++;
          break;
        case 'MID':
          mid++;
          break;
        case 'FWD':
          fwd++;
          break;
      }
    }

    return gk == maxGK && def == maxDEF && mid == maxMID && fwd == maxFWD;
  }

  /// Validate team formation with new league cost system (Starting XI)
  static bool isValidTeamFormation({
    required List<dynamic> selectedPlayers, // Only Starting XI
    required int remainingBudget,
  }) {
    // Check if we have exactly 11 players
    if (selectedPlayers.length != maxTeamSize) return false;

    // Check formation validity
    int gkCount = 0, defCount = 0, midCount = 0, fwdCount = 0;

    for (final player in selectedPlayers) {
      final position = player is Map<String, dynamic>
          ? (player['position'] as String? ?? 'GK')
          : (player.position ?? 'GK');

      switch (position) {
        case 'GK':
          gkCount++;
          break;
        case 'DEF':
          defCount++;
          break;
        case 'MID':
          midCount++;
          break;
        case 'FWD':
          fwdCount++;
          break;
      }
    }

    return isValidFormation(
      goalkeeperCount: gkCount,
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }

  /// Get budget breakdown for league system
  static Map<String, dynamic> getBudgetBreakdown({
    required List<dynamic> selectedPlayers,
    required int remainingBudget,
  }) {
    final totalCost = calculateTeamCost(selectedPlayers);
    final usedBudget = leagueBudget - remainingBudget;

    return {
      'totalBudget': leagueBudget,
      'usedBudget': usedBudget,
      'remainingBudget': remainingBudget,
      'usagePercentage': (usedBudget / leagueBudget).clamp(0.0, 1.0),
      'totalCost': totalCost,
      'isValid': totalCost <= leagueBudget,
    };
  }
}

/// Represents a user's budget and team constraints
class UserBudget {
  final int totalBudget;
  final int usedBudget;
  final int remainingBudget;
  final int maxTeamSize;
  final List<String> selectedPlayers;

  const UserBudget({
    required this.totalBudget,
    required this.usedBudget,
    required this.remainingBudget,
    this.maxTeamSize = ScoringSystem.maxTeamSize,
    this.selectedPlayers = const [],
  });

  /// Create budget from player positions using league cost system
  factory UserBudget.fromPlayerPositions({
    required List<String> playerPositions,
    List<String> selectedPlayers = const [],
  }) {
    final usedBudget = playerPositions.fold(
      0,
      (sum, position) => sum + ScoringSystem.getPlayerCost(position),
    );
    final remainingBudget = (ScoringSystem.leagueBudget - usedBudget).clamp(
      0,
      ScoringSystem.leagueBudget,
    );

    return UserBudget(
      totalBudget: ScoringSystem.leagueBudget,
      usedBudget: usedBudget,
      remainingBudget: remainingBudget,
      selectedPlayers: selectedPlayers,
    );
  }

  /// Check if can add player with given position
  bool canAddPlayer(String position) {
    final playerCost = ScoringSystem.getPlayerCost(position);
    return remainingBudget >= playerCost &&
        selectedPlayers.length < maxTeamSize;
  }

  /// Get budget usage percentage
  double get usagePercentage => (usedBudget / totalBudget).clamp(0.0, 1.0);

  /// Get remaining budget percentage
  double get remainingPercentage => 1.0 - usagePercentage;

  /// Check if budget is fully used
  bool get isBudgetFull => remainingBudget == 0;

  /// Check if team is full
  bool get isTeamFull => selectedPlayers.length >= maxTeamSize;

  /// Get budget status
  String get budgetStatus {
    if (isBudgetFull) return 'Budget Full';
    if (isTeamFull) return 'Team Full';
    if (usagePercentage >= 0.9) return 'Budget Critical';
    if (usagePercentage >= 0.7) return 'Budget High';
    return 'Budget Healthy';
  }

  /// Get budget status color
  Color get budgetStatusColor {
    if (isBudgetFull || isTeamFull) return Colors.red;
    if (usagePercentage >= 0.9) return Colors.orange;
    if (usagePercentage >= 0.7) return Colors.yellow;
    return Colors.green;
  }
}
