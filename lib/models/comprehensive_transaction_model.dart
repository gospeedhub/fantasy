import 'package:cloud_firestore/cloud_firestore.dart';

/// Comprehensive transaction model for detailed points tracking
class ComprehensiveTransactionModel {
  final String id;
  final String userId;
  final String type;
  final int points;
  final String description;
  final String? source; // e.g., 'team_performance', 'referral', 'signup'
  final String? referenceId; // e.g., teamId, referralId, gameweek
  final Map<String, dynamic>? metadata; // Additional data like breakdown
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String season; // Season identifier
  final int gameweek; // Gameweek if applicable
  final bool isActive; // Whether this transaction is still active

  ComprehensiveTransactionModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.points,
    required this.description,
    this.source,
    this.referenceId,
    this.metadata,
    required this.createdAt,
    this.updatedAt,
    required this.season,
    this.gameweek = 0,
    this.isActive = true,
  });

  factory ComprehensiveTransactionModel.fromMap(Map<String, dynamic> map) {
    return ComprehensiveTransactionModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      type: map['type'] ?? '',
      points: map['points'] ?? 0,
      description: map['description'] ?? '',
      source: map['source'],
      referenceId: map['referenceId'],
      metadata: map['metadata'] != null ? Map<String, dynamic>.from(map['metadata']) : null,
      createdAt: map['createdAt'] != null 
          ? (map['createdAt'] is Timestamp 
              ? map['createdAt'].toDate() 
              : DateTime.parse(map['createdAt']))
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? (map['updatedAt'] is Timestamp 
              ? map['updatedAt'].toDate() 
              : DateTime.parse(map['updatedAt']))
          : null,
      season: map['season'] ?? '2025/26',
      gameweek: map['gameweek'] ?? 0,
      isActive: map['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'type': type,
      'points': points,
      'description': description,
      'source': source,
      'referenceId': referenceId,
      'metadata': metadata,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'season': season,
      'gameweek': gameweek,
      'isActive': isActive,
    };
  }

  ComprehensiveTransactionModel copyWith({
    String? id,
    String? userId,
    String? type,
    int? points,
    String? description,
    String? source,
    String? referenceId,
    Map<String, dynamic>? metadata,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? season,
    int? gameweek,
    bool? isActive,
  }) {
    return ComprehensiveTransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      points: points ?? this.points,
      description: description ?? this.description,
      source: source ?? this.source,
      referenceId: referenceId ?? this.referenceId,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      season: season ?? this.season,
      gameweek: gameweek ?? this.gameweek,
      isActive: isActive ?? this.isActive,
    );
  }

  // Helper methods
  bool get isPositive => points > 0;
  bool get isNegative => points < 0;
  bool get isTeamPerformance => type == 'team_performance';
  bool get isReferral => type == 'referral';
  bool get isSignupBonus => type == 'signup_bonus';
  bool get isDraftBonus => type == 'draft_bonus';
  
  String get formattedDate => '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  String get formattedTime => '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}';
  
  String get displayDescription {
    if (isTeamPerformance && gameweek > 0) {
      return 'Team Performance - Gameweek $gameweek';
    }
    return description;
  }
}

/// Points source analysis model
class PointsSourceAnalysis {
  final String source;
  final int totalPoints;
  final int transactionCount;
  final double percentage;
  final List<ComprehensiveTransactionModel> transactions;
  final DateTime? firstTransaction;
  final DateTime? lastTransaction;

  PointsSourceAnalysis({
    required this.source,
    required this.totalPoints,
    required this.transactionCount,
    required this.percentage,
    required this.transactions,
    this.firstTransaction,
    this.lastTransaction,
  });

  factory PointsSourceAnalysis.fromTransactions(
    String source,
    List<ComprehensiveTransactionModel> transactions,
    int totalUserPoints,
  ) {
    final sourceTransactions = transactions.where((t) => t.source == source).toList();
    final totalSourcePoints = sourceTransactions.fold(0, (sum, t) => sum + t.points);
    final percentage = totalUserPoints > 0 ? (totalSourcePoints / totalUserPoints) * 100 : 0.0;
    
    final sortedTransactions = List<ComprehensiveTransactionModel>.from(sourceTransactions)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    
    return PointsSourceAnalysis(
      source: source,
      totalPoints: totalSourcePoints,
      transactionCount: sourceTransactions.length,
      percentage: percentage,
      transactions: sortedTransactions,
      firstTransaction: sortedTransactions.isNotEmpty ? sortedTransactions.first.createdAt : null,
      lastTransaction: sortedTransactions.isNotEmpty ? sortedTransactions.last.createdAt : null,
    );
  }
}

/// User points summary model
class UserPointsSummary {
  final String userId;
  final int totalPoints;
  final int signupBonus;
  final int draftBonus;
  final int teamPoints;
  final int seasonTeamPoints;
  final int referralPoints;
  final List<PointsSourceAnalysis> sources;
  final List<ComprehensiveTransactionModel> recentTransactions;
  final DateTime lastUpdated;

  UserPointsSummary({
    required this.userId,
    required this.totalPoints,
    required this.signupBonus,
    required this.draftBonus,
    required this.teamPoints,
    required this.seasonTeamPoints,
    required this.referralPoints,
    required this.sources,
    required this.recentTransactions,
    required this.lastUpdated,
  });

  factory UserPointsSummary.fromTransactions(
    String userId,
    List<ComprehensiveTransactionModel> transactions,
  ) {
    final signupBonus = transactions
        .where((t) => t.type == 'signup_bonus')
        .fold(0, (sum, t) => sum + t.points);
    
    final draftBonus = transactions
        .where((t) => t.type == 'draft_bonus')
        .fold(0, (sum, t) => sum + t.points);
    
    final teamPoints = transactions
        .where((t) => t.type == 'team_performance')
        .fold(0, (sum, t) => sum + t.points);
    
    final referralPoints = transactions
        .where((t) => t.type == 'referral')
        .fold(0, (sum, t) => sum + t.points);
    
    final totalPoints = transactions
        .where((t) => t.isActive)
        .fold(0, (sum, t) => sum + t.points);
    
    final seasonTeamPoints = transactions
        .where((t) => t.type == 'team_performance' && t.season == '2025/26')
        .fold(0, (sum, t) => sum + t.points);
    
    // Group by source
    final sources = <String, List<ComprehensiveTransactionModel>>{};
    for (final transaction in transactions) {
      final source = transaction.source ?? 'other';
      sources.putIfAbsent(source, () => []).add(transaction);
    }
    
    final sourceAnalyses = sources.entries
        .map((entry) => PointsSourceAnalysis.fromTransactions(
              entry.key,
              entry.value,
              totalPoints,
            ))
        .toList()
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    
    final recentTransactions = List<ComprehensiveTransactionModel>.from(transactions)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    
    return UserPointsSummary(
      userId: userId,
      totalPoints: totalPoints,
      signupBonus: signupBonus,
      draftBonus: draftBonus,
      teamPoints: teamPoints,
      seasonTeamPoints: seasonTeamPoints,
      referralPoints: referralPoints,
      sources: sourceAnalyses,
      recentTransactions: recentTransactions.take(10).toList(),
      lastUpdated: DateTime.now(),
    );
  }
}

