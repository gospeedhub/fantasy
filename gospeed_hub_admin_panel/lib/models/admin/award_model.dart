import 'package:flutter/material.dart';

/// Type alias for backward compatibility with code using AwardModel
typedef AwardModel = Award;

class Award {
  final String awardId;
  final String name;
  final String description;
  final String category;
  final String type; // 'achievement', 'milestone', 'special'
  final Map<String, dynamic> criteria;
  final String? imageUrl;
  final int displayOrder;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? updatedBy;

  // Additional properties for compatibility with controller and screen
  // id is an alias for awardId
  String get id => awardId;

  // title is an alias for name
  String get title => name;

  // subtitle is an alias for description
  String get subtitle => description;

  // position can be extracted from criteria
  int? get position {
    if (criteria.containsKey('position')) {
      return criteria['position'] as int?;
    }
    return null;
  }

  // prize can be extracted from criteria
  String get prize {
    return criteria['prize'] as String? ?? '';
  }

  // rules can be extracted from criteria
  List<String> get rules {
    final rulesData = criteria['rules'];
    if (rulesData is List) {
      return rulesData.map((e) => e.toString()).toList();
    }
    return [];
  }

  // notes can be extracted from criteria
  String? get notes {
    return criteria['notes'] as String?;
  }

  // iconCode can be extracted from criteria - handles both string and int
  // Returns int for IconData compatibility
  int get iconCode {
    final iconCodeValue = criteria['iconCode'];
    if (iconCodeValue is int) {
      return iconCodeValue;
    }
    if (iconCodeValue is String) {
      // Convert icon name to icon code
      return _iconNameToCode(iconCodeValue);
    }
    return 0xe227; // Default to emoji_events icon code
  }

  // Returns iconCode as string (for screen compatibility)
  String get iconCodeString {
    final iconCodeValue = criteria['iconCode'];
    if (iconCodeValue is String) {
      return iconCodeValue;
    }
    if (iconCodeValue is int) {
      // Convert icon code to icon name
      return _iconCodeToName(iconCodeValue);
    }
    return 'emoji_events'; // Default
  }

  // Helper to convert icon name to icon code
  static int _iconNameToCode(String iconName) {
    const iconMap = {
      'emoji_events': 0xe227,
      'star': 0xe838,
      'trending_up': 0xe8e5,
      'shield': 0xe9e0,
      'swap_horiz': 0xe8d4,
      'star_border': 0xe83a,
      'new_releases': 0xe031,
      'calendar_today': 0xe935,
    };
    return iconMap[iconName] ?? 0xe227; // Default to emoji_events
  }

  // Helper to convert icon code to icon name
  static String _iconCodeToName(int iconCode) {
    const iconMap = {
      0xe227: 'emoji_events',
      0xe838: 'star',
      0xe8e5: 'trending_up',
      0xe9e0: 'shield',
      0xe8d4: 'swap_horiz',
      0xe83a: 'star_border',
      0xe031: 'new_releases',
      0xe935: 'calendar_today',
    };
    return iconMap[iconCode] ?? 'emoji_events'; // Default
  }

  // icon returns IconData from iconCode
  IconData get icon {
    return IconData(iconCode, fontFamily: 'MaterialIcons');
  }

  // colorHex can be extracted from criteria
  String get colorHex {
    return criteria['colorHex'] as String? ??
        '#134D85'; // Default to accent color
  }

  // color returns Color from colorHex
  Color get color {
    try {
      return Color(int.parse(colorHex.replaceFirst('#', '0xFF')));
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
    required this.criteria,
    this.imageUrl,
    required this.displayOrder,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.updatedBy,
  });

  factory Award.fromJson(Map<String, dynamic> json) {
    return Award(
      awardId: json['awardId'] as String? ?? json['id'] as String? ?? '',
      name: json['name'] as String? ?? json['title'] as String? ?? '',
      description:
          json['description'] as String? ?? json['subtitle'] as String? ?? '',
      category: json['category'] as String? ?? 'weekly',
      type: json['type'] as String? ?? 'achievement',
      criteria:
          json['criteria'] as Map<String, dynamic>? ??
          {
            'position': json['position'] as int?,
            'prize': json['prize'] as String? ?? '',
            'rules': json['rules'] as List<dynamic>? ?? [],
            'notes': json['notes'] as String?,
            'iconCode': json['iconCode'], // Keep as-is (can be int or string)
            'colorHex': json['colorHex'] as String? ?? '#134D85',
          },
      imageUrl: json['imageUrl'] as String?,
      displayOrder: json['displayOrder'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
      updatedBy: json['updatedBy'] as String?,
    );
  }

  // Helper to parse DateTime from various formats (Firestore Timestamp, ISO string, or DateTime)
  static DateTime _parseDateTime(dynamic dateValue) {
    if (dateValue == null) return DateTime.now();

    // If it's already a DateTime, return it
    if (dateValue is DateTime) return dateValue;

    // If it's a Firestore Timestamp, convert it
    if (dateValue.toString().contains('Timestamp')) {
      try {
        return (dateValue as dynamic).toDate() as DateTime;
      } catch (e) {
        // Fall through to string parsing
      }
    }

    // If it's a string (ISO format), parse it
    if (dateValue is String) {
      try {
        return DateTime.parse(dateValue);
      } catch (e) {
        return DateTime.now();
      }
    }

    // Default fallback
    return DateTime.now();
  }

  // Factory constructor for creating Award from screen's format
  factory Award.fromScreenFormat({
    required String id,
    required String title,
    required String subtitle,
    required int iconCode,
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
      criteria: {
        'position': position,
        'prize': prize,
        'rules': rules,
        'notes': notes,
        'iconCode': iconCode,
        'colorHex': colorHex,
      },
      imageUrl: null,
      displayOrder: displayOrder,
      isActive: isActive,
      createdAt: createdAt ?? DateTime.now(),
      updatedAt: updatedAt,
      updatedBy: null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'awardId': awardId,
      'name': name,
      'description': description,
      'category': category,
      'type': type,
      'criteria': criteria,
      'imageUrl': imageUrl,
      'displayOrder': displayOrder,
      'isActive': isActive,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'updatedBy': updatedBy,
    };
  }

  Award copyWith({
    String? awardId,
    String? name,
    String? description,
    String? category,
    String? type,
    Map<String, dynamic>? criteria,
    String? imageUrl,
    int? displayOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return Award(
      awardId: awardId ?? this.awardId,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      type: type ?? this.type,
      criteria: criteria ?? this.criteria,
      imageUrl: imageUrl ?? this.imageUrl,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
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
      assignmentId: json['assignmentId'] as String,
      userId: json['userId'] as String,
      awardId: json['awardId'] as String,
      awardedAt: (json['awardedAt'] as dynamic).toDate(),
      awardedBy: json['awardedBy'] as String,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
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
