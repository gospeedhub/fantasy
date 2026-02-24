import '../utils/network_config.dart';

class LeagueTableEntry {
  final int position;
  final int teamId;
  final String teamName;
  final String teamShortName;
  final String teamLogoUrl;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDifference;
  final int points;
  final String form; // Last 5 matches form (e.g., "WWDLW")
  final String? badgeUrl;

  LeagueTableEntry({
    required this.position,
    required this.teamId,
    required this.teamName,
    required this.teamShortName,
    required this.teamLogoUrl,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.goalDifference,
    required this.points,
    required this.form,
    this.badgeUrl,
  });

  factory LeagueTableEntry.fromJson(Map<String, dynamic> json) {
    return LeagueTableEntry(
      position: json['position'] ?? 0,
      teamId: json['teamId'] ?? 0,
      teamName: json['teamName'] ?? '',
      teamShortName: json['teamShortName'] ?? '',
      teamLogoUrl: json['teamLogoUrl'] ?? json['badge'] ?? '',
      played: json['played'] ?? 0,
      won: json['won'] ?? 0,
      drawn: json['drawn'] ?? 0,
      lost: json['lost'] ?? 0,
      goalsFor: json['goalsFor'] ?? json['gf'] ?? 0,
      goalsAgainst: json['goalsAgainst'] ?? json['ga'] ?? 0,
      goalDifference: json['goalDifference'] ?? json['gd'] ?? 0,
      points: json['points'] ?? 0,
      form: json['form'] ?? '',
      badgeUrl: json['badgeUrl'] ?? json['badge'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'position': position,
      'teamId': teamId,
      'teamName': teamName,
      'teamShortName': teamShortName,
      'teamLogoUrl': teamLogoUrl,
      'played': played,
      'won': won,
      'drawn': drawn,
      'lost': lost,
      'goalsFor': goalsFor,
      'goalsAgainst': goalsAgainst,
      'goalDifference': goalDifference,
      'points': points,
      'form': form,
      'badgeUrl': badgeUrl,
    };
  }

  LeagueTableEntry copyWith({
    int? position,
    int? teamId,
    String? teamName,
    String? teamShortName,
    String? teamLogoUrl,
    int? played,
    int? won,
    int? drawn,
    int? lost,
    int? goalsFor,
    int? goalsAgainst,
    int? goalDifference,
    int? points,
    String? form,
    String? badgeUrl,
  }) {
    return LeagueTableEntry(
      position: position ?? this.position,
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
      teamShortName: teamShortName ?? this.teamShortName,
      teamLogoUrl: teamLogoUrl ?? this.teamLogoUrl,
      played: played ?? this.played,
      won: won ?? this.won,
      drawn: drawn ?? this.drawn,
      lost: lost ?? this.lost,
      goalsFor: goalsFor ?? this.goalsFor,
      goalsAgainst: goalsAgainst ?? this.goalsAgainst,
      goalDifference: goalDifference ?? this.goalDifference,
      points: points ?? this.points,
      form: form ?? this.form,
      badgeUrl: badgeUrl ?? this.badgeUrl,
    );
  }

  @override
  String toString() {
    return 'LeagueTableEntry(position: $position, team: $teamName, points: $points)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LeagueTableEntry &&
        other.position == position &&
        other.teamId == teamId &&
        other.teamName == teamName &&
        other.points == points;
  }

  @override
  int get hashCode {
    return position.hashCode ^
        teamId.hashCode ^
        teamName.hashCode ^
        points.hashCode;
  }

  /// Get the full logo URL, handling both absolute and relative paths
  String get fullLogoUrl {
    if (teamLogoUrl.isEmpty) return '';
    if (teamLogoUrl.startsWith('http')) return teamLogoUrl;
    return '${NetworkConfig.backendUrl}$teamLogoUrl';
  }
}

class LeagueTable {
  final List<LeagueTableEntry> entries;
  final DateTime lastUpdated;
  final String season;
  final int gameweek;

  LeagueTable({
    required this.entries,
    required this.lastUpdated,
    required this.season,
    required this.gameweek,
  });

  factory LeagueTable.fromJson(Map<String, dynamic> json) {
    final entriesList =
        (json['entries'] as List?)
            ?.map((entry) => LeagueTableEntry.fromJson(entry))
            .toList() ??
        [];

    return LeagueTable(
      entries: entriesList,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'])
          : DateTime.now(),
      season: json['season'] ?? '2025/26',
      gameweek: json['gameweek'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'entries': entries.map((entry) => entry.toJson()).toList(),
      'lastUpdated': lastUpdated.toIso8601String(),
      'season': season,
      'gameweek': gameweek,
    };
  }

  // Get team by position
  LeagueTableEntry? getTeamByPosition(int position) {
    try {
      return entries.firstWhere((entry) => entry.position == position);
    } catch (e) {
      return null;
    }
  }

  // Get team by team ID
  LeagueTableEntry? getTeamById(int teamId) {
    try {
      return entries.firstWhere((entry) => entry.teamId == teamId);
    } catch (e) {
      return null;
    }
  }

  // Get top N teams
  List<LeagueTableEntry> getTopTeams(int count) {
    return entries.take(count).toList();
  }

  // Get teams in specific range
  List<LeagueTableEntry> getTeamsInRange(int start, int end) {
    return entries
        .where((entry) => entry.position >= start && entry.position <= end)
        .toList();
  }

  @override
  String toString() {
    return 'LeagueTable(season: $season, gameweek: $gameweek, teams: ${entries.length})';
  }
}
