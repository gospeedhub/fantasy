import 'package:flutter/material.dart';

/// Type alias for backward compatibility with code using AwardModel
typedef AwardModel = Award;

class Award {
  final String awardId;
  final String name;
  final String description;
  final String category;
  final String type; // 'achievement', 'milestone', 'special'
  final String iconCodeString; // Material icon code name (e.g., 'emoji_events')
  final String colorHexString; // Hex color string (e.g., '#FFD700')
  final String prize;
  final List<String> rules;
  final String? notes;
  final int? position; // Rank position
  final int displayOrder;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? updatedBy;
  final String? imageUrl;
  final Map<String, dynamic> criteria; // Kept for extension, but primary fields are now at root

  // id is an alias for awardId
  String get id => awardId;

  // title is an alias for name
  String get title => name;

  // subtitle is an alias for description
  String get subtitle => description;

  // iconCode returns int for backward compatibility with systems expecting a hex code
  int get iconCode => _iconNameToHex(iconCodeString);

  // icon returns IconData from iconCodeString
  IconData get icon => _getIconFromCode(iconCodeString);

  // colorHex is an alias for colorHexString
  String get colorHex => colorHexString;

  // color returns Color from colorHexString
  Color get color {
    try {
      return Color(int.parse(colorHexString.replaceFirst('#', '0xFF')));
    } catch (e) {
      return const Color(0xFF134D85); // Default accent color
    }
  }

  Award({
    required this.awardId,
    required this.name,
    required this.description,
    required this.category,
    required this.type,
    required this.iconCodeString,
    required this.colorHexString,
    required this.prize,
    required this.rules,
    this.notes,
    this.position,
    required this.displayOrder,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.updatedBy,
    this.imageUrl,
    Map<String, dynamic>? criteria,
  }) : criteria = criteria ?? {};

  factory Award.fromJson(Map<String, dynamic> json) {
    // Determine the source of fields (root level or criteria map)
    final criteria = json['criteria'] as Map<String, dynamic>? ?? {};
    
    // Get fields with root-level priority
    final awardId = json['awardId'] as String? ?? json['id'] as String? ?? '';
    final name = json['name'] as String? ?? json['title'] as String? ?? '';
    final description = json['description'] as String? ?? json['subtitle'] as String? ?? '';
    final category = json['category'] as String? ?? 'weekly';
    final type = json['type'] as String? ?? 'achievement';
    
    // Icon mapping logic
    final rawIcon = json['iconCode'] ?? criteria['iconCode'] ?? 'emoji_events';
    final iconCodeStr = rawIcon is int ? _iconHexToName(rawIcon) : rawIcon.toString();
    
    final colorStr = json['colorHex'] as String? ?? criteria['colorHex'] as String? ?? '#134D85';
    final prize = json['prize'] as String? ?? criteria['prize'] as String? ?? '';
    
    final rulesRaw = json['rules'] ?? criteria['rules'];
    final rules = rulesRaw is List ? rulesRaw.map((e) => e.toString()).toList() : <String>[];
    
    final notes = json['notes'] as String? ?? criteria['notes'] as String?;
    final position = json['position'] as int? ?? criteria['position'] as int?;
    
    return Award(
      awardId: awardId,
      name: name,
      description: description,
      category: category,
      type: type,
      iconCodeString: iconCodeStr,
      colorHexString: colorStr,
      prize: prize,
      rules: rules,
      notes: notes,
      position: position,
      displayOrder: json['displayOrder'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
      updatedBy: json['updatedBy'] as String?,
      imageUrl: json['imageUrl'] as String?,
      criteria: criteria,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'awardId': awardId,
      'name': name,
      'description': description,
      'category': category,
      'type': type,
      'iconCode': iconCodeString,
      'colorHex': colorHexString,
      'prize': prize,
      'rules': rules,
      'notes': notes,
      'position': position,
      'displayOrder': displayOrder,
      'isActive': isActive,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'updatedBy': updatedBy,
      'imageUrl': imageUrl,
      'criteria': criteria, // Sync criteria for redundancy if needed
    };
  }

  // Factory constructor for creating Award from screen's format
  factory Award.fromScreenFormat({
    required String id,
    required String title,
    required String subtitle,
    required String iconCode,
    required String colorHex,
    required String prize,
    required List<String> rules,
    String? notes,
    required String category,
    required int? position,
    required int displayOrder,
    required bool isActive,
    DateTime? createdAt,
    required DateTime updatedAt,
  }) {
    return Award(
      awardId: id,
      name: title,
      description: subtitle,
      category: category,
      type: 'achievement',
      iconCodeString: iconCode,
      colorHexString: colorHex,
      prize: prize,
      rules: rules,
      notes: notes,
      position: position,
      displayOrder: displayOrder,
      isActive: isActive,
      createdAt: createdAt ?? DateTime.now(),
      updatedAt: updatedAt,
      updatedBy: null,
      imageUrl: null,
      criteria: {
        'iconCode': iconCode,
        'colorHex': colorHex,
        'prize': prize,
        'rules': rules,
        'notes': notes,
        'position': position,
      },
    );
  }

  Award copyWith({
    String? awardId,
    String? name,
    String? description,
    String? category,
    String? type,
    String? iconCodeString,
    String? colorHexString,
    String? prize,
    List<String>? rules,
    String? notes,
    int? position,
    int? displayOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
    String? imageUrl,
    Map<String, dynamic>? criteria,
  }) {
    return Award(
      awardId: awardId ?? this.awardId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      type: type ?? this.type,
      iconCodeString: iconCodeString ?? this.iconCodeString,
      colorHexString: colorHexString ?? this.colorHexString,
      prize: prize ?? this.prize,
      rules: rules ?? this.rules,
      notes: notes ?? this.notes,
      position: position ?? this.position,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
      imageUrl: imageUrl ?? this.imageUrl,
      criteria: criteria ?? this.criteria,
    );
  }

  // Helper to parse DateTime
  static DateTime _parseDateTime(dynamic dateValue) {
    if (dateValue == null) return DateTime.now();
    if (dateValue is DateTime) return dateValue;
    if (dateValue.toString().contains('Timestamp')) {
      try {
        return (dateValue as dynamic).toDate() as DateTime;
      } catch (e) {}
    }
    if (dateValue is String) {
      try {
        return DateTime.parse(dateValue);
      } catch (e) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }

  // Authoritative icon mapping (matches User Portal)
  static IconData _getIconFromCode(String code) {
    switch (code) {
      case 'emoji_events':
        return Icons.emoji_events;
      case 'star':
        return Icons.star;
      case 'shield':
        return Icons.shield;
      case 'trophy': // Aliases
      case 'medal':
      case 'award':
        return Icons.emoji_events;
      default:
        return Icons.emoji_events;
    }
  }

  static int _iconNameToHex(String name) {
    switch (name) {
      case 'emoji_events': return 0xe227;
      case 'star': return 0xe838;
      case 'shield': return 0xe9e0;
      default: return 0xe227;
    }
  }

  static String _iconHexToName(int hex) {
    switch (hex) {
      case 0xe227: return 'emoji_events';
      case 0xe838: return 'star';
      case 0xe9e0: return 'shield';
      default: return 'emoji_events';
    }
  }
}

class UserAward {
  final String assignmentId;
  final String userId;
  final String awardId;
  final DateTime awardedAt;
  final String awardedBy; // Admin user ID or 'system'
  final Map<String, dynamic>? metadata;

  UserAward({
    required this.assignmentId,
    required this.userId,
    required this.awardId,
    required this.awardedAt,
    required this.awardedBy,
    this.metadata,
  });

  factory UserAward.fromJson(Map<String, dynamic> json) {
    return UserAward(
      assignmentId: json['assignmentId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      awardId: json['awardId'] as String? ?? '',
      awardedAt: _parseDateTime(json['awardedAt']),
      awardedBy: json['awardedBy'] as String? ?? 'system',
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  static DateTime _parseDateTime(dynamic dateValue) {
    if (dateValue == null) return DateTime.now();
    if (dateValue is DateTime) return dateValue;
    if (dateValue.toString().contains('Timestamp')) {
      try {
        return (dateValue as dynamic).toDate() as DateTime;
      } catch (e) {}
    }
    return DateTime.now();
  }

  Map<String, dynamic> toJson() {
    return {
      'assignmentId': assignmentId,
      'userId': userId,
      'awardId': awardId,
      'awardedAt': awardedAt,
      'awardedBy': awardedBy,
      'metadata': metadata,
    };
  }
}
