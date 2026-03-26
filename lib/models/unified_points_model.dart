/// Unified Points System Data Models
/// These models represent the consolidated points data structure

import 'package:cloud_firestore/cloud_firestore.dart';

/// Points breakdown for different sources
class PointsBreakdown {
  final int teamPerformance;
  final int signupBonus;
  final int draftBonus;
  final int referralPoints;
  final int predictionPoints;

  PointsBreakdown({
    this.teamPerformance = 0,
    this.signupBonus = 0,
    this.draftBonus = 0,
    this.referralPoints = 0,
    this.predictionPoints = 0,
  });

  factory PointsBreakdown.fromMap(Map<String, dynamic> map) {
    // First try to get from pointsBreakdown field
    final breakdown = map['pointsBreakdown'] as Map<String, dynamic>?;

    if (breakdown != null) {
      // Use the structured breakdown data
      return PointsBreakdown(
        teamPerformance: UnifiedUserPoints._toInt(breakdown['teamPerformance']),
        signupBonus: UnifiedUserPoints._toInt(breakdown['signupBonus']),
        draftBonus: UnifiedUserPoints._toInt(breakdown['draftBonus']),
        referralPoints: UnifiedUserPoints._toInt(breakdown['referralPoints']),
        predictionPoints: UnifiedUserPoints._toInt(breakdown['predictionPoints']),
      );
    } else {
      // Fallback: try to get from top-level fields (legacy format)
      return PointsBreakdown(
        teamPerformance: UnifiedUserPoints._toInt(map['teamPerformance']),
        signupBonus: UnifiedUserPoints._toInt(map['signupBonus']),
        draftBonus: UnifiedUserPoints._toInt(map['draftBonus']),
        referralPoints: UnifiedUserPoints._toInt(map['referralPoints']),
        predictionPoints: UnifiedUserPoints._toInt(map['predictionPoints']),
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'teamPerformance': teamPerformance,
      'signupBonus': signupBonus,
      'draftBonus': draftBonus,
      'referralPoints': referralPoints,
      'predictionPoints': predictionPoints,
    };
  }

  /// Get total points from all sources
  int get total =>
      teamPerformance +
      signupBonus +
      draftBonus +
      referralPoints +
      predictionPoints;
}

/// Gameweek-specific points data
class GameweekData {
  final int teamPerformance;
  final int signupBonus;
  final int draftBonus;
  final int referralPoints;
  final int predictionPoints;
  final int? rank;
  final int points; // Total points for this gameweek
  final String? season;
  final DateTime updatedAt;

  GameweekData({
    this.teamPerformance = 0,
    this.signupBonus = 0,
    this.draftBonus = 0,
    this.referralPoints = 0,
    this.predictionPoints = 0,
    this.rank,
    required this.points,
    this.season,
    required this.updatedAt,
  });

  factory GameweekData.fromMap(Map<String, dynamic> map) {
    return GameweekData(
      teamPerformance: UnifiedUserPoints._toInt(map['teamPerformance']),
      signupBonus: UnifiedUserPoints._toInt(map['signupBonus']),
      draftBonus: UnifiedUserPoints._toInt(map['draftBonus']),
      referralPoints: UnifiedUserPoints._toInt(map['referralPoints']),
      predictionPoints: UnifiedUserPoints._toInt(map['predictionPoints']),
      rank: UnifiedUserPoints._toInt(map['rank']),
      points: UnifiedUserPoints._toInt(map['points'] ?? map['total']),
      season: map['season'],
      updatedAt: _parseDateTime(map['updatedAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'teamPerformance': teamPerformance,
      'signupBonus': signupBonus,
      'draftBonus': draftBonus,
      'referralPoints': referralPoints,
      'predictionPoints': predictionPoints,
      'rank': rank,
      'points': points, // Total points for this gameweek
      'season': season,
      'updatedAt': updatedAt,
    };
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }
}

/// Main unified user points model
class UnifiedUserPoints {
  final String userId;
  final int totalPoints;
  final int rank;
  final double percentile;
  final PointsBreakdown breakdown;
  final Map<String, GameweekData> gameweekBreakdown;
  final DateTime lastUpdated;
  final DateTime rankingUpdatedAt;
  final int version;

  UnifiedUserPoints({
    required this.userId,
    required this.totalPoints,
    required this.rank,
    required this.percentile,
    required this.breakdown,
    required this.gameweekBreakdown,
    required this.lastUpdated,
    required this.rankingUpdatedAt,
    required this.version,
  });

  factory UnifiedUserPoints.fromMap(Map<String, dynamic> map) {
    // Parse gameweek breakdown
    final gameweekBreakdownMap = <String, GameweekData>{};
    final gameweekData =
        map['gameweekBreakdown'] as Map<String, dynamic>? ?? {};

    for (final entry in gameweekData.entries) {
      if (entry.value is Map<String, dynamic>) {
        gameweekBreakdownMap[entry.key] = GameweekData.fromMap(
          entry.value as Map<String, dynamic>,
        );
      }
    }

    return UnifiedUserPoints(
      userId: map['userId'] ?? '', // Will be set by the service if empty
      totalPoints: _toInt(map['totalPoints']),
      rank: _toInt(map['rank']),
      percentile: _toDouble(map['percentile']),
      breakdown: PointsBreakdown.fromMap(map),
      gameweekBreakdown: gameweekBreakdownMap,
      lastUpdated: _parseDateTime(map['lastUpdated']) ?? DateTime.now(),
      rankingUpdatedAt:
          _parseDateTime(map['rankingUpdatedAt']) ?? DateTime.now(),
      version: _toInt(map['_version']),
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  Map<String, dynamic> toMap() {
    final gameweekMap = <String, dynamic>{};
    for (final entry in gameweekBreakdown.entries) {
      gameweekMap[entry.key] = entry.value.toMap();
    }

    return {
      'userId': userId,
      'totalPoints': totalPoints,
      'rank': rank,
      'percentile': percentile,
      'pointsBreakdown': breakdown.toMap(),
      'gameweekBreakdown': gameweekMap,
      'lastUpdated': lastUpdated,
      'rankingUpdatedAt': rankingUpdatedAt,
      '_version': version,
    };
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }
}

/// Seasonal ranking model
class SeasonalRanking {
  final String userId;
  final String displayName;
  final String teamName;
  final int totalPoints;
  final int rank;
  final double percentile;
  final DateTime createdAt;

  SeasonalRanking({
    required this.userId,
    required this.displayName,
    required this.teamName,
    required this.totalPoints,
    required this.rank,
    required this.percentile,
    required this.createdAt,
  });

  factory SeasonalRanking.fromMap(Map<String, dynamic> map) {
    return SeasonalRanking(
      userId: map['userId'] ?? '',
      displayName: map['displayName'] ?? 'Unknown User',
      teamName: map['teamName'] ?? 'Unknown Team',
      totalPoints: UnifiedUserPoints._toInt(map['totalPoints']),
      rank: UnifiedUserPoints._toInt(map['rank']),
      percentile: UnifiedUserPoints._toDouble(map['percentile']),
      createdAt: _parseDateTime(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'displayName': displayName,
      'teamName': teamName,
      'totalPoints': totalPoints,
      'rank': rank,
      'percentile': percentile,
      'createdAt': createdAt,
    };
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }
}

/// Gameweek ranking model
class GameweekRanking {
  final String userId;
  final String displayName;
  final String teamName;
  final int gameweekPoints;
  final int gameweek;
  final String season;
  final int rank;
  final PointsBreakdown gameweekBreakdown;

  GameweekRanking({
    required this.userId,
    required this.displayName,
    required this.teamName,
    required this.gameweekPoints,
    required this.gameweek,
    required this.season,
    required this.rank,
    required this.gameweekBreakdown,
  });

  factory GameweekRanking.fromMap(Map<String, dynamic> map) {
    return GameweekRanking(
      userId: map['userId'] ?? '',
      displayName: map['displayName'] ?? 'Unknown User',
      teamName: map['teamName'] ?? 'Unknown Team',
      gameweekPoints: UnifiedUserPoints._toInt(map['gameweekPoints']),
      gameweek: UnifiedUserPoints._toInt(map['gameweek']),
      season: map['season'] ?? '',
      rank: UnifiedUserPoints._toInt(map['rank']),
      gameweekBreakdown: PointsBreakdown.fromMap(
        map['gameweekBreakdown'] ?? {},
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'displayName': displayName,
      'teamName': teamName,
      'gameweekPoints': gameweekPoints,
      'gameweek': gameweek,
      'season': season,
      'rank': rank,
      'gameweekBreakdown': gameweekBreakdown.toMap(),
    };
  }
}

/// Unified points transaction model
class UnifiedPointsTransaction {
  final String id;
  final String userId;
  final String source;
  final int points;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  UnifiedPointsTransaction({
    required this.id,
    required this.userId,
    required this.source,
    required this.points,
    required this.metadata,
    required this.createdAt,
  });

  factory UnifiedPointsTransaction.fromMap(Map<String, dynamic> map) {
    return UnifiedPointsTransaction(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      source: map['source'] ?? '',
      points: UnifiedUserPoints._toInt(map['points']),
      metadata: map['metadata'] as Map<String, dynamic>? ?? {},
      createdAt: _parseDateTime(map['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'source': source,
      'points': points,
      'metadata': metadata,
      'createdAt': createdAt,
    };
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }
}
