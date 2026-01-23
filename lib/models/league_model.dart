import 'package:cloud_firestore/cloud_firestore.dart';

class LeagueSettings {
  final bool allowTransfers;
  final DateTime? transferDeadline;
  final String scoringSystem;
  final Map<String, dynamic> formationRules;
  final Map<String, dynamic> budgetRules;

  const LeagueSettings({
    required this.allowTransfers,
    this.transferDeadline,
    required this.scoringSystem,
    required this.formationRules,
    required this.budgetRules,
  });

  factory LeagueSettings.fromJson(Map<String, dynamic> json) {
    return LeagueSettings(
      allowTransfers: json['allowTransfers'] as bool? ?? true,
      transferDeadline: json['transferDeadline'] != null 
          ? League._parseDateTime(json['transferDeadline'])
          : null,
      scoringSystem: json['scoringSystem'] as String? ?? 'standard',
      formationRules: Map<String, dynamic>.from(json['formationRules'] ?? {}),
      budgetRules: Map<String, dynamic>.from(json['budgetRules'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'allowTransfers': allowTransfers,
      'transferDeadline': transferDeadline?.toIso8601String(),
      'scoringSystem': scoringSystem,
      'formationRules': formationRules,
      'budgetRules': budgetRules,
    };
  }

  LeagueSettings copyWith({
    bool? allowTransfers,
    DateTime? transferDeadline,
    String? scoringSystem,
    Map<String, dynamic>? formationRules,
    Map<String, dynamic>? budgetRules,
  }) {
    return LeagueSettings(
      allowTransfers: allowTransfers ?? this.allowTransfers,
      transferDeadline: transferDeadline ?? this.transferDeadline,
      scoringSystem: scoringSystem ?? this.scoringSystem,
      formationRules: formationRules ?? this.formationRules,
      budgetRules: budgetRules ?? this.budgetRules,
    );
  }
}

class League {
  final String id;
  final String name;
  final String description;
  final bool isPublic;
  final String inviteCode;
  final int maxParticipants;
  final int currentParticipants;
  final String status;
  final String season;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;
  final LeagueSettings settings;

  const League({
    required this.id,
    required this.name,
    required this.description,
    required this.isPublic,
    required this.inviteCode,
    required this.maxParticipants,
    required this.currentParticipants,
    required this.status,
    required this.season,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    required this.settings,
  });

  factory League.fromJson(Map<String, dynamic> json) {
    return League(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      isPublic: json['isPublic'] as bool? ?? true,
      inviteCode: json['inviteCode'] as String,
      maxParticipants: json['maxParticipants'] as int? ?? 20,
      currentParticipants: json['currentParticipants'] as int? ?? 0,
      status: json['status'] as String? ?? 'drafting',
      season: json['season'] as String? ?? '2025/26',
      createdAt: json['createdAt'] != null 
          ? _parseDateTime(json['createdAt'])
          : DateTime.now(),
      createdBy: json['createdBy'] as String,
      updatedAt: json['updatedAt'] != null 
          ? _parseDateTime(json['updatedAt'])
          : DateTime.now(),
      settings: LeagueSettings.fromJson(json['settings'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'isPublic': isPublic,
      'inviteCode': inviteCode,
      'maxParticipants': maxParticipants,
      'currentParticipants': currentParticipants,
      'status': status,
      'season': season,
      'createdAt': createdAt.toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toIso8601String(),
      'settings': settings.toJson(),
    };
  }

  League copyWith({
    String? id,
    String? name,
    String? description,
    bool? isPublic,
    String? inviteCode,
    int? maxParticipants,
    int? currentParticipants,
    String? status,
    String? season,
    DateTime? createdAt,
    String? createdBy,
    DateTime? updatedAt,
    LeagueSettings? settings,
  }) {
    return League(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      isPublic: isPublic ?? this.isPublic,
      inviteCode: inviteCode ?? this.inviteCode,
      maxParticipants: maxParticipants ?? this.maxParticipants,
      currentParticipants: currentParticipants ?? this.currentParticipants,
      status: status ?? this.status,
      season: season ?? this.season,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
      settings: settings ?? this.settings,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is League && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'League(id: $id, name: $name, status: $status, participants: $currentParticipants/$maxParticipants)';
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
