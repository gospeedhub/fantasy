class PremierLeagueTeam {
  final String id;
  final String name;
  final String shortName;
  final String fullName;
  final String city;
  final String stadium;
  final String founded;
  final String manager;
  final String website;
  final String primaryColor;
  final String secondaryColor;
  final String logoUrl;
  final String crestUrl;
  final int leaguePosition;
  final int points;
  final int gamesPlayed;
  final int wins;
  final int draws;
  final int losses;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDifference;

  const PremierLeagueTeam({
    required this.id,
    required this.name,
    required this.shortName,
    required this.fullName,
    required this.city,
    required this.stadium,
    required this.founded,
    required this.manager,
    required this.website,
    required this.primaryColor,
    required this.secondaryColor,
    required this.logoUrl,
    required this.crestUrl,
    required this.leaguePosition,
    required this.points,
    required this.gamesPlayed,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.goalDifference,
  });

  factory PremierLeagueTeam.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final name = json['name'] as String? ?? '';
    final shortName = json['shortName'] as String? ?? '';

    return PremierLeagueTeam(
      id: id,
      name: name,
      shortName: shortName,
      fullName: json['fullName'] as String? ?? name,
      city: json['city'] as String? ?? '',
      stadium: json['stadium'] as String? ?? '',
      founded: json['founded']?.toString() ?? '',
      manager: json['manager'] as String? ?? '',
      website: json['website'] as String? ?? '',
      primaryColor: json['primaryColor'] as String? ?? '#1e40af',
      secondaryColor: json['secondaryColor'] as String? ?? '#ffffff',
      logoUrl: json['logoUrl'] as String? ?? json['badge'] as String? ?? '',
      crestUrl: json['crestUrl'] as String? ?? json['badge'] as String? ?? '',
      leaguePosition: (json['leaguePosition'] as num?)?.toInt() ?? 0,
      points: (json['points'] as num?)?.toInt() ?? 0,
      gamesPlayed: (json['gamesPlayed'] as num?)?.toInt() ?? 0,
      wins: (json['wins'] as num?)?.toInt() ?? 0,
      draws: (json['draws'] as num?)?.toInt() ?? 0,
      losses: (json['losses'] as num?)?.toInt() ?? 0,
      goalsFor: (json['goalsFor'] as num?)?.toInt() ?? 0,
      goalsAgainst: (json['goalsAgainst'] as num?)?.toInt() ?? 0,
      goalDifference: (json['goalDifference'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'shortName': shortName,
      'fullName': fullName,
      'city': city,
      'stadium': stadium,
      'founded': founded,
      'manager': manager,
      'website': website,
      'primaryColor': primaryColor,
      'secondaryColor': secondaryColor,
      'logoUrl': logoUrl,
      'crestUrl': crestUrl,
      'leaguePosition': leaguePosition,
      'points': points,
      'gamesPlayed': gamesPlayed,
      'wins': wins,
      'draws': draws,
      'losses': losses,
      'goalsFor': goalsFor,
      'goalsAgainst': goalsAgainst,
      'goalDifference': goalDifference,
    };
  }
}
