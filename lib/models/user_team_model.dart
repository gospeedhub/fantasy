import 'package:cloud_firestore/cloud_firestore.dart';
import 'formation_model.dart';

class UserTeam {
  final String userId;
  final String? leagueId; // Allow null for general fantasy teams
  final String teamName;
  final Formation formation;
  final String managerName; // Replaced Coach? coach
  final List<String> selectedPlayers;
  final List<String> substitutes;
  final String? captain;
  final String? viceCaptain;
  final int totalTeamValue;
  final int remainingBudget;
  final DateTime lastUpdatedAt;
  final bool isComplete;

  const UserTeam({
    required this.userId,
    this.leagueId, // Make optional for general fantasy teams
    required this.teamName,
    required this.formation,
    this.managerName = '', // Replaced Coach? coach
    required this.selectedPlayers,
    required this.substitutes,
    this.captain,
    this.viceCaptain,
    required this.totalTeamValue,
    required this.remainingBudget,
    required this.lastUpdatedAt,
    required this.isComplete,
  });

  factory UserTeam.fromJson(Map<String, dynamic> json) {
    return UserTeam(
      userId: json['userId'] as String? ?? 'unknown',
      leagueId:
          json['leagueId'] as String? ??
          '', // Allow null for general fantasy teams
      teamName: json['teamName'] as String? ?? 'My Team',
      formation: Formation.fromJson(json['formation'] ?? {}),
      managerName:
          json['managerName'] as String? ??
          json['manager'] as String? ??
          (json['coach'] != null ? json['coach']['name'] : ''),
      selectedPlayers: List<String>.from(json['selectedPlayers'] ?? []),
      substitutes: List<String>.from(json['substitutes'] ?? []),
      captain: json['captain'] as String?,
      viceCaptain: json['viceCaptain'] as String?,
      totalTeamValue: json['totalTeamValue'] as int? ?? 0,
      remainingBudget: json['remainingBudget'] as int? ?? 50,
      lastUpdatedAt: json['lastUpdatedAt'] != null
          ? _parseDateTime(json['lastUpdatedAt'])
          : DateTime.now(),
      isComplete: json['isComplete'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'leagueId': leagueId, // Can be null for general fantasy teams
      'teamName': teamName,
      'formation': formation.toJson(),
      'managerName': managerName,
      'selectedPlayers': selectedPlayers,
      'substitutes': substitutes,
      'captain': captain,
      'viceCaptain': viceCaptain,
      'totalTeamValue': totalTeamValue,
      'remainingBudget': remainingBudget,
      'lastUpdatedAt': lastUpdatedAt.toIso8601String(),
      'isComplete': isComplete,
    };
  }

  UserTeam copyWith({
    String? userId,
    String? leagueId,
    String? teamName,
    Formation? formation,
    String? managerName,
    List<String>? selectedPlayers,
    List<String>? substitutes,
    String? captain,
    String? viceCaptain,
    int? totalTeamValue,
    int? remainingBudget,
    DateTime? lastUpdatedAt,
    bool? isComplete,
  }) {
    return UserTeam(
      userId: userId ?? this.userId,
      leagueId: leagueId ?? this.leagueId, // Allow null
      teamName: teamName ?? this.teamName,
      formation: formation ?? this.formation,
      managerName: managerName ?? this.managerName,
      selectedPlayers: selectedPlayers ?? this.selectedPlayers,
      substitutes: substitutes ?? this.substitutes,
      captain: captain ?? this.captain,
      viceCaptain: viceCaptain ?? this.viceCaptain,
      totalTeamValue: totalTeamValue ?? this.totalTeamValue,
      remainingBudget: remainingBudget ?? this.remainingBudget,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      isComplete: isComplete ?? this.isComplete,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserTeam &&
        other.userId == userId &&
        other.leagueId == leagueId; // null == null is true
  }

  @override
  int get hashCode => userId.hashCode ^ (leagueId?.hashCode ?? 0);

  @override
  String toString() {
    return 'UserTeam(userId: $userId, leagueId: $leagueId, teamName: $teamName, isComplete: $isComplete)';
  }

  // Helper methods
  int get totalPlayers => selectedPlayers.length + substitutes.length;
  bool get hasCaptain => captain != null && captain!.isNotEmpty;
  bool get hasViceCaptain => viceCaptain != null && viceCaptain!.isNotEmpty;
  bool get isBudgetExceeded => remainingBudget < 0;
  bool get isBudgetFull => remainingBudget == 0;

  // Check if team meets minimum requirements
  bool get meetsMinimumRequirements {
    return selectedPlayers.length == 11 && // Must have 11 starting players
        selectedPlayers.isNotEmpty && // Must have at least one player
        !isBudgetExceeded; // Must not exceed budget
  }

  // Helper method to parse DateTime from various formats
  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      return DateTime.parse(value);
    } else if (value is DateTime) {
      return value;
    } else {
      return DateTime.now();
    }
  }
}
