import 'package:flutter/material.dart';
import '../utils/network_config.dart';

class PremierLeaguePlayer {
  final String id;
  final String name;
  final String position; // GK, DEF, MID, FWD
  final String teamId;
  final String teamName;
  final String teamShortName;
  final String nationality;
  final int age;
  final double price; // Legacy price in dollars (for conversion)
  final int points; // Player's points value (primary budget currency)
  final String? imageUrl;
  final String? photoUrl; // Player photo
  final Map<String, dynamic> stats; // Goals, assists, clean sheets, etc.
  final bool isInjured;
  final String? injuryStatus;
  final int form; // Form rating 1-10
  final int totalPoints; // Fantasy points earned

  const PremierLeaguePlayer({
    required this.id,
    required this.name,
    required this.position,
    required this.teamId,
    required this.teamName,
    required this.teamShortName,
    required this.nationality,
    required this.age,
    required this.price,
    required this.points,
    this.imageUrl,
    this.photoUrl,
    required this.stats,
    this.isInjured = false,
    this.injuryStatus,
    this.form = 5,
    this.totalPoints = 0,
  });

  factory PremierLeaguePlayer.fromJson(Map<String, dynamic> json) {
    // Handle both old and new data structures
    final id = json['id']?.toString() ?? '';
    final name = json['name'] as String? ?? '';
    final position = json['position'] as String? ?? '';

    // Handle team information
    final teamId = json['teamId']?.toString() ?? '';
    final teamShortName = json['teamShortName'] as String? ?? '';
    final teamName = json['teamName'] as String? ?? '';

    // Handle nationality and age
    final nationality = json['nationality'] as String? ?? '';
    final age = (json['age'] as num?)?.toInt() ?? 0;

    // Handle pricing (mock data uses marketValue)
    double price = 0.0;
    int points = 0;

    if (json['marketValue'] != null) {
      // Mock data uses marketValue in euros, convert to price
      final marketValue = (json['marketValue'] as num?)?.toInt() ?? 0;
      price = marketValue / 1000000.0; // Convert to millions
      // Use position-based points instead of price-based
      points = (json['points'] as num?)?.toInt() ?? 50; // Default to 50 points
    } else {
      price = (json['price'] as num?)?.toDouble() ?? 0.0;
      points = (json['points'] as num?)?.toInt() ?? 50; // Default to 50 points
    }

    // Handle photo URL
    final photoUrl = json['photoUrl'] as String? ?? '';
    final imageUrl = json['imageUrl'] as String? ?? photoUrl;

    // Handle stats (mock data doesn't have detailed stats, so create basic ones)
    Map<String, dynamic> stats = {};
    if (json['stats'] != null) {
      stats = Map<String, dynamic>.from(json['stats']);
    } else {
      // Create basic stats from available data
      stats = {
        'overallRating': (json['overallRating'] as num?)?.toInt() ?? 70,
        'marketValue': (json['marketValue'] as num?)?.toInt() ?? 0,
        'pointsColor': json['pointsColor'] as String? ?? '#008000',
      };
    }

    // Handle injury status
    final isInjured = json['isInjured'] as bool? ?? false;
    final injuryStatus = json['injuryStatus'] as String? ?? '';

    // Handle form (use overall rating as form)
    final form =
        (json['form'] as num?)?.toInt() ??
        ((json['overallRating'] as num?)?.toInt() ?? 5);

    // Handle total points
    final totalPoints = (json['totalPoints'] as num?)?.toInt() ?? 0;

    return PremierLeaguePlayer(
      id: id,
      name: name,
      position: position,
      teamId: teamId,
      teamName: teamName,
      teamShortName: teamShortName,
      nationality: nationality,
      age: age,
      price: price,
      points: points,
      imageUrl: imageUrl,
      photoUrl: photoUrl,
      stats: stats,
      isInjured: isInjured,
      injuryStatus: injuryStatus,
      form: form,
      totalPoints: totalPoints,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': position,
      'teamId': teamId,
      'teamName': teamName,
      'teamShortName': teamShortName,
      'nationality': nationality,
      'age': age,
      'price': price,
      'points': points,
      'imageUrl': imageUrl,
      'photoUrl': photoUrl,
      'stats': stats,
      'isInjured': isInjured,
      'injuryStatus': injuryStatus,
      'form': form,
      'totalPoints': totalPoints,
    };
  }

  // Helper methods
  String get positionDisplay {
    switch (position) {
      case 'GK':
        return 'Goalkeeper';
      case 'DEF':
        return 'Defender';
      case 'MID':
        return 'Midfielder';
      case 'FWD':
        return 'Forward';
      default:
        return position;
    }
  }

  // Get full image URLs
  String get fullPhotoUrl {
    if (photoUrl?.startsWith('http') == true) return photoUrl!;
    if (photoUrl?.startsWith('images/') == true) {
      // Try the dedicated image endpoint first
      final parts = photoUrl!.split('/');
      if (parts.length >= 3) {
        final type = parts[1]; // 'badges' or 'players' (skip 'images')
        final filename = parts[2]; // filename
        return '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      }
      // Fallback to static endpoint
      return '${NetworkConfig.staticFilesUrl}/$photoUrl';
    }
    if (photoUrl?.startsWith('/static/') == true) {
      return '${NetworkConfig.imageBaseUrl}$photoUrl';
    }
    return photoUrl ?? '';
  }

  String get fullImageUrl {
    if (imageUrl?.startsWith('http') == true) return imageUrl!;
    if (imageUrl?.startsWith('images/') == true) {
      // Try the dedicated image endpoint first
      final parts = imageUrl!.split('/');
      if (parts.length >= 3) {
        final type = parts[1]; // 'badges' or 'players' (skip 'images')
        final filename = parts[2]; // filename
        return '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      }
      // Fallback to static endpoint
      return '${NetworkConfig.staticFilesUrl}/$imageUrl';
    }
    if (imageUrl?.startsWith('/static/') == true) {
      return '${NetworkConfig.imageBaseUrl}$imageUrl';
    }
    return imageUrl ?? photoUrl ?? '';
  }

  String get positionShort => position;

  String get displayName => name;

  double get priceDisplay => price;

  String get teamDisplay => teamShortName;

  bool get isAvailable => !isInjured;

  String get formDisplay {
    if (form >= 8) return '🔥';
    if (form >= 6) return '⚡️';
    if (form >= 4) return '➖';
    return '📉';
  }

  // Points display methods
  String get pointsDisplay => '$points';

  // Get points tier for visual representation
  String get pointsTier {
    if (points >= 90) return 'Legendary';
    if (points >= 80) return 'Elite';
    if (points >= 70) return 'Premium';
    if (points >= 60) return 'Standard';
    if (points >= 50) return 'Budget';
    return 'Basic';
  }

  // Get points color based on tier
  Color get pointsColor {
    if (points >= 90) return Colors.purple;
    if (points >= 80) return Colors.red;
    if (points >= 70) return Colors.orange;
    if (points >= 60) return Colors.blue;
    if (points >= 50) return Colors.green;
    return Colors.grey;
  }

  PremierLeaguePlayer copyWith({
    String? id,
    String? name,
    String? position,
    String? teamId,
    String? teamName,
    String? teamShortName,
    String? nationality,
    int? age,
    double? price,
    int? points,
    String? imageUrl,
    String? photoUrl,
    Map<String, dynamic>? stats,
    bool? isInjured,
    String? injuryStatus,
    int? form,
    int? totalPoints,
  }) {
    return PremierLeaguePlayer(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
      teamShortName: teamShortName ?? this.teamShortName,
      nationality: nationality ?? this.nationality,
      age: age ?? this.age,
      price: price ?? this.price,
      points: points ?? this.points,
      imageUrl: imageUrl ?? this.imageUrl,
      photoUrl: photoUrl ?? this.photoUrl,
      stats: stats ?? this.stats,
      isInjured: isInjured ?? this.isInjured,
      injuryStatus: injuryStatus ?? this.injuryStatus,
      form: form ?? this.form,
      totalPoints: totalPoints ?? this.totalPoints,
    );
  }
}
