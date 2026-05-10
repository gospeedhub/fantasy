import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// Unified award model for both admin and user-facing screens
/// Supports the awards screen structure with proper serialization
class AwardModel {
  final String id;
  final String title;
  final String subtitle;
  final String iconCode; // Material icon code name (e.g., 'emoji_events')
  final String colorHex; // Hex color string (e.g., '#FFD700')
  final String prize;
  final List<String> rules;
  final String? notes;
  final String category; // 'weekly', 'season', or 'tournament'
  final int?
  position; // Rank position (1, 2, 3, etc.) - null means award applies to all positions
  final int displayOrder;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? updatedBy;

  AwardModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.iconCode,
    required this.colorHex,
    required this.prize,
    required this.rules,
    this.notes,
    required this.category,
    this.position, // Rank position (1, 2, 3, etc.) - null means award applies to all positions
    this.displayOrder = 0,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
    this.updatedBy,
  });

  /// Get IconData from icon code
  IconData get icon {
    return _getIconFromCode(iconCode);
  }

  /// Get Color - always returns constant system color
  /// All awards use the same accent color for consistency
  Color get color {
    return AppTheme.accentColor;
  }

  /// Create from JSON (backend/Firestore)
  factory AwardModel.fromJson(Map<String, dynamic> json) {
    return AwardModel(
      id: json['id'] as String? ?? json['awardId'] as String? ?? '',
      title: json['title'] as String? ?? json['name'] as String? ?? '',
      subtitle:
          json['subtitle'] as String? ?? json['description'] as String? ?? '',
      iconCode:
          json['iconCode'] as String? ??
          json['icon'] as String? ??
          'emoji_events',
      colorHex:
          json['colorHex'] as String? ?? json['color'] as String? ?? '#FFD700',
      prize: json['prize'] as String? ?? '',
      rules: json['rules'] != null
          ? (json['rules'] as List).map((e) => e.toString()).toList()
          : [],
      notes: json['notes'] as String?,
      category: json['category'] as String? ?? 'weekly',
      position: json['position'] as int?,
      displayOrder: json['displayOrder'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
      updatedBy: json['updatedBy'] as String?,
    );
  }

  /// Convert to JSON for backend/Firestore
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'iconCode': iconCode,
      'colorHex': colorHex,
      'prize': prize,
      'rules': rules,
      'notes': notes,
      'category': category,
      'position': position,
      'displayOrder': displayOrder,
      'isActive': isActive,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'updatedBy': updatedBy,
    };
  }

  /// Create copy with updated fields
  AwardModel copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? iconCode,
    String? colorHex,
    String? prize,
    List<String>? rules,
    String? notes,
    String? category,
    int? position,
    int? displayOrder,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return AwardModel(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      iconCode: iconCode ?? this.iconCode,
      colorHex: colorHex ?? this.colorHex,
      prize: prize ?? this.prize,
      rules: rules ?? this.rules,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      position: position ?? this.position,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  /// Get IconData from icon code name
  static IconData _getIconFromCode(String code) {
    // Map common icon codes to Material icons
    final iconMap = <String, IconData>{
      'emoji_events': Icons.emoji_events,
      'star': Icons.star,
      'trending_up': Icons.trending_up,
      'shield': Icons.shield,
      'swap_horiz': Icons.swap_horiz,
      'star_border': Icons.star_border,
      'new_releases': Icons.new_releases,
      'calendar_today': Icons.calendar_today,
      'trophy': Icons.emoji_events,
      'medal': Icons.emoji_events,
      'award': Icons.emoji_events,
      'sports_soccer': Icons.sports_soccer,
      'military_tech': Icons.military_tech,
    };

    return iconMap[code] ?? Icons.emoji_events;
  }

  /// Create from IconData and Color (for UI convenience)
  factory AwardModel.fromUI({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String prize,
    required List<String> rules,
    String? notes,
    required String category,
    int? position,
    int displayOrder = 0,
    bool isActive = true,
  }) {
    return AwardModel(
      id: id,
      title: title,
      subtitle: subtitle,
      iconCode: _getCodeFromIcon(icon),
      colorHex: _getHexFromColor(color),
      prize: prize,
      rules: rules,
      notes: notes,
      category: category,
      position: position,
      displayOrder: displayOrder,
      isActive: isActive,
    );
  }

  /// Get icon code from IconData
  static String _getCodeFromIcon(IconData icon) {
    // Reverse mapping - find the code for the icon
    final iconMap = <IconData, String>{
      Icons.emoji_events: 'emoji_events',
      Icons.star: 'star',
      Icons.trending_up: 'trending_up',
      Icons.shield: 'shield',
      Icons.swap_horiz: 'swap_horiz',
      Icons.star_border: 'star_border',
      Icons.new_releases: 'new_releases',
      Icons.calendar_today: 'calendar_today',
    };

    return iconMap[icon] ?? 'emoji_events';
  }

  /// Get hex string from Color
  static String _getHexFromColor(Color color) {
    return '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
  }

  /// Parse DateTime from various formats (String, Firestore Timestamp, Map, or null)
  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;

    // If it's already a DateTime
    if (value is DateTime) return value;

    // If it's a String (ISO format)
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }

    // If it's a Map (Firestore Timestamp serialized as JSON)
    if (value is Map) {
      // Check if it has _seconds (Firestore Timestamp format)
      if (value.containsKey('_seconds')) {
        final seconds = value['_seconds'] as int?;
        final nanoseconds = value['_nanoseconds'] as int? ?? 0;
        if (seconds != null) {
          return DateTime.fromMillisecondsSinceEpoch(
            seconds * 1000 + (nanoseconds ~/ 1000000),
          );
        }
      }
      // Check if it has seconds (alternative format)
      if (value.containsKey('seconds')) {
        final seconds = value['seconds'] as int?;
        final nanoseconds = value['nanoseconds'] as int? ?? 0;
        if (seconds != null) {
          return DateTime.fromMillisecondsSinceEpoch(
            seconds * 1000 + (nanoseconds ~/ 1000000),
          );
        }
      }
      return null;
    }

    // If it has a toDate method (Firestore Timestamp object)
    try {
      if (value.toString().contains('toDate')) {
        return (value as dynamic).toDate();
      }
    } catch (e) {
      // Ignore and return null
    }

    return null;
  }
}
