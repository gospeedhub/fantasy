import 'package:cloud_firestore/cloud_firestore.dart';

class LeagueMember {
  final String leagueId;
  final String userId;
  final String displayName;
  final String photoURL;
  final DateTime joinedAt;
  final String role;
  final String status;
  final String teamName;
  final int totalPoints;
  final int rank;
  final DateTime lastActiveAt;

  const LeagueMember({
    required this.leagueId,
    required this.userId,
    required this.displayName,
    required this.photoURL,
    required this.joinedAt,
    required this.role,
    required this.status,
    required this.teamName,
    required this.totalPoints,
    required this.rank,
    required this.lastActiveAt,
  });

  factory LeagueMember.fromJson(Map<String, dynamic> json) {
    return LeagueMember(
      leagueId: json['leagueId'] as String,
      userId: json['userId'] as String,
      displayName: json['displayName'] as String? ?? 'Unknown User',
      photoURL: json['photoURL'] as String? ?? '',
      joinedAt: json['joinedAt'] != null 
          ? _parseDateTime(json['joinedAt'])
          : DateTime.now(),
      role: json['role'] as String? ?? 'member',
      status: json['status'] as String? ?? 'active',
      teamName: json['teamName'] as String? ?? 'My Team',
      totalPoints: json['totalPoints'] as int? ?? 0,
      rank: json['rank'] as int? ?? 0,
      lastActiveAt: json['lastActiveAt'] != null 
          ? _parseDateTime(json['lastActiveAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'leagueId': leagueId,
      'userId': userId,
      'displayName': displayName,
      'photoURL': photoURL,
      'joinedAt': joinedAt.toIso8601String(),
      'role': role,
      'status': status,
      'teamName': teamName,
      'totalPoints': totalPoints,
      'rank': rank,
      'lastActiveAt': lastActiveAt.toIso8601String(),
    };
  }

  LeagueMember copyWith({
    String? leagueId,
    String? userId,
    String? displayName,
    String? photoURL,
    DateTime? joinedAt,
    String? role,
    String? status,
    String? teamName,
    int? totalPoints,
    int? rank,
    DateTime? lastActiveAt,
  }) {
    return LeagueMember(
      leagueId: leagueId ?? this.leagueId,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      photoURL: photoURL ?? this.photoURL,
      joinedAt: joinedAt ?? this.joinedAt,
      role: role ?? this.role,
      status: status ?? this.status,
      teamName: teamName ?? this.teamName,
      totalPoints: totalPoints ?? this.totalPoints,
      rank: rank ?? this.rank,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LeagueMember && 
           other.leagueId == leagueId && 
           other.userId == userId;
  }

  @override
  int get hashCode => leagueId.hashCode ^ userId.hashCode;

  @override
  String toString() {
    return 'LeagueMember(userId: $userId, displayName: $displayName, role: $role, rank: $rank)';
  }

  // Helper methods
  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'admin' || role == 'owner';
  bool get isActive => status == 'active';
  bool get isBanned => status == 'banned';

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
