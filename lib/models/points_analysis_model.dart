class PointsAnalysisModel {
  final int totalPoints;
  final PointsBreakdown breakdown;
  final List<PointsTransaction> transactions;
  final List<WeeklyPerformance> weeklyPerformance;
  final PointsComparison comparison;
  final List<InsightItem> insights;
  final int currentGameweek;

  PointsAnalysisModel({
    required this.totalPoints,
    required this.breakdown,
    required this.transactions,
    required this.weeklyPerformance,
    required this.insights,
    required this.comparison,
    this.currentGameweek = 1,
  });

  factory PointsAnalysisModel.fromJson(Map<String, dynamic> json) {
    return PointsAnalysisModel(
      totalPoints: json['totalPoints'] ?? 0,
      currentGameweek: json['currentGameweek'] ?? 1,
      breakdown: PointsBreakdown.fromJson(json['breakdown'] ?? {}),
      transactions:
          (json['transactions'] as List?)
              ?.map((e) => PointsTransaction.fromJson(e))
              .toList() ??
          [],
      weeklyPerformance:
          (json['weeklyPerformance'] as List?)
              ?.map((e) => WeeklyPerformance.fromJson(e))
              .toList() ??
          [],
      insights:
          (json['insights'] as List?)
              ?.map((e) => InsightItem.fromJson(e))
              .toList() ??
          [],
      comparison: PointsComparison.fromJson(json['comparison'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'totalPoints': totalPoints,
      'currentGameweek': currentGameweek,
      'breakdown': breakdown.toJson(),
      'transactions': transactions.map((e) => e.toJson()).toList(),
      'weeklyPerformance': weeklyPerformance.map((e) => e.toJson()).toList(),
      'insights': insights.map((e) => e.toJson()).toList(),
      'comparison': comparison.toJson(),
    };
  }
}

class PointsBreakdown {
  final int teamPoints;
  final int signupBonus;
  final int draftBonus;
  final int referralPoints;
  final int predictionPoints;
  final int otherPoints;

  PointsBreakdown({
    required this.teamPoints,
    required this.signupBonus,
    required this.draftBonus,
    required this.referralPoints,
    required this.predictionPoints,
    required this.otherPoints,
  });

  int get total =>
      teamPoints +
      signupBonus +
      draftBonus +
      referralPoints +
      predictionPoints +
      otherPoints;

  factory PointsBreakdown.fromJson(Map<String, dynamic> json) {
    return PointsBreakdown(
      teamPoints: json['teamPoints'] ?? 0,
      signupBonus: json['signupBonus'] ?? 0,
      draftBonus: json['draftBonus'] ?? 0,
      referralPoints: json['referralPoints'] ?? 0,
      predictionPoints: json['predictionPoints'] ?? 0,
      otherPoints: json['otherPoints'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'teamPoints': teamPoints,
      'signupBonus': signupBonus,
      'draftBonus': draftBonus,
      'referralPoints': referralPoints,
      'predictionPoints': predictionPoints,
      'otherPoints': otherPoints,
    };
  }
}

class PointsTransaction {
  final String id;
  final DateTime date;
  final TransactionType type;
  final int points;
  final String description;
  final int runningTotal;
  final Map<String, dynamic>? metadata;

  PointsTransaction({
    required this.id,
    required this.date,
    required this.type,
    required this.points,
    required this.description,
    required this.runningTotal,
    this.metadata,
  });

  factory PointsTransaction.fromJson(Map<String, dynamic> json) {
    return PointsTransaction(
      id: json['id'] ?? '',
      date: DateTime.parse(json['date'] ?? DateTime.now().toIso8601String()),
      type: TransactionType.fromString(json['type'] ?? 'other'),
      points: json['points'] ?? 0,
      description: json['description'] ?? '',
      runningTotal: json['runningTotal'] ?? 0,
      metadata: json['metadata'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'type': type.toString(),
      'points': points,
      'description': description,
      'runningTotal': runningTotal,
      'metadata': metadata,
    };
  }
}

enum TransactionType {
  signup,
  draft,
  referral,
  prediction,
  teamPerformance,
  other;

  static TransactionType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'signup':
        return TransactionType.signup;
      case 'draft':
        return TransactionType.draft;
      case 'referral':
        return TransactionType.referral;
      case 'prediction':
        return TransactionType.prediction;
      case 'team_performance':
      case 'teamperformance':
        return TransactionType.teamPerformance;
      default:
        return TransactionType.other;
    }
  }

  String get displayName {
    switch (this) {
      case TransactionType.signup:
        return 'Signup Bonus';
      case TransactionType.draft:
        return 'Draft Bonus';
      case TransactionType.referral:
        return 'Referral Points';
      case TransactionType.prediction:
        return 'Prediction Points';
      case TransactionType.teamPerformance:
        return 'Team Performance';
      case TransactionType.other:
        return 'Other';
    }
  }

  String get icon {
    switch (this) {
      case TransactionType.signup:
        return '[GIFT]';
      case TransactionType.draft:
        return '[TROPHY]';
      case TransactionType.referral:
        return '👥';
      case TransactionType.prediction:
        return '[DICE]';
      case TransactionType.teamPerformance:
        return '[SOCCER]';
      case TransactionType.other:
        return '[STATUS]';
    }
  }
}

class WeeklyPerformance {
  final int gameweek;
  final int points;
  final int rank;
  final double averagePoints;
  final int totalUsers;

  WeeklyPerformance({
    required this.gameweek,
    required this.points,
    required this.rank,
    required this.averagePoints,
    required this.totalUsers,
  });

  factory WeeklyPerformance.fromJson(Map<String, dynamic> json) {
    return WeeklyPerformance(
      gameweek: json['gameweek'] ?? 0,
      points: json['points'] ?? 0,
      rank: json['rank'] ?? 0,
      averagePoints: (json['averagePoints'] ?? 0).toDouble(),
      totalUsers: json['totalUsers'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gameweek': gameweek,
      'points': points,
      'rank': rank,
      'averagePoints': averagePoints,
      'totalUsers': totalUsers,
    };
  }
}
class PointsComparison {
  final int userRank;
  final int totalUsers;
  final double percentile;

  PointsComparison({
    required this.userRank,
    required this.totalUsers,
    required this.percentile,
  });

  factory PointsComparison.fromJson(Map<String, dynamic> json) {
    return PointsComparison(
      userRank: json['userRank'] ?? 0,
      totalUsers: json['totalUsers'] ?? 0,
      percentile: (json['percentile'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userRank': userRank,
      'totalUsers': totalUsers,
      'percentile': percentile,
    };
  }
}

class InsightItem {
  final String title;
  final String value;
  final String description;
  final String icon; // Icon name or category
  final String color; // Hex color or category

  InsightItem({
    required this.title,
    required this.value,
    required this.description,
    required this.icon,
    required this.color,
  });

  factory InsightItem.fromJson(Map<String, dynamic> json) {
    return InsightItem(
      title: json['title'] ?? '',
      value: json['value'] ?? '',
      description: json['description'] ?? '',
      icon: json['icon'] ?? 'info',
      color: json['color'] ?? 'blue',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'value': value,
      'description': description,
      'icon': icon,
      'color': color,
    };
  }
}
