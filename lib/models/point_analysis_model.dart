import 'package:flutter/material.dart';

/// Model representing weekly points data for a fantasy team
class WeeklyPoints {
  final int week;
  final double goals;
  final double assists;
  final double cleanSheets;
  final double saves;
  final double yellowCards;
  final double redCards;
  final double ownGoals;
  final double totalPoints;
  final DateTime date;

  WeeklyPoints({
    required this.week,
    required this.goals,
    required this.assists,
    required this.cleanSheets,
    required this.saves,
    required this.yellowCards,
    required this.redCards,
    required this.ownGoals,
    required this.totalPoints,
    required this.date,
  });

  factory WeeklyPoints.fromJson(Map<String, dynamic> json) {
    return WeeklyPoints(
      week: json['week'] ?? 0,
      goals: (json['goals'] ?? 0).toDouble(),
      assists: (json['assists'] ?? 0).toDouble(),
      cleanSheets: (json['cleanSheets'] ?? 0).toDouble(),
      saves: (json['saves'] ?? 0).toDouble(),
      yellowCards: (json['yellowCards'] ?? 0).toDouble(),
      redCards: (json['redCards'] ?? 0).toDouble(),
      ownGoals: (json['ownGoals'] ?? 0).toDouble(),
      totalPoints: (json['totalPoints'] ?? 0).toDouble(),
      date: DateTime.tryParse(json['date'] ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'week': week,
      'goals': goals,
      'assists': assists,
      'cleanSheets': cleanSheets,
      'saves': saves,
      'yellowCards': yellowCards,
      'redCards': redCards,
      'ownGoals': ownGoals,
      'totalPoints': totalPoints,
      'date': date.toIso8601String(),
    };
  }
}

/// Model representing a point source category with its contribution
class PointSource {
  final String category;
  final double points;
  final Color color;
  final double percentage;

  PointSource({
    required this.category,
    required this.points,
    required this.color,
    required this.percentage,
  });

  factory PointSource.fromJson(Map<String, dynamic> json) {
    return PointSource(
      category: json['category'] ?? '',
      points: (json['points'] ?? 0).toDouble(),
      color: Color(json['color'] ?? 0xFF8884d8),
      percentage: (json['percentage'] ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'category': category,
      'points': points,
      'color': color.value,
      'percentage': percentage,
    };
  }
}

/// Model representing data source information
class DataSource {
  final String name;
  final double reliability;
  final DateTime lastUpdated;
  final DataSourceStatus status;
  final String coverage;

  DataSource({
    required this.name,
    required this.reliability,
    required this.lastUpdated,
    required this.status,
    required this.coverage,
  });

  factory DataSource.fromJson(Map<String, dynamic> json) {
    return DataSource(
      name: json['name'] ?? '',
      reliability: (json['reliability'] ?? 0).toDouble(),
      lastUpdated: DateTime.tryParse(json['lastUpdated'] ?? '') ?? DateTime.now(),
      status: DataSourceStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => DataSourceStatus.active,
      ),
      coverage: json['coverage'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'reliability': reliability,
      'lastUpdated': lastUpdated.toIso8601String(),
      'status': status.name,
      'coverage': coverage,
    };
  }
}

/// Enum for data source status
enum DataSourceStatus { active, delayed, offline }

/// Provider class for fantasy point analysis data
class FantasyPointAnalysisProvider {
  /// Generate sample weekly data for demonstration
  static List<WeeklyPoints> generateSampleWeeklyData() {
    return [
      WeeklyPoints(
        week: 1,
        goals: 12.0,
        assists: 8.0,
        cleanSheets: 4.0,
        saves: 2.0,
        yellowCards: -2.0,
        redCards: 0.0,
        ownGoals: -1.0,
        totalPoints: 23.0,
        date: DateTime(2024, 9, 8),
      ),
      WeeklyPoints(
        week: 2,
        goals: 15.0,
        assists: 6.0,
        cleanSheets: 6.0,
        saves: 3.0,
        yellowCards: -1.0,
        redCards: 0.0,
        ownGoals: 0.0,
        totalPoints: 29.0,
        date: DateTime(2024, 9, 15),
      ),
      WeeklyPoints(
        week: 3,
        goals: 18.0,
        assists: 10.0,
        cleanSheets: 2.0,
        saves: 1.0,
        yellowCards: -3.0,
        redCards: -1.0,
        ownGoals: 0.0,
        totalPoints: 27.0,
        date: DateTime(2024, 9, 22),
      ),
      WeeklyPoints(
        week: 4,
        goals: 14.0,
        assists: 7.0,
        cleanSheets: 5.0,
        saves: 4.0,
        yellowCards: -2.0,
        redCards: 0.0,
        ownGoals: -1.0,
        totalPoints: 27.0,
        date: DateTime(2024, 9, 29),
      ),
      WeeklyPoints(
        week: 5,
        goals: 16.0,
        assists: 9.0,
        cleanSheets: 3.0,
        saves: 2.0,
        yellowCards: -1.0,
        redCards: 0.0,
        ownGoals: 0.0,
        totalPoints: 29.0,
        date: DateTime(2024, 10, 6),
      ),
      WeeklyPoints(
        week: 6,
        goals: 20.0,
        assists: 8.0,
        cleanSheets: 4.0,
        saves: 3.0,
        yellowCards: -2.0,
        redCards: 0.0,
        ownGoals: 0.0,
        totalPoints: 33.0,
        date: DateTime(2024, 10, 13),
      ),
      WeeklyPoints(
        week: 7,
        goals: 13.0,
        assists: 11.0,
        cleanSheets: 6.0,
        saves: 2.0,
        yellowCards: -1.0,
        redCards: 0.0,
        ownGoals: -1.0,
        totalPoints: 31.0,
        date: DateTime(2024, 10, 20),
      ),
      WeeklyPoints(
        week: 8,
        goals: 17.0,
        assists: 6.0,
        cleanSheets: 3.0,
        saves: 3.0,
        yellowCards: -2.0,
        redCards: 0.0,
        ownGoals: 0.0,
        totalPoints: 27.0,
        date: DateTime(2024, 10, 27),
      ),
    ];
  }

  /// Generate sample point sources data
  static List<PointSource> generateSamplePointSources() {
    return [
      PointSource(
        category: 'Goals',
        points: 125.0,
        color: const Color(0xFF134D85),
        percentage: 42.1,
      ),
      PointSource(
        category: 'Assists',
        points: 65.0,
        color: const Color(0xFF2E7D32),
        percentage: 21.9,
      ),
      PointSource(
        category: 'Clean Sheets',
        points: 33.0,
        color: const Color(0xFF1976D2),
        percentage: 11.1,
      ),
      PointSource(
        category: 'Saves',
        points: 19.0,
        color: const Color(0xFF7B1FA2),
        percentage: 6.4,
      ),
      PointSource(
        category: 'Yellow Cards',
        points: -14.0,
        color: const Color(0xFFFF9800),
        percentage: -4.7,
      ),
      PointSource(
        category: 'Red Cards',
        points: -1.0,
        color: const Color(0xFFD32F2F),
        percentage: -0.3,
      ),
      PointSource(
        category: 'Own Goals',
        points: -3.0,
        color: const Color(0xFF424242),
        percentage: -1.0,
      ),
    ];
  }

  /// Generate sample data sources
  static List<DataSource> generateSampleDataSources() {
    return [
      DataSource(
        name: 'Premier League API',
        reliability: 99.2,
        lastUpdated: DateTime(2024, 10, 27, 14, 32, 15),
        status: DataSourceStatus.active,
        coverage: 'Premier League, Championship',
      ),
      DataSource(
        name: 'Fantasy Premier League',
        reliability: 98.8,
        lastUpdated: DateTime(2024, 10, 27, 14, 30, 45),
        status: DataSourceStatus.active,
        coverage: 'Official FPL Data',
      ),
      DataSource(
        name: 'Football API',
        reliability: 97.5,
        lastUpdated: DateTime(2024, 10, 27, 14, 35, 2),
        status: DataSourceStatus.active,
        coverage: 'Multi-league Coverage',
      ),
      DataSource(
        name: 'Stats Provider',
        reliability: 94.1,
        lastUpdated: DateTime(2024, 10, 27, 14, 25, 18),
        status: DataSourceStatus.delayed,
        coverage: 'Historical Data',
      ),
      DataSource(
        name: 'Live Updates',
        reliability: 96.7,
        lastUpdated: DateTime(2024, 10, 27, 14, 31, 33),
        status: DataSourceStatus.active,
        coverage: 'Real-time Updates',
      ),
    ];
  }

  /// Calculate total points from weekly data
  static double calculateTotalPoints(List<WeeklyPoints> weeklyData) {
    return weeklyData.fold(0, (sum, week) => sum + week.totalPoints);
  }

  /// Calculate average weekly points
  static double calculateAverageWeeklyPoints(List<WeeklyPoints> weeklyData) {
    if (weeklyData.isEmpty) return 0;
    return calculateTotalPoints(weeklyData) / weeklyData.length;
  }

  /// Get best week from data
  static WeeklyPoints? getBestWeek(List<WeeklyPoints> weeklyData) {
    if (weeklyData.isEmpty) return null;
    return weeklyData.reduce((a, b) => a.totalPoints > b.totalPoints ? a : b);
  }

  /// Get worst week from data
  static WeeklyPoints? getWorstWeek(List<WeeklyPoints> weeklyData) {
    if (weeklyData.isEmpty) return null;
    return weeklyData.reduce((a, b) => a.totalPoints < b.totalPoints ? a : b);
  }
}
