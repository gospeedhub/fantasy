import 'package:flutter/material.dart';

/// Represents the unified points system for the fantasy league
class ScoringSystem {
  // Budget allocation
  static const int leagueBudget = 50; // Budget for team drafting
  static const int maxTeamSize = 11; // Maximum players in starting lineup
  static const int maxSubstitutes = 6; // Maximum substitute players
  static const int totalMaxTeamSize = maxTeamSize + maxSubstitutes; // Total team size including substitutes
  
  // Position-based point costs for league system
  static const Map<String, int> positionCosts = {
    'GK': 1,    // Goalkeepers: 1 point
    'DEF': 2,   // Defenders: 2 points
    'MID': 3,   // Midfielders: 3 points
    'FWD': 5,   // Forwards: 5 points
  };
  
  // Point multipliers for different player positions
  static const Map<String, double> positionMultipliers = {
    'GK': 1.0,    // Goalkeepers: standard points
    'DEF': 1.2,   // Defenders: slightly higher value (clean sheets, assists)
    'MID': 1.5,   // Midfielders: highest value (goals, assists, clean sheets)
    'FWD': 1.3,   // Forwards: high value (goals, assists)
  };

  // Point ranges for different player tiers
  static const Map<String, Map<String, int>> pointRanges = {
    'GK': {
      'min': 15,
      'max': 85,
      'elite': 70,
      'premium': 55,
      'standard': 40,
      'budget': 25,
    },
    'DEF': {
      'min': 20,
      'max': 90,
      'elite': 75,
      'premium': 60,
      'standard': 45,
      'budget': 30,
    },
    'MID': {
      'min': 25,
      'max': 95,
      'elite': 80,
      'premium': 65,
      'standard': 50,
      'budget': 35,
    },
    'FWD': {
      'min': 30,
      'max': 100,
      'elite': 85,
      'premium': 70,
      'standard': 55,
      'budget': 40,
    },
  };

  // Bonus points for special achievements
  static const Map<String, int> achievementBonuses = {
    'captain': 50,        // Captain bonus
    'vice_captain': 25,   // Vice-captain bonus
    'triple_captain': 100, // Triple captain bonus
    'bench_boost': 30,    // Bench boost bonus
    'free_hit': 20,       // Free hit bonus
    'wildcard': 40,       // Wildcard bonus
  };

  // Weekly performance bonuses
  static const Map<String, int> performanceBonuses = {
    'clean_sheet': 15,    // Clean sheet bonus
    'assist': 10,         // Assist bonus
    'goal': 20,           // Goal bonus
    'penalty_save': 25,   // Penalty save bonus
    'man_of_match': 30,   // Man of the match bonus
  };

  /// Calculate player points based on position and performance
  static int calculatePlayerPoints({
    required String position,
    required int basePoints,
    required Map<String, dynamic> stats,
    required int form,
    required bool isInjured,
  }) {
    if (isInjured) {
      return (basePoints * 0.5).round(); // Injured players get reduced points
    }

    double multiplier = positionMultipliers[position] ?? 1.0;
    int calculatedPoints = (basePoints * multiplier).round();

    // Apply performance bonuses
    int bonusPoints = 0;
    
    // Goals bonus
    if (stats['goals'] != null) {
      bonusPoints += (stats['goals'] as int) * performanceBonuses['goal']!;
    }
    
    // Assists bonus
    if (stats['assists'] != null) {
      bonusPoints += (stats['assists'] as int) * performanceBonuses['assist']!;
    }
    
    // Clean sheets bonus (for GK and DEF)
    if ((position == 'GK' || position == 'DEF') && 
        stats['cleanSheets'] != null && 
        stats['cleanSheets'] as int > 0) {
      bonusPoints += performanceBonuses['clean_sheet']!;
    }

    // Form bonus (0-10 scale)
    int formBonus = (form - 5) * 2; // -10 to +10 points based on form
    
    calculatedPoints += bonusPoints + formBonus;
    
    // Ensure points stay within position range
    final range = pointRanges[position];
    if (range != null) {
      return calculatedPoints.clamp(range['min']!, range['max']!);
    }
    
    return calculatedPoints.clamp(10, 100);
  }

  /// Get point tier information
  static String getPointTier(int points) {
    if (points >= 90) return 'Legendary';
    if (points >= 80) return 'Elite';
    if (points >= 70) return 'Premium';
    if (points >= 60) return 'Standard';
    if (points >= 50) return 'Budget';
    return 'Basic';
  }

  /// Get point color based on tier
  static Color getPointColor(int points) {
    if (points >= 90) return Colors.purple;
    if (points >= 80) return Colors.red;
    if (points >= 70) return Colors.orange;
    if (points >= 60) return Colors.blue;
    if (points >= 50) return Colors.green;
    return Colors.grey;
  }

  /// Get point tier color with opacity
  static Color getPointColorWithOpacity(int points, double opacity) {
    return getPointColor(points).withOpacity(opacity);
  }

  /// Format points display
  static String formatPoints(int points) {
    return '$points';
  }

  /// Format budget display
  static String formatBudget(int budget) {
    if (budget >= 1000) {
      return '${(budget / 1000).toStringAsFixed(1)}k';
    }
    return '$budget';
  }

  /// Calculate team value from player points
  static int calculateTeamValue(List<int> playerPoints) {
    return playerPoints.fold(0, (sum, points) => sum + points);
  }

  /// Check if team formation is valid
  static bool isValidFormation({
    required int goalkeeperCount,
    required int defenderCount,
    required int midfielderCount,
    required int forwardCount,
  }) {
    return goalkeeperCount == 1 && 
           defenderCount >= 3 && defenderCount <= 5 &&
           midfielderCount >= 3 && midfielderCount <= 6 &&
           forwardCount >= 1 && forwardCount <= 3 &&
           (goalkeeperCount + defenderCount + midfielderCount + forwardCount) == maxTeamSize;
  }

  /// Get formation display string
  static String getFormationDisplay({
    required int defenderCount,
    required int midfielderCount,
    required int forwardCount,
  }) {
    return '$defenderCount-$midfielderCount-$forwardCount';
  }

  // ===== LEAGUE SYSTEM METHODS =====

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
    final newPlayerCost = getPlayerCost(newPlayer is Map<String, dynamic> 
        ? (newPlayer['position'] as String? ?? 'GK')
        : (newPlayer.position ?? 'GK'));
    return remainingBudget >= newPlayerCost;
  }

  /// Get remaining budget after adding player
  static int getRemainingBudgetAfterAdding({
    required int currentBudget,
    required dynamic player,
  }) {
    final playerCost = getPlayerCost(player is Map<String, dynamic> 
        ? (player['position'] as String? ?? 'GK')
        : (player.position ?? 'GK'));
    return currentBudget - playerCost;
  }

  /// Validate team formation with new league cost system
  static bool isValidTeamFormation({
    required List<dynamic> selectedPlayers,
    required int remainingBudget,
  }) {
    // Check if we have exactly 11 players
    if (selectedPlayers.length != maxTeamSize) return false;
    
    // Check if budget is sufficient
    final totalCost = calculateTeamCost(selectedPlayers);
    if (totalCost > leagueBudget) return false;
    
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

  /// Create budget from player points
  factory UserBudget.fromPlayerPoints({
    required int totalBudget,
    required List<int> playerPoints,
    List<String> selectedPlayers = const [],
  }) {
    final usedBudget = ScoringSystem.calculateTeamValue(playerPoints);
    final remainingBudget = (totalBudget - usedBudget).clamp(0, totalBudget);
    
    return UserBudget(
      totalBudget: totalBudget,
      usedBudget: usedBudget,
      remainingBudget: remainingBudget,
      selectedPlayers: selectedPlayers,
    );
  }

  /// Check if can add player with given points
  bool canAddPlayer(int playerPoints) {
    return remainingBudget >= playerPoints && 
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
