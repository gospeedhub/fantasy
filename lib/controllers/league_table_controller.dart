import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/league_table_model.dart';
import '../services/api_service.dart';
import 'auto_refresh_controller.dart';

class LeagueTableController extends GetxController {
  // Get ApiService lazily to avoid initialization order issues
  ApiService get _apiService => Get.find<ApiService>();
  
  // Observable state
  final Rx<LeagueTable?> leagueTable = Rx<LeagueTable?>(null);
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString selectedSeason = '2025/26'.obs;
  final RxInt selectedGameweek = 4.obs;

  @override
  void onInit() {
    super.onInit();
    loadLeagueTable();
    _registerWithAutoRefresh();
  }
  
  /// Register this controller with AutoRefreshController
  void _registerWithAutoRefresh() {
    try {
      final autoRefreshController = Get.find<AutoRefreshController>();
      autoRefreshController.leagueTableController = this;
      debugPrint('✅ LeagueTableController: Registered with AutoRefreshController');
    } catch (e) {
      debugPrint('⚠️ LeagueTableController: AutoRefreshController not found: $e');
    }
  }

  /// Load league table data
  Future<void> loadLeagueTable() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      debugPrint('🔄 LeagueTableController: Loading league table...');
      
      final data = await _apiService.getMockLeagueTable();
      final table = LeagueTable.fromJson(data);
      
      leagueTable.value = table;
      selectedSeason.value = table.season;
      selectedGameweek.value = table.gameweek;
      
      debugPrint('✅ LeagueTableController: Loaded league table with ${table.entries.length} teams');
    } catch (e) {
      debugPrint('❌ LeagueTableController: Error loading league table: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Refresh league table data
  Future<void> refreshLeagueTable() async {
    await loadLeagueTable();
  }

  /// Get team by position
  LeagueTableEntry? getTeamByPosition(int position) {
    return leagueTable.value?.getTeamByPosition(position);
  }

  /// Get team by team ID
  LeagueTableEntry? getTeamById(int teamId) {
    return leagueTable.value?.getTeamByPosition(teamId);
  }

  /// Get top N teams
  List<LeagueTableEntry> getTopTeams(int count) {
    return leagueTable.value?.getTopTeams(count) ?? [];
  }

  /// Get teams in specific range (e.g., top 4, relegation zone)
  List<LeagueTableEntry> getTeamsInRange(int start, int end) {
    return leagueTable.value?.getTeamsInRange(start, end) ?? [];
  }

  /// Get Champions League positions (top 4)
  List<LeagueTableEntry> getChampionsLeaguePositions() {
    return getTeamsInRange(1, 4);
  }

  /// Get Europa League positions (5th and 6th)
  List<LeagueTableEntry> getEuropaLeaguePositions() {
    return getTeamsInRange(5, 6);
  }

  /// Get Conference League position (7th)
  List<LeagueTableEntry> getConferenceLeaguePositions() {
    return getTeamsInRange(7, 7);
  }

  /// Get relegation zone (bottom 3)
  List<LeagueTableEntry> getRelegationZone() {
    final totalTeams = leagueTable.value?.entries.length ?? 20;
    return getTeamsInRange(totalTeams - 2, totalTeams);
  }

  /// Get mid-table teams (8th to 17th)
  List<LeagueTableEntry> getMidTableTeams() {
    return getTeamsInRange(8, 17);
  }

  /// Format form string with colors
  String formatFormString(String form) {
    if (form.isEmpty) return '';
    
    final formChars = form.split('');
    final formattedForm = formChars.map((char) {
      switch (char) {
        case 'W':
          return 'W'; // Win - Green
        case 'D':
          return 'D'; // Draw - Yellow
        case 'L':
          return 'L'; // Loss - Red
        default:
          return char;
      }
    }).join('');
    
    return formattedForm;
  }

  /// Get form color for a character
  Color getFormColor(String formChar) {
    switch (formChar) {
      case 'W':
        return Colors.green;
      case 'D':
        return Colors.orange;
      case 'L':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Get position color based on league position
  Color getPositionColor(int position) {
    if (position <= 4) {
      return Colors.blue; // Champions League
    } else if (position <= 6) {
      return Colors.purple; // Europa League
    } else if (position == 7) {
      return Colors.teal; // Conference League
    } else if (position >= 18) {
      return Colors.red; // Relegation zone
    } else {
      return Colors.grey; // Mid-table
    }
  }

  /// Get position description
  String getPositionDescription(int position) {
    if (position <= 4) {
      return 'Champions League';
    } else if (position <= 6) {
      return 'Europa League';
    } else if (position == 7) {
      return 'Conference League';
    } else if (position >= 18) {
      return 'Relegation Zone';
    } else {
      return 'Mid-table';
    }
  }

  /// Check if team is in Champions League positions
  bool isChampionsLeaguePosition(int position) {
    return position <= 4;
  }

  /// Check if team is in Europa League positions
  bool isEuropaLeaguePosition(int position) {
    return position >= 5 && position <= 6;
  }

  /// Check if team is in Conference League position
  bool isConferenceLeaguePosition(int position) {
    return position == 7;
  }

  /// Check if team is in relegation zone
  bool isRelegationPosition(int position) {
    final totalTeams = leagueTable.value?.entries.length ?? 20;
    return position >= totalTeams - 2;
  }

  /// Get league statistics
  Map<String, dynamic> getLeagueStats() {
    final entries = leagueTable.value?.entries ?? [];
    if (entries.isEmpty) return {};

    final totalGoals = entries.fold(0, (sum, entry) => sum + entry.goalsFor);
    final totalMatches = entries.fold(0, (sum, entry) => sum + entry.played);
    final averageGoalsPerMatch = totalMatches > 0 ? totalGoals / totalMatches : 0.0;

    return {
      'totalTeams': entries.length,
      'totalGoals': totalGoals,
      'totalMatches': totalMatches,
      'averageGoalsPerMatch': averageGoalsPerMatch,
      'season': selectedSeason.value,
      'gameweek': selectedGameweek.value,
    };
  }
}
