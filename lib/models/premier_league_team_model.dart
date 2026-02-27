import '../utils/network_config.dart';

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
    // Handle both old and new data structures
    final id = json['id']?.toString() ?? '';
    final name = json['name'] as String? ?? '';
    final shortName = json['shortName'] as String? ?? '';

    // Handle mock data structure
    final stadium = json['stadium'] is Map
        ? (json['stadium']['name'] as String? ?? '')
        : (json['stadium'] as String? ?? '');

    final city = json['stadium'] is Map
        ? (json['stadium']['city'] as String? ?? '')
        : (json['city'] as String? ?? '');

    final founded = json['founded']?.toString() ?? '';
    final manager = json['manager'] as String? ?? '';
    final website = json['website'] as String? ?? '';

    // Handle colors from mock data
    String primaryColor = '#000000';
    String secondaryColor = '#FFFFFF';

    if (json['colors'] != null) {
      final colors = json['colors'] as Map<String, dynamic>;
      if (colors['primary'] != null) {
        final primary = colors['primary'] as Map<String, dynamic>;
        final r = primary['r'] as int? ?? 0;
        final g = primary['g'] as int? ?? 0;
        final b = primary['b'] as int? ?? 0;
        primaryColor =
            '#${(r << 16 | g << 8 | b).toRadixString(16).padLeft(6, '0')}';
      }
      if (colors['secondary'] != null) {
        final secondary = colors['secondary'] as Map<String, dynamic>;
        final r = secondary['r'] as int? ?? 0;
        final g = secondary['g'] as int? ?? 0;
        final b = secondary['b'] as int? ?? 0;
        secondaryColor =
            '#${(r << 16 | g << 8 | b).toRadixString(16).padLeft(6, '0')}';
      }
    } else {
      // More robust check for Firestore color fields
      primaryColor =
          json['primaryColor'] as String? ??
          json['primary_color'] as String? ??
          '#1e40af'; // Default to blue
      secondaryColor =
          json['secondaryColor'] as String? ??
          json['secondary_color'] as String? ??
          '#ffffff';
    }

    // Handle badge/logo URLs
    final badge = json['badge'] as String? ?? '';
    final logoUrl = json['logoUrl'] as String? ?? badge;
    final crestUrl = json['crestUrl'] as String? ?? badge;

    // Handle league stats (default to 0 if not available)
    // Handle league stats (default to 0 if not available)
    final leaguePosition = (json['leaguePosition'] as num?)?.toInt() ?? 0;
    final points = (json['points'] as num?)?.toInt() ?? 0;
    final gamesPlayed =
        (json['gamesPlayed'] as num?)?.toInt() ??
        (json['played'] as num?)?.toInt() ??
        0;
    final wins =
        (json['wins'] as num?)?.toInt() ?? (json['won'] as num?)?.toInt() ?? 0;
    final draws =
        (json['draws'] as num?)?.toInt() ??
        (json['drawn'] as num?)?.toInt() ??
        0;
    final losses =
        (json['losses'] as num?)?.toInt() ??
        (json['lost'] as num?)?.toInt() ??
        0;
    final goalsFor =
        (json['goalsFor'] as num?)?.toInt() ??
        (json['gf'] as num?)?.toInt() ??
        0;
    final goalsAgainst =
        (json['goalsAgainst'] as num?)?.toInt() ??
        (json['ga'] as num?)?.toInt() ??
        0;
    final goalDifference =
        (json['goalDifference'] as num?)?.toInt() ??
        (json['gd'] as num?)?.toInt() ??
        0;

    return PremierLeagueTeam(
      id: id,
      name: name,
      shortName: shortName,
      fullName: json['fullName'] as String? ?? name,
      city: city,
      stadium: stadium,
      founded: founded,
      manager: manager,
      website: website,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      logoUrl: logoUrl,
      crestUrl: crestUrl,
      leaguePosition: leaguePosition,
      points: points,
      gamesPlayed: gamesPlayed,
      wins: wins,
      draws: draws,
      losses: losses,
      goalsFor: goalsFor,
      goalsAgainst: goalsAgainst,
      goalDifference: goalDifference,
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

  PremierLeagueTeam copyWith({
    String? id,
    String? name,
    String? shortName,
    String? fullName,
    String? city,
    String? stadium,
    String? founded,
    String? manager,
    String? website,
    String? primaryColor,
    String? secondaryColor,
    String? logoUrl,
    String? crestUrl,
    int? leaguePosition,
    int? points,
    int? gamesPlayed,
    int? wins,
    int? draws,
    int? losses,
    int? goalsFor,
    int? goalsAgainst,
    int? goalDifference,
  }) {
    return PremierLeagueTeam(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      fullName: fullName ?? this.fullName,
      city: city ?? this.city,
      stadium: stadium ?? this.stadium,
      founded: founded ?? this.founded,
      manager: manager ?? this.manager,
      website: website ?? this.website,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      logoUrl: logoUrl ?? this.logoUrl,
      crestUrl: crestUrl ?? this.crestUrl,
      leaguePosition: leaguePosition ?? this.leaguePosition,
      points: points ?? this.points,
      gamesPlayed: gamesPlayed ?? this.gamesPlayed,
      wins: wins ?? this.wins,
      draws: draws ?? this.draws,
      losses: losses ?? this.losses,
      goalsFor: goalsFor ?? this.goalsFor,
      goalsAgainst: goalsAgainst ?? this.goalsAgainst,
      goalDifference: goalDifference ?? this.goalDifference,
    );
  }

  // Helper methods
  String get formDisplay {
    final recentResults = [wins, draws, losses];
    if (recentResults.every((r) => r == 0)) return '';

    final total = wins + draws + losses;
    final winRate = (wins / total * 100).round();
    return '$winRate%';
  }

  // Get full image URLs
  String get fullLogoUrl {
    String url = logoUrl;
    if (logoUrl.startsWith('http')) {
      url = logoUrl;
    } else if (logoUrl.startsWith('images/')) {
      // Try the dedicated image endpoint first
      final parts = logoUrl.split('/');
      if (parts.length >= 3) {
        final type = parts[1]; // 'badges' or 'players' (skip 'images')
        final filename = parts[2]; // filename
        url = '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      } else {
        // Fallback to static endpoint
        url = '${NetworkConfig.staticFilesUrl}/$logoUrl';
      }
    } else if (logoUrl.startsWith('/static/')) {
      url = '${NetworkConfig.imageBaseUrl}$logoUrl';
    }

    return NetworkConfig.sanitizeUrl(url);
  }

  String get fullCrestUrl {
    String url = crestUrl;
    if (crestUrl.startsWith('http')) {
      url = crestUrl;
    } else if (crestUrl.startsWith('images/')) {
      // Try the dedicated image endpoint first
      final parts = crestUrl.split('/');
      if (parts.length >= 3) {
        final type = parts[1]; // 'badges' or 'players' (skip 'images')
        final filename = parts[2]; // filename
        url = '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      } else {
        // Fallback to static endpoint
        url = '${NetworkConfig.staticFilesUrl}/$crestUrl';
      }
    } else if (crestUrl.startsWith('/static/')) {
      url = '${NetworkConfig.imageBaseUrl}$crestUrl';
    }

    return NetworkConfig.sanitizeUrl(url);
  }

  String get goalDifferenceDisplay {
    if (goalDifference > 0) return '+$goalDifference';
    return goalDifference.toString();
  }

  String get positionDisplay {
    final suffix = switch (leaguePosition) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
    return '$leaguePosition$suffix';
  }
}
