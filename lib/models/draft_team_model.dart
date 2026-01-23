import 'package:get_storage/get_storage.dart';
import 'package:get/get.dart';
import 'formation_model.dart';
import 'coach_model.dart';
import '../services/api_service.dart';

/// Represents a draft team that is automatically saved during team building
class DraftTeam {
  final String? teamId; // The Premier League team ID being drafted from
  final String teamName;
  final List<String> selectedPlayerIds;
  final List<String> substitutePlayerIds;
  final Formation? formation;
  final Coach? coach;
  final int totalTeamValue;
  final int remainingBudget;
  final DateTime lastSavedAt;
  final bool isComplete;
  final String? captainId;
  final String? viceCaptainId;

  const DraftTeam({
    this.teamId,
    required this.teamName,
    required this.selectedPlayerIds,
    required this.substitutePlayerIds,
    this.formation,
    this.coach,
    required this.totalTeamValue,
    required this.remainingBudget,
    required this.lastSavedAt,
    required this.isComplete,
    this.captainId,
    this.viceCaptainId,
  });

  factory DraftTeam.empty() {
    return DraftTeam(
      teamName: 'My Team',
      selectedPlayerIds: [],
      substitutePlayerIds: [],
      totalTeamValue: 0,
      remainingBudget: 50,
      lastSavedAt: DateTime.now(),
      isComplete: false,
    );
  }

  factory DraftTeam.fromJson(Map<String, dynamic> json) {
    return DraftTeam(
      teamId: json['teamId'] as String?,
      teamName: json['teamName'] as String? ?? 'My Team',
      selectedPlayerIds: List<String>.from(json['selectedPlayerIds'] ?? []),
      substitutePlayerIds: List<String>.from(json['substitutePlayerIds'] ?? []),
      formation: json['formation'] != null
          ? Formation.fromJson(json['formation'])
          : null,
      coach: json['coach'] != null ? Coach.fromJson(json['coach']) : null,
      totalTeamValue: json['totalTeamValue'] as int? ?? 0,
      remainingBudget: json['remainingBudget'] as int? ?? 50,
      lastSavedAt: json['lastSavedAt'] != null
          ? DateTime.parse(json['lastSavedAt'])
          : DateTime.now(),
      isComplete: json['isComplete'] as bool? ?? false,
      captainId: json['captainId'] as String?,
      viceCaptainId: json['viceCaptainId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'teamId': teamId,
      'teamName': teamName,
      'selectedPlayerIds': selectedPlayerIds,
      'substitutePlayerIds': substitutePlayerIds,
      'formation': formation?.toJson(),
      'coach': coach?.toJson(),
      'totalTeamValue': totalTeamValue,
      'remainingBudget': remainingBudget,
      'lastSavedAt': lastSavedAt.toIso8601String(),
      'isComplete': isComplete,
      'captainId': captainId,
      'viceCaptainId': viceCaptainId,
    };
  }

  DraftTeam copyWith({
    String? teamId,
    String? teamName,
    List<String>? selectedPlayerIds,
    List<String>? substitutePlayerIds,
    Formation? formation,
    Coach? coach,
    int? totalTeamValue,
    int? remainingBudget,
    DateTime? lastSavedAt,
    bool? isComplete,
    String? captainId,
    String? viceCaptainId,
  }) {
    return DraftTeam(
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
      selectedPlayerIds: selectedPlayerIds ?? this.selectedPlayerIds,
      substitutePlayerIds: substitutePlayerIds ?? this.substitutePlayerIds,
      formation: formation ?? this.formation,
      coach: coach ?? this.coach,
      totalTeamValue: totalTeamValue ?? this.totalTeamValue,
      remainingBudget: remainingBudget ?? this.remainingBudget,
      lastSavedAt: lastSavedAt ?? this.lastSavedAt,
      isComplete: isComplete ?? this.isComplete,
      captainId: captainId ?? this.captainId,
      viceCaptainId: viceCaptainId ?? this.viceCaptainId,
    );
  }

  // Helper methods
  int get totalPlayers => selectedPlayerIds.length + substitutePlayerIds.length;
  bool get hasPlayers =>
      selectedPlayerIds.isNotEmpty || substitutePlayerIds.isNotEmpty;
  bool get hasFormation => formation != null;
  bool get hasCoach => coach != null;
  bool get hasCaptain => captainId != null && captainId!.isNotEmpty;
  bool get hasViceCaptain => viceCaptainId != null && viceCaptainId!.isNotEmpty;
  bool get isBudgetExceeded => remainingBudget < 0;
  bool get isBudgetFull => remainingBudget == 0;

  // Check if draft meets minimum requirements for completion
  bool get meetsMinimumRequirements {
    return selectedPlayerIds.length == 11 && // Must have 11 starting players
        !isBudgetExceeded && // Must not exceed budget
        hasFormation && // Must have formation
        hasCoach; // Must have coach
  }

  // Get completion percentage
  double get completionPercentage {
    int totalRequirements = 4; // 11 players, formation, coach, budget
    int completedRequirements = 0;

    if (selectedPlayerIds.length == 11) completedRequirements++;
    if (hasFormation) completedRequirements++;
    if (hasCoach) completedRequirements++;
    if (!isBudgetExceeded) completedRequirements++;

    return completedRequirements / totalRequirements;
  }

  // Get draft status message
  String get statusMessage {
    if (isComplete) return 'Team Complete';
    if (meetsMinimumRequirements) return 'Ready to Complete';
    if (selectedPlayerIds.length == 11) return 'Need Formation & Coach';
    if (hasFormation && hasCoach)
      return 'Need ${11 - selectedPlayerIds.length} More Players';
    if (hasFormation)
      return 'Need Coach & ${11 - selectedPlayerIds.length} Players';
    if (hasCoach)
      return 'Need Formation & ${11 - selectedPlayerIds.length} Players';
    return 'Building Team...';
  }

  @override
  String toString() {
    return 'DraftTeam(teamId: $teamId, teamName: $teamName, players: ${totalPlayers}, complete: $isComplete)';
  }
}

/// Service class for managing draft team persistence
class DraftTeamService {
  static const String _storageKey = 'draft_team_v1';
  static final GetStorage _storage = GetStorage();

  /// Save draft team to Firebase
  static Future<void> saveDraftTeam(DraftTeam draftTeam) async {
    try {
      // Save to Firebase via API using the real API service
      final apiService = Get.find<ApiService>();
      await apiService.saveDraftTeam(draftTeam.toJson());

      // Also save to local storage as backup
      await _storage.write(_storageKey, draftTeam.toJson());
      print('[SUCCESS] Draft team saved to Firebase: ${draftTeam.teamName}');
    } catch (e) {
      print('[ERROR] Error saving draft team to Firebase: $e');
      // Fallback to local storage
      try {
        await _storage.write(_storageKey, draftTeam.toJson());
        print('[SUCCESS] Draft team saved to local storage as fallback');
      } catch (localError) {
        print('[ERROR] Error saving to local storage: $localError');
      }
    }
  }

  /// Load draft team from Firebase
  static Future<DraftTeam?> loadDraftTeam() async {
    try {
      // Try to load from Firebase first using the real API service
      final apiService = Get.find<ApiService>();
      final response = await apiService.getDraftTeam();

      if (response != null) {
        final draftTeam = DraftTeam.fromJson(response);
        // Update local storage with Firebase data
        await _storage.write(_storageKey, draftTeam.toJson());
        print(
          '[SUCCESS] Draft team loaded from Firebase: ${draftTeam.teamName}',
        );
        return draftTeam;
      }

      // Fallback to local storage
      final localData = _storage.read(_storageKey);
      if (localData != null) {
        final draftTeam = DraftTeam.fromJson(
          Map<String, dynamic>.from(localData),
        );
        print(
          '[SUCCESS] Draft team loaded from local storage: ${draftTeam.teamName}',
        );
        return draftTeam;
      }

      print('[INFO] No draft team found');
      return null;
    } catch (e) {
      print('[ERROR] Error loading draft team: $e');
      // Fallback to local storage
      try {
        final data = _storage.read(_storageKey);
        if (data != null) {
          return DraftTeam.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (localError) {
        print('[ERROR] Error loading from local storage: $localError');
      }
      return null;
    }
  }

  /// Check if draft team exists
  static Future<bool> hasDraftTeam() async {
    try {
      final apiService = Get.find<ApiService>();
      final response = await apiService.getDraftTeam();
      return response != null;
    } catch (e) {
      // Fallback to local storage
      return _storage.hasData(_storageKey);
    }
  }

  /// Clear draft team from Firebase and local storage
  static Future<void> clearDraftTeam() async {
    try {
      // Clear from Firebase using the real API service
      final apiService = Get.find<ApiService>();
      await apiService.deleteDraftTeam();

      // Clear from local storage
      await _storage.remove(_storageKey);
      print('[SUCCESS] Draft team cleared from Firebase and local storage');
    } catch (e) {
      print('[ERROR] Error clearing draft team: $e');
      // Still try to clear local storage
      try {
        await _storage.remove(_storageKey);
        print('[SUCCESS] Draft team cleared from local storage');
      } catch (localError) {
        print('[ERROR] Error clearing local storage: $localError');
      }
    }
  }

  /// Get draft team info without loading full data
  static Future<Map<String, dynamic>?> getDraftTeamInfo() async {
    try {
      final apiService = Get.find<ApiService>();
      final response = await apiService.getDraftTeam();

      if (response != null) {
        final startingXICount =
            (response['selectedPlayerIds'] as List?)?.length ?? 0;
        final substituteCount =
            (response['substitutePlayerIds'] as List?)?.length ?? 0;

        return {
          'teamId': response['teamId'],
          'teamName': response['teamName'],
          'playerCount':
              startingXICount, // Only count starting XI for card visibility
          'substituteCount': substituteCount,
          'totalPlayerCount':
              startingXICount + substituteCount, // Total for other purposes
          'hasFormation': response['formation'] != null,
          'hasCoach': response['coach'] != null,
          'isComplete': response['isComplete'] ?? false,
          'lastSavedAt': response['lastSavedAt'],
        };
      }

      // Fallback to local storage
      final data = _storage.read(_storageKey);
      if (data != null) {
        final map = Map<String, dynamic>.from(data);
        final startingXICount =
            (map['selectedPlayerIds'] as List?)?.length ?? 0;
        final substituteCount =
            (map['substitutePlayerIds'] as List?)?.length ?? 0;

        return {
          'teamId': map['teamId'],
          'teamName': map['teamName'],
          'playerCount':
              startingXICount, // Only count starting XI for card visibility
          'substituteCount': substituteCount,
          'totalPlayerCount':
              startingXICount + substituteCount, // Total for other purposes
          'hasFormation': map['formation'] != null,
          'hasCoach': map['coach'] != null,
          'isComplete': map['isComplete'] ?? false,
          'lastSavedAt': map['lastSavedAt'],
        };
      }
    } catch (e) {
      print('[ERROR] Error getting draft team info: $e');
    }
    return null;
  }
}
