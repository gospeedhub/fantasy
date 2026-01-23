import 'package:cloud_firestore/cloud_firestore.dart';

class TeamScore {
  final String userId;
  final int gameweek;
  final String season;
  final String teamName;
  final int totalScore;
  final int startingXIPoints;
  final int benchPoints;
  final int captainPoints;
  final int viceCaptainPoints;
  final String formation;
  final List<PlayerScoreBreakdown> playerBreakdown;
  final DateTime calculatedAt;
  final DateTime updatedAt;

  const TeamScore({
    required this.userId,
    required this.gameweek,
    required this.season,
    required this.teamName,
    required this.totalScore,
    required this.startingXIPoints,
    required this.benchPoints,
    required this.captainPoints,
    required this.viceCaptainPoints,
    required this.formation,
    required this.playerBreakdown,
    required this.calculatedAt,
    required this.updatedAt,
  });

  factory TeamScore.fromJson(Map<String, dynamic> json) {
    return TeamScore(
      userId: json['userId'] as String? ?? '',
      gameweek: json['gameweek'] as int? ?? 0,
      season: json['season'] as String? ?? '',
      teamName: json['teamName'] as String? ?? 'My Team',
      totalScore: json['totalScore'] as int? ?? 0,
      startingXIPoints: json['startingXIPoints'] as int? ?? 0,
      benchPoints: json['benchPoints'] as int? ?? 0,
      captainPoints: json['captainPoints'] as int? ?? 0,
      viceCaptainPoints: json['viceCaptainPoints'] as int? ?? 0,
      formation: json['formation'] as String? ?? 'Unknown',
      playerBreakdown: (json['playerBreakdown'] as List<dynamic>?)
          ?.map((item) => PlayerScoreBreakdown.fromJson(item as Map<String, dynamic>))
          .toList() ?? [],
      calculatedAt: json['calculatedAt'] != null 
          ? _parseDateTime(json['calculatedAt'])
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null 
          ? _parseDateTime(json['updatedAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'gameweek': gameweek,
      'season': season,
      'teamName': teamName,
      'totalScore': totalScore,
      'startingXIPoints': startingXIPoints,
      'benchPoints': benchPoints,
      'captainPoints': captainPoints,
      'viceCaptainPoints': viceCaptainPoints,
      'formation': formation,
      'playerBreakdown': playerBreakdown.map((item) => item.toJson()).toList(),
      'calculatedAt': calculatedAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      return DateTime.parse(value);
    } else if (value is Map<String, dynamic> && value['_seconds'] != null) {
      return DateTime.fromMillisecondsSinceEpoch(value['_seconds'] * 1000);
    }
    return DateTime.now();
  }
}

class PlayerScoreBreakdown {
  final String playerId;
  final String playerName;
  final String position;
  final int points;
  final bool isStarter;
  final bool isCaptain;
  final bool isViceCaptain;

  const PlayerScoreBreakdown({
    required this.playerId,
    required this.playerName,
    required this.position,
    required this.points,
    required this.isStarter,
    required this.isCaptain,
    required this.isViceCaptain,
  });

  factory PlayerScoreBreakdown.fromJson(Map<String, dynamic> json) {
    return PlayerScoreBreakdown(
      playerId: json['playerId'] as String? ?? '',
      playerName: json['playerName'] as String? ?? '',
      position: json['position'] as String? ?? '',
      points: json['points'] as int? ?? 0,
      isStarter: json['isStarter'] as bool? ?? false,
      isCaptain: json['isCaptain'] as bool? ?? false,
      isViceCaptain: json['isViceCaptain'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'playerId': playerId,
      'playerName': playerName,
      'position': position,
      'points': points,
      'isStarter': isStarter,
      'isCaptain': isCaptain,
      'isViceCaptain': isViceCaptain,
    };
  }
}

class SeasonalTeamStats {
  final String userId;
  final String season;
  final int totalPoints;
  final double averagePoints;
  final BestWorstWeek bestWeek;
  final BestWorstWeek worstWeek;
  final int totalGameweeks;
  final double consistency;
  final List<WeeklyScore> scores;

  const SeasonalTeamStats({
    required this.userId,
    required this.season,
    required this.totalPoints,
    required this.averagePoints,
    required this.bestWeek,
    required this.worstWeek,
    required this.totalGameweeks,
    required this.consistency,
    required this.scores,
  });

  factory SeasonalTeamStats.fromJson(Map<String, dynamic> json) {
    return SeasonalTeamStats(
      userId: json['userId'] as String? ?? '',
      season: json['season'] as String? ?? '',
      totalPoints: json['totalPoints'] as int? ?? 0,
      averagePoints: (json['averagePoints'] as num?)?.toDouble() ?? 0.0,
      bestWeek: BestWorstWeek.fromJson(json['bestWeek'] as Map<String, dynamic>? ?? {}),
      worstWeek: BestWorstWeek.fromJson(json['worstWeek'] as Map<String, dynamic>? ?? {}),
      totalGameweeks: json['totalGameweeks'] as int? ?? 0,
      consistency: (json['consistency'] as num?)?.toDouble() ?? 0.0,
      scores: (json['scores'] as List<dynamic>?)
          ?.map((item) => WeeklyScore.fromJson(item as Map<String, dynamic>))
          .toList() ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'season': season,
      'totalPoints': totalPoints,
      'averagePoints': averagePoints,
      'bestWeek': bestWeek.toJson(),
      'worstWeek': worstWeek.toJson(),
      'totalGameweeks': totalGameweeks,
      'consistency': consistency,
      'scores': scores.map((item) => item.toJson()).toList(),
    };
  }
}

class BestWorstWeek {
  final int gameweek;
  final int points;

  const BestWorstWeek({
    required this.gameweek,
    required this.points,
  });

  factory BestWorstWeek.fromJson(Map<String, dynamic> json) {
    return BestWorstWeek(
      gameweek: json['gameweek'] as int? ?? 0,
      points: json['points'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gameweek': gameweek,
      'points': points,
    };
  }
}

class WeeklyScore {
  final int gameweek;
  final int totalScore;
  final int startingXIPoints;
  final int benchPoints;

  const WeeklyScore({
    required this.gameweek,
    required this.totalScore,
    required this.startingXIPoints,
    required this.benchPoints,
  });

  factory WeeklyScore.fromJson(Map<String, dynamic> json) {
    return WeeklyScore(
      gameweek: json['gameweek'] as int? ?? 0,
      totalScore: json['totalScore'] as int? ?? 0,
      startingXIPoints: json['startingXIPoints'] as int? ?? 0,
      benchPoints: json['benchPoints'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gameweek': gameweek,
      'totalScore': totalScore,
      'startingXIPoints': startingXIPoints,
      'benchPoints': benchPoints,
    };
  }
}

class TeamLeaderboardEntry {
  final String userId;
  final String teamName;
  final int totalPoints;
  final int gameweeks;
  final double averagePoints;
  final int rank;
  final List<WeeklyScore> scores;

  const TeamLeaderboardEntry({
    required this.userId,
    required this.teamName,
    required this.totalPoints,
    required this.gameweeks,
    required this.averagePoints,
    required this.rank,
    required this.scores,
  });

  factory TeamLeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return TeamLeaderboardEntry(
      userId: json['userId'] as String? ?? '',
      teamName: json['teamName'] as String? ?? '',
      totalPoints: json['totalPoints'] as int? ?? 0,
      gameweeks: json['gameweeks'] as int? ?? 0,
      averagePoints: (json['averagePoints'] as num?)?.toDouble() ?? 0.0,
      rank: json['rank'] as int? ?? 0,
      scores: (json['scores'] as List<dynamic>?)
          ?.map((item) => WeeklyScore.fromJson(item as Map<String, dynamic>))
          .toList() ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'teamName': teamName,
      'totalPoints': totalPoints,
      'gameweeks': gameweeks,
      'averagePoints': averagePoints,
      'rank': rank,
      'scores': scores.map((item) => item.toJson()).toList(),
    };
  }
}
