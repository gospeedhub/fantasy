import 'package:flutter/material.dart';

/// Player match statistics model
class PlayerMatchStats {
  final int minutes;
  final int goals;
  final int assists;
  final int shotsOnTarget;
  final int keyPasses;
  final bool cleanSheet;
  final int tackles;
  final int blocks;
  final int interceptions;
  final int clearances;
  final int saves;
  final int penaltySaves;
  final int goalsAgainst;
  final int yellowCards;
  final int redCards;

  const PlayerMatchStats({
    this.minutes = 0,
    this.goals = 0,
    this.assists = 0,
    this.shotsOnTarget = 0,
    this.keyPasses = 0,
    this.cleanSheet = false,
    this.tackles = 0,
    this.blocks = 0,
    this.interceptions = 0,
    this.clearances = 0,
    this.saves = 0,
    this.penaltySaves = 0,
    this.goalsAgainst = 0,
    this.yellowCards = 0,
    this.redCards = 0,
  });

  factory PlayerMatchStats.fromJson(Map<String, dynamic> json) {
    return PlayerMatchStats(
      minutes: json['minutes'] ?? 0,
      goals: json['goals'] ?? 0,
      assists: json['assists'] ?? 0,
      shotsOnTarget: json['shotsOnTarget'] ?? 0,
      keyPasses: json['keyPasses'] ?? 0,
      cleanSheet: json['cleanSheet'] ?? false,
      tackles: json['tackles'] ?? 0,
      blocks: json['blocks'] ?? 0,
      interceptions: json['interceptions'] ?? 0,
      clearances: json['clearances'] ?? 0,
      saves: json['saves'] ?? 0,
      penaltySaves: json['penaltySaves'] ?? 0,
      goalsAgainst: json['goalsAgainst'] ?? 0,
      yellowCards: json['yellowCards'] ?? 0,
      redCards: json['redCards'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'minutes': minutes,
      'goals': goals,
      'assists': assists,
      'shotsOnTarget': shotsOnTarget,
      'keyPasses': keyPasses,
      'cleanSheet': cleanSheet,
      'tackles': tackles,
      'blocks': blocks,
      'interceptions': interceptions,
      'clearances': clearances,
      'saves': saves,
      'penaltySaves': penaltySaves,
      'goalsAgainst': goalsAgainst,
      'yellowCards': yellowCards,
      'redCards': redCards,
    };
  }

  /// Check if player is eligible for clean sheet points
  bool get isEligibleForCleanSheet => minutes >= 60 && goalsAgainst == 0;

  /// Get stats as a flat map for scoring
  Map<String, dynamic> get statsForScoring => {
    'minutes': minutes,
    'goals': goals,
    'assists': assists,
    'sot': shotsOnTarget,
    'keyPasses': keyPasses,
    'cleanSheet': cleanSheet,
    'tackles': tackles,
    'blocks': blocks,
    'interceptions': interceptions,
    'clearances': clearances,
    'saves': saves,
    'penaltySaves': penaltySaves,
    'goalsAgainst': goalsAgainst,
    'yellowCards': yellowCards,
    'redCards': redCards,
  };
}

/// Scoring result with breakdown
class ScoringResult {
  final int pointsTotal;
  final Map<String, int> breakdown;

  const ScoringResult({
    required this.pointsTotal,
    required this.breakdown,
  });

  factory ScoringResult.fromJson(Map<String, dynamic> json) {
    return ScoringResult(
      pointsTotal: json['pointsTotal'] ?? 0,
      breakdown: Map<String, int>.from(json['breakdown'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pointsTotal': pointsTotal,
      'breakdown': breakdown,
    };
  }

  /// Get breakdown as formatted string
  String get breakdownString {
    final breakdown = <String>[];
    for (final entry in this.breakdown.entries) {
      if (entry.value != 0) {
        breakdown.add('${entry.key}: ${entry.value > 0 ? '+' : ''}${entry.value}');
      }
    }
    return breakdown.join(', ');
  }

  /// Get top contributing factors
  List<MapEntry<String, int>> get topContributors {
    final contributors = breakdown.entries
        .where((entry) => entry.value != 0)
        .toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    return contributors.take(3).toList();
  }

  /// Check if points are positive
  bool get isPositive => pointsTotal > 0;

  /// Get summary
  Map<String, int> get summary {
    final positive = breakdown.values.where((v) => v > 0).fold(0, (sum, v) => sum + v);
    final negative = breakdown.values.where((v) => v < 0).fold(0, (sum, v) => sum + v);
    return {
      'total': pointsTotal,
      'positive': positive,
      'negative': negative,
      'net': positive + negative,
    };
  }
}

/// Scoring system that implements the Fantasy League Scoring Algorithm
class ScoringSystem {
  // Default scoring configuration
  static const Map<String, dynamic> defaultConfig = {
    "id": "v1.0",
    "enableSOT": true,
    "enableKP": true,
    "enableMinutes": true,
    "points": {
      "goal": {"FWD": 4, "MID": 5, "DEF": 6, "GK": 6},
      "assist": 3,
      "cleanSheet": {"DEF": 4, "GK": 4, "MID": 1},
      "gcPerTwo": -1,
      "savePerThree": 1,
      "penaltySave": 5,
      "yellow": -1,
      "red": -3,
      "minutes": {"under60": 1, "overEqual60": 2}
    },
    "optional": {
      "tackle": 1,
      "block": 1,
      "interception": 1,
      "clearance": 1
    }
  };

  /// Score a player's performance based on stats and ruleset
  static ScoringResult scorePlayer(
    PlayerMatchStats stats,
    String position,
    Map<String, dynamic> ruleset,
  ) {
    final points = ruleset['points'] as Map<String, dynamic>;
    final breakdown = <String, int>{};

    // Goals & assists
    final goalPoints = ((points['goal'] as Map<String, dynamic>)[position] as int) * stats.goals;
    breakdown['goals'] = goalPoints;

    final assistPoints = (points['assist'] as int) * stats.assists;
    breakdown['assists'] = assistPoints;

    // Optional attacking granularity
    if (ruleset['enableSOT'] == true) {
      breakdown['sot'] = stats.shotsOnTarget;
    }
    if (ruleset['enableKP'] == true) {
      breakdown['kp'] = stats.keyPasses;
    }

    // Minutes & clean sheet
    if (ruleset['enableMinutes'] == true) {
      breakdown['minutes'] = stats.minutes >= 60
          ? (points['minutes']['overEqual60'] as int)
          : (stats.minutes > 0 ? (points['minutes']['under60'] as int) : 0);
    }

    if (stats.minutes >= 60 && stats.cleanSheet) {
      if (position == 'DEF' || position == 'GK') {
        breakdown['cleanSheet'] = (points['cleanSheet'][position] as int);
      } else if (position == 'MID') {
        breakdown['cleanSheet'] = (points['cleanSheet']['MID'] as int);
      }
    }

    // Conceded goals (for DEF/GK)
    if (position == 'DEF' || position == 'GK') {
      breakdown['goalsAgainst'] = (stats.goalsAgainst ~/ 2) * (points['gcPerTwo'] as int);
    }

    // Goalkeeper extras
    if (position == 'GK') {
      breakdown['saves'] = (stats.saves ~/ 3) * (points['savePerThree'] as int);
      breakdown['penaltySaves'] = stats.penaltySaves * (points['penaltySave'] as int);
    }

    // Cards
    breakdown['yellow'] = stats.yellowCards * (points['yellow'] as int);
    breakdown['red'] = stats.redCards * (points['red'] as int);

    // Optional defensive granular stats
    if (ruleset['optional'] != null) {
      final optional = ruleset['optional'] as Map<String, dynamic>;
      final defensiveStats = ['tackle', 'block', 'interception', 'clearance'];
      for (final stat in defensiveStats) {
        if (optional[stat] != null) {
          final value = stat == 'tackle'
              ? stats.tackles
              : stat == 'block'
                  ? stats.blocks
                  : stat == 'interception'
                      ? stats.interceptions
                      : stats.clearances;
          breakdown[stat] = value * (optional[stat] as int);
        }
      }
    }

    // Calculate total
    final pointsTotal = breakdown.values.fold(0, (sum, value) => sum + value);

    return ScoringResult(
      pointsTotal: pointsTotal,
      breakdown: breakdown,
    );
  }

  /// Project points for a player (client-side calculation)
  static int projectPoints(
    PlayerMatchStats stats,
    String position,
    Map<String, dynamic> ruleset,
  ) {
    final result = scorePlayer(stats, position, ruleset);
    return result.pointsTotal;
  }

  /// Get position color
  static Color getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange;
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Get position display name
  static String getPositionDisplayName(String position) {
    switch (position) {
      case 'GK':
        return 'Goalkeeper';
      case 'DEF':
        return 'Defender';
      case 'MID':
        return 'Midfielder';
      case 'FWD':
        return 'Forward';
      default:
        return position;
    }
  }

  /// Get points color based on value
  static Color getPointsColor(int points) {
    if (points > 0) return Colors.green;
    if (points < 0) return Colors.red;
    return Colors.grey;
  }

  /// Format points display
  static String formatPoints(int points) {
    if (points > 0) return '+$points';
    return points.toString();
  }

  /// Get scoring breakdown description
  static String getBreakdownDescription(String factor) {
    switch (factor) {
      case 'goals':
        return 'Goals scored';
      case 'assists':
        return 'Assists provided';
      case 'sot':
        return 'Shots on target';
      case 'kp':
        return 'Key passes';
      case 'cleanSheet':
        return 'Clean sheet';
      case 'goalsAgainst':
        return 'Goals conceded';
      case 'saves':
        return 'Saves made';
      case 'penaltySaves':
        return 'Penalty saves';
      case 'yellow':
        return 'Yellow cards';
      case 'red':
        return 'Red cards';
      case 'minutes':
        return 'Minutes played';
      case 'tackle':
        return 'Tackles';
      case 'block':
        return 'Blocks';
      case 'interception':
        return 'Interceptions';
      case 'clearance':
        return 'Clearances';
      default:
        return factor;
    }
  }
}
