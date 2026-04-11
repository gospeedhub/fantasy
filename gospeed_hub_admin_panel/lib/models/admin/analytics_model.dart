/// Analytics data models for admin dashboard

class UserActivityData {
  final DateTime date;
  final int logins;
  final int registrations;
  final int activeUsers;

  UserActivityData({
    required this.date,
    required this.logins,
    required this.registrations,
    required this.activeUsers,
  });

  factory UserActivityData.fromJson(Map<String, dynamic> json) {
    return UserActivityData(
      date: json['date'] is DateTime
          ? json['date'] as DateTime
          : DateTime.parse(json['date'] as String),
      logins: json['logins'] as int? ?? 0,
      registrations: json['registrations'] as int? ?? 0,
      activeUsers: json['activeUsers'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'logins': logins,
      'registrations': registrations,
      'activeUsers': activeUsers,
    };
  }
}

class TopUser {
  final String userId;
  final String displayName;
  final String email;
  final String? photoURL;
  final String? teamName;
  final int overallPoints;
  final int gameweekPoints;
  final int seasonPoints;
  final int rank;
  final int previousRank;
  final String trend; // 'up', 'down', 'stable'

  TopUser({
    required this.userId,
    required this.displayName,
    required this.email,
    this.photoURL,
    this.teamName,
    required this.overallPoints,
    required this.gameweekPoints,
    required this.seasonPoints,
    required this.rank,
    required this.previousRank,
    required this.trend,
  });

  factory TopUser.fromJson(Map<String, dynamic> json) {
    final currentRank = json['rank'] as int? ?? 0;
    final prevRank = json['previousRank'] as int? ?? currentRank;
    
    String trend = 'stable';
    if (prevRank > 0 && currentRank > 0) {
      if (currentRank < prevRank) {
        trend = 'up';
      } else if (currentRank > prevRank) {
        trend = 'down';
      }
    }

    return TopUser(
      userId: json['userId'] as String,
      displayName: json['displayName'] as String? ?? 'Unknown',
      email: json['email'] as String? ?? '',
      photoURL: json['photoURL'] as String?,
      teamName: json['teamName'] as String?,
      overallPoints: json['overallPoints'] as int? ?? 0,
      gameweekPoints: json['gameweekPoints'] as int? ?? 0,
      seasonPoints: json['seasonPoints'] as int? ?? 0,
      rank: currentRank,
      previousRank: prevRank,
      trend: trend,
    );
  }
}

class GameweekInfo {
  final int gameweek;
  final String season;
  final String status; // 'active', 'completed', 'upcoming'
  final DateTime? deadline;
  final int totalTeams;
  final double averagePoints;
  final int participationRate;

  GameweekInfo({
    required this.gameweek,
    required this.season,
    required this.status,
    this.deadline,
    required this.totalTeams,
    required this.averagePoints,
    required this.participationRate,
  });

  factory GameweekInfo.fromJson(Map<String, dynamic> json) {
    DateTime? deadline;
    if (json['deadline'] != null) {
      if (json['deadline'] is DateTime) {
        deadline = json['deadline'] as DateTime;
      } else {
        deadline = DateTime.parse(json['deadline'] as String);
      }
    }

    return GameweekInfo(
      gameweek: json['gameweek'] as int? ?? 1,
      season: json['season'] as String? ?? '2025/26',
      status: json['status'] as String? ?? 'active',
      deadline: deadline,
      totalTeams: json['totalTeams'] as int? ?? 0,
      averagePoints: (json['averagePoints'] as num?)?.toDouble() ?? 0.0,
      participationRate: json['participationRate'] as int? ?? 0,
    );
  }
}

