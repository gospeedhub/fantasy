class SeasonWinnerPrediction {
  final String id;
  final String userId;
  final String predictedTeamId;
  final String predictedTeamName;
  final int? predictedGoals;
  final String? topScorer;
  final int? actualGoals;
  final String? actualTopScorer;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isCorrect;
  final int pointsAwarded;

  const SeasonWinnerPrediction({
    required this.id,
    required this.userId,
    required this.predictedTeamId,
    required this.predictedTeamName,
    this.predictedGoals,
    this.topScorer,
    this.actualGoals,
    this.actualTopScorer,
    required this.createdAt,
    this.updatedAt,
    this.isCorrect = false,
    this.pointsAwarded = 0,
  });

  factory SeasonWinnerPrediction.fromJson(Map<String, dynamic> json) {
    return SeasonWinnerPrediction(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      predictedTeamId: json['predictedTeamId'] as String? ?? '',
      predictedTeamName: json['predictedTeamName'] as String? ?? '',
      predictedGoals: json['predictedGoals'] as int?,
      topScorer: json['topScorer'] as String?,
      actualGoals: json['actualGoals'] as int?,
      actualTopScorer: json['actualTopScorer'] as String?,
      createdAt: json['createdAt'] != null
          ? (json['createdAt'] is Map<String, dynamic>
                ? DateTime.fromMillisecondsSinceEpoch(
                    ((json['createdAt']['_seconds'] as int?) ??
                            (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                        1000 +
                        (((json['createdAt']['_nanoseconds'] as int?) ?? 0) /
                                1000000)
                            .round(),
                  )
                : DateTime.parse(json['createdAt'] as String))
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? (json['updatedAt'] is Map<String, dynamic>
                ? DateTime.fromMillisecondsSinceEpoch(
                    ((json['updatedAt']['_seconds'] as int?) ??
                            (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                        1000 +
                        (((json['updatedAt']['_nanoseconds'] as int?) ?? 0) /
                                1000000)
                            .round(),
                  )
                : DateTime.parse(json['updatedAt'] as String))
          : null,
      isCorrect: json['isCorrect'] as bool? ?? false,
      pointsAwarded: json['pointsAwarded'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'predictedTeamId': predictedTeamId,
      'predictedTeamName': predictedTeamName,
      'predictedGoals': predictedGoals,
      'topScorer': topScorer,
      'actualGoals': actualGoals,
      'actualTopScorer': actualTopScorer,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'isCorrect': isCorrect,
      'pointsAwarded': pointsAwarded,
    };
  }

  SeasonWinnerPrediction copyWith({
    String? id,
    String? userId,
    String? predictedTeamId,
    String? predictedTeamName,
    int? predictedGoals,
    String? topScorer,
    int? actualGoals,
    String? actualTopScorer,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isCorrect,
    int? pointsAwarded,
  }) {
    return SeasonWinnerPrediction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      predictedTeamId: predictedTeamId ?? this.predictedTeamId,
      predictedTeamName: predictedTeamName ?? this.predictedTeamName,
      predictedGoals: predictedGoals ?? this.predictedGoals,
      topScorer: topScorer ?? this.topScorer,
      actualGoals: actualGoals ?? this.actualGoals,
      actualTopScorer: actualTopScorer ?? this.actualTopScorer,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isCorrect: isCorrect ?? this.isCorrect,
      pointsAwarded: pointsAwarded ?? this.pointsAwarded,
    );
  }
}

class WeeklyMatchPrediction {
  final String id;
  final String userId;
  final String matchId;
  final String homeTeamId;
  final String homeTeamName;
  final String awayTeamId;
  final String awayTeamName;
  final String predictedResult; // 'HOME_WIN', 'AWAY_WIN', 'DRAW'
  final int? predictedHomeScore;
  final int? predictedAwayScore;
  final DateTime matchKickoff;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isCorrect;
  final int pointsAwarded;
  final String? actualResult;
  final int? actualHomeScore;
  final int? actualAwayScore;

  // Advanced prediction fields
  final Map<String, dynamic>? advancedPredictions;
  final Map<String, double>? predictionOdds;
  final Map<String, int>? predictionConfidence;
  final String? predictionType;

  const WeeklyMatchPrediction({
    required this.id,
    required this.userId,
    required this.matchId,
    required this.homeTeamId,
    required this.homeTeamName,
    required this.awayTeamId,
    required this.awayTeamName,
    required this.predictedResult,
    this.predictedHomeScore,
    this.predictedAwayScore,
    required this.matchKickoff,
    required this.createdAt,
    this.updatedAt,
    this.isCorrect = false,
    this.pointsAwarded = 0,
    this.actualResult,
    this.actualHomeScore,
    this.actualAwayScore,
    this.advancedPredictions,
    this.predictionOdds,
    this.predictionConfidence,
    this.predictionType,
  });

  factory WeeklyMatchPrediction.fromJson(Map<String, dynamic> json) {
    return WeeklyMatchPrediction(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      matchId: json['matchId'] as String? ?? '',
      homeTeamId: json['homeTeamId'] as String? ?? '',
      homeTeamName: json['homeTeamName'] as String? ?? '',
      awayTeamId: json['awayTeamId'] as String? ?? '',
      awayTeamName: json['awayTeamName'] as String? ?? '',
      predictedResult: json['predictedResult'] as String? ?? '',
      predictedHomeScore: json['predictedHomeScore'] as int?,
      predictedAwayScore: json['predictedAwayScore'] as int?,
      matchKickoff: json['matchKickoff'] != null
          ? (json['matchKickoff'] is Map<String, dynamic>
                ? DateTime.fromMillisecondsSinceEpoch(
                    ((json['matchKickoff']['_seconds'] as int?) ??
                            (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                        1000 +
                        (((json['matchKickoff']['_nanoseconds'] as int?) ?? 0) /
                                1000000)
                            .round(),
                  )
                : DateTime.parse(json['matchKickoff'] as String))
          : DateTime.now(),
      createdAt: json['createdAt'] != null
          ? (json['createdAt'] is Map<String, dynamic>
                ? DateTime.fromMillisecondsSinceEpoch(
                    ((json['createdAt']['_seconds'] as int?) ??
                            (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                        1000 +
                        (((json['createdAt']['_nanoseconds'] as int?) ?? 0) /
                                1000000)
                            .round(),
                  )
                : DateTime.parse(json['createdAt'] as String))
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? (json['updatedAt'] is Map<String, dynamic>
                ? DateTime.fromMillisecondsSinceEpoch(
                    ((json['updatedAt']['_seconds'] as int?) ??
                            (DateTime.now().millisecondsSinceEpoch ~/ 1000)) *
                        1000 +
                        (((json['updatedAt']['_nanoseconds'] as int?) ?? 0) /
                                1000000)
                            .round(),
                  )
                : DateTime.parse(json['updatedAt'] as String))
          : null,
      isCorrect: json['isCorrect'] as bool? ?? false,
      pointsAwarded: json['pointsAwarded'] as int? ?? 0,
      actualResult: json['actualResult'] as String?,
      actualHomeScore: json['actualHomeScore'] as int?,
      actualAwayScore: json['actualAwayScore'] as int?,
      advancedPredictions: json['advancedPredictions'] as Map<String, dynamic>?,
      predictionOdds: json['predictionOdds'] != null
          ? (json['predictionOdds'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, (v as num).toDouble()),
            )
          : null,
      predictionConfidence: json['predictionConfidence'] != null
          ? (json['predictionConfidence'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, (v as num).toInt()),
            )
          : null,
      predictionType: json['predictionType'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'matchId': matchId,
      'homeTeamId': homeTeamId,
      'homeTeamName': homeTeamName,
      'awayTeamId': awayTeamId,
      'awayTeamName': awayTeamName,
      'predictedResult': predictedResult,
      'predictedHomeScore': predictedHomeScore,
      'predictedAwayScore': predictedAwayScore,
      'matchKickoff': matchKickoff.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'isCorrect': isCorrect,
      'pointsAwarded': pointsAwarded,
      'actualResult': actualResult,
      'actualHomeScore': actualHomeScore,
      'actualAwayScore': actualAwayScore,
      'advancedPredictions': advancedPredictions,
      'predictionOdds': predictionOdds,
      'predictionConfidence': predictionConfidence,
      'predictionType': predictionType,
    };
  }

  WeeklyMatchPrediction copyWith({
    String? id,
    String? userId,
    String? matchId,
    String? homeTeamId,
    String? homeTeamName,
    String? awayTeamId,
    String? awayTeamName,
    String? predictedResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    DateTime? matchKickoff,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isCorrect,
    int? pointsAwarded,
    String? actualResult,
    int? actualHomeScore,
    int? actualAwayScore,
    Map<String, dynamic>? advancedPredictions,
    Map<String, double>? predictionOdds,
    Map<String, int>? predictionConfidence,
    String? predictionType,
  }) {
    return WeeklyMatchPrediction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      matchId: matchId ?? this.matchId,
      homeTeamId: homeTeamId ?? this.homeTeamId,
      homeTeamName: homeTeamName ?? this.homeTeamName,
      awayTeamId: awayTeamId ?? this.awayTeamId,
      awayTeamName: awayTeamName ?? this.awayTeamName,
      predictedResult: predictedResult ?? this.predictedResult,
      predictedHomeScore: predictedHomeScore ?? this.predictedHomeScore,
      predictedAwayScore: predictedAwayScore ?? this.predictedAwayScore,
      matchKickoff: matchKickoff ?? this.matchKickoff,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isCorrect: isCorrect ?? this.isCorrect,
      pointsAwarded: pointsAwarded ?? this.pointsAwarded,
      actualResult: actualResult ?? this.actualResult,
      actualHomeScore: actualHomeScore ?? this.actualHomeScore,
      actualAwayScore: actualAwayScore ?? this.actualAwayScore,
      advancedPredictions: advancedPredictions ?? this.advancedPredictions,
      predictionOdds: predictionOdds ?? this.predictionOdds,
      predictionConfidence: predictionConfidence ?? this.predictionConfidence,
      predictionType: predictionType ?? this.predictionType,
    );
  }

  // Helper methods
  String get predictedScoreDisplay {
    if (predictedHomeScore != null && predictedAwayScore != null) {
      return '$predictedHomeScore - $predictedAwayScore';
    }
    return predictedResult.replaceAll('_', ' ');
  }

  String get actualScoreDisplay {
    if (actualHomeScore != null && actualAwayScore != null) {
      return '$actualHomeScore - $actualAwayScore';
    }
    return 'TBD';
  }

  bool get isMatchFinished {
    return actualResult != null;
  }

  bool get canPredict {
    return DateTime.now().isBefore(matchKickoff);
  }
}

class PredictionStats {
  final String userId;
  final String leagueId;
  final int totalSeasonPredictions;
  final int correctSeasonPredictions;
  final int totalWeeklyPredictions;
  final int correctWeeklyPredictions;
  final int totalPointsEarned;
  final double accuracyPercentage;
  final String rank;

  const PredictionStats({
    required this.userId,
    required this.leagueId,
    required this.totalSeasonPredictions,
    required this.correctSeasonPredictions,
    required this.totalWeeklyPredictions,
    required this.correctWeeklyPredictions,
    required this.totalPointsEarned,
    required this.accuracyPercentage,
    required this.rank,
  });

  factory PredictionStats.fromJson(Map<String, dynamic> json) {
    return PredictionStats(
      userId: json['userId'] as String,
      leagueId: json['leagueId'] as String,
      totalSeasonPredictions: json['totalSeasonPredictions'] as int? ?? 0,
      correctSeasonPredictions: json['correctSeasonPredictions'] as int? ?? 0,
      totalWeeklyPredictions: json['totalWeeklyPredictions'] as int? ?? 0,
      correctWeeklyPredictions: json['correctWeeklyPredictions'] as int? ?? 0,
      totalPointsEarned: json['totalPointsEarned'] as int? ?? 0,
      accuracyPercentage:
          (json['accuracyPercentage'] as num?)?.toDouble() ?? 0.0,
      rank: json['rank'] != null ? json['rank'].toString() : 'Pending',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'leagueId': leagueId,
      'totalSeasonPredictions': totalSeasonPredictions,
      'correctSeasonPredictions': correctSeasonPredictions,
      'totalWeeklyPredictions': totalWeeklyPredictions,
      'correctWeeklyPredictions': correctWeeklyPredictions,
      'totalPointsEarned': totalPointsEarned,
      'accuracyPercentage': accuracyPercentage,
      'rank': rank,
    };
  }
}
