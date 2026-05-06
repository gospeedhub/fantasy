import 'knockout_team_model.dart';

enum BracketRound {
  r32,
  r16,
  qf,
  sf,
  finalMatch,
  thirdPlace,
}

class KnockoutMatch {
  final String id;
  final BracketRound round;
  final KnockoutTeam? team1;
  final KnockoutTeam? team2;
  final String? winnerId;
  final String? nextMatchId;
  final bool isTeam1InNextMatch; // Whether winner of THIS match becomes team1 or team2 in nextMatchId
  final DateTime? matchDate;
  final String? stadium;
  final int positionIndex;

  const KnockoutMatch({
    required this.id,
    required this.round,
    this.team1,
    this.team2,
    this.winnerId,
    this.nextMatchId,
    this.isTeam1InNextMatch = true,
    this.matchDate,
    this.stadium,
    required this.positionIndex,
  });

  factory KnockoutMatch.fromJson(Map<String, dynamic> json) {
    return KnockoutMatch(
      id: json['id'] as String? ?? '',
      round: BracketRound.values.firstWhere(
        (e) => e.name == json['round'],
        orElse: () => BracketRound.r32,
      ),
      team1: json['team1'] != null ? KnockoutTeam.fromJson(json['team1']) : null,
      team2: json['team2'] != null ? KnockoutTeam.fromJson(json['team2']) : null,
      winnerId: json['winnerId'] as String?,
      nextMatchId: json['nextMatchId'] as String?,
      isTeam1InNextMatch: json['isTeam1InNextMatch'] as bool? ?? true,
      matchDate: json['matchDate'] != null ? DateTime.parse(json['matchDate']) : null,
      stadium: json['stadium'] as String?,
      positionIndex: json['positionIndex'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'round': round.name,
      'team1': team1?.toJson(),
      'team2': team2?.toJson(),
      'winnerId': winnerId,
      'nextMatchId': nextMatchId,
      'isTeam1InNextMatch': isTeam1InNextMatch,
      'matchDate': matchDate?.toIso8601String(),
      'stadium': stadium,
      'positionIndex': positionIndex,
    };
  }

  KnockoutMatch copyWith({
    String? id,
    BracketRound? round,
    KnockoutTeam? team1,
    KnockoutTeam? team2,
    String? winnerId,
    String? nextMatchId,
    bool? isTeam1InNextMatch,
    DateTime? matchDate,
    String? stadium,
    int? positionIndex,
    bool clearTeam1 = false,
    bool clearTeam2 = false,
    bool clearWinner = false,
  }) {
    return KnockoutMatch(
      id: id ?? this.id,
      round: round ?? this.round,
      team1: clearTeam1 ? null : (team1 ?? this.team1),
      team2: clearTeam2 ? null : (team2 ?? this.team2),
      winnerId: clearWinner ? null : (winnerId ?? this.winnerId),
      nextMatchId: nextMatchId ?? this.nextMatchId,
      isTeam1InNextMatch: isTeam1InNextMatch ?? this.isTeam1InNextMatch,
      matchDate: matchDate ?? this.matchDate,
      stadium: stadium ?? this.stadium,
      positionIndex: positionIndex ?? this.positionIndex,
    );
  }
}
