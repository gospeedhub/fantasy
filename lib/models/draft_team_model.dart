import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get_storage/get_storage.dart';
import 'package:get/get.dart';
import 'formation_model.dart';
import '../services/auth_service.dart';
import '../constants/firestore_collections.dart';

/// Represents a draft team that is automatically saved during team building
class DraftTeam {
  final String? teamId; // The Premier League team ID being drafted from
  final String teamName;
  final List<String> selectedPlayerIds;
  final List<String> substitutePlayerIds;
  final Formation? formation;
  final String? managerName;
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
    this.managerName,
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
      managerName:
          json['managerName'] as String? ??
          (json['coach'] != null ? json['coach']['name'] : null),
      totalTeamValue: (json['totalTeamValue'] as num?)?.toInt() ?? 0,
      remainingBudget: (json['remainingBudget'] as num?)?.toInt() ?? 50,
      lastSavedAt: json['lastSavedAt'] != null
          ? _parseDateTime(json['lastSavedAt'])
          : DateTime.now(),
      isComplete: json['isComplete'] as bool? ?? false,
      captainId: json['captainId'] as String?,
      viceCaptainId: json['viceCaptainId'] as String?,
    );
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    } else if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return DateTime.now();
      }
    } else if (value is DateTime) {
      return value;
    } else {
      return DateTime.now();
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'teamId': teamId,
      'teamName': teamName,
      'selectedPlayerIds': selectedPlayerIds,
      'substitutePlayerIds': substitutePlayerIds,
      'formation': formation?.toJson(),
      'managerName': managerName,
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
    String? managerName,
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
      managerName: managerName ?? this.managerName,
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
  bool get hasManager => managerName != null && managerName!.isNotEmpty;
  bool get hasCaptain => captainId != null && captainId!.isNotEmpty;
  bool get hasViceCaptain => viceCaptainId != null && viceCaptainId!.isNotEmpty;
  bool get isBudgetExceeded => remainingBudget < 0;
  bool get isBudgetFull => remainingBudget == 0;

  // Check if draft meets minimum requirements for completion
  bool get meetsMinimumRequirements {
    return selectedPlayerIds.length == 11 && // Must have 11 starting players
        substitutePlayerIds.length == 5 && // Must have 5 substitutes (Total 16)
        !isBudgetExceeded && // Must not exceed budget
        hasFormation && // Must have formation
        hasManager; // Must have manager
  }

  // Get completion percentage
  double get completionPercentage {
    int totalRequirements = 5; // 11 starters, 5 subs, formation, coach, budget
    int completedRequirements = 0;

    if (selectedPlayerIds.length == 11) completedRequirements++;
    if (substitutePlayerIds.length == 5) completedRequirements++;
    if (hasFormation) completedRequirements++;
    if (hasManager) completedRequirements++;
    if (!isBudgetExceeded) completedRequirements++;

    return completedRequirements / totalRequirements;
  }

  // Get draft status message
  String get statusMessage {
    if (isComplete) return 'Team Complete';
    if (meetsMinimumRequirements) return 'Ready to Complete';

    if (selectedPlayerIds.length != 11) {
      return 'Need ${11 - selectedPlayerIds.length} More Starters';
    }

    if (substitutePlayerIds.length != 5) {
      return 'Need ${5 - substitutePlayerIds.length} More Substitutes';
    }

    if (!hasFormation) return 'Select Formation';
    if (!hasManager) return 'Assign Manager';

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
      final authService = Get.find<AuthService>();
      final userId = authService.currentUser?.uid;

      if (userId == null || userId.isEmpty) {
        throw Exception('User NOT authenticated');
      }

      // Save to Firebase directly
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(userId)
          .set(draftTeam.toJson());

      // Also save to local storage as backup
      await _storage.write(_storageKey, draftTeam.toJson());
      print('[SUCCESS] Draft team saved to Firestore: ${draftTeam.teamName}');
    } catch (e) {
      print('[ERROR] Error saving draft team to Firestore: $e');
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
      final authService = Get.find<AuthService>();
      final userId = authService.currentUser?.uid;

      if (userId != null && userId.isNotEmpty) {
        // Try to load from Firebase directly
        final doc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.draftTeams)
            .doc(userId)
            .get();

        if (doc.exists && doc.data() != null) {
          final draftTeam = DraftTeam.fromJson(doc.data()!);
          // Update local storage with Firebase data
          await _storage.write(_storageKey, draftTeam.toJson());
          print(
            '[SUCCESS] Draft team loaded from Firestore: ${draftTeam.teamName}',
          );
          return draftTeam;
        }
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
      final authService = Get.find<AuthService>();
      final userId = authService.currentUser?.uid;

      if (userId != null && userId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.draftTeams)
            .doc(userId)
            .get();
        if (doc.exists) return true;
      }

      // Fallback to local storage
      return _storage.hasData(_storageKey);
    } catch (e) {
      // Fallback to local storage
      return _storage.hasData(_storageKey);
    }
  }

  /// Clear draft team from Firebase and local storage
  static Future<void> clearDraftTeam() async {
    try {
      final authService = Get.find<AuthService>();
      final userId = authService.currentUser?.uid;

      if (userId != null && userId.isNotEmpty) {
        // Clear from Firebase directly
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.draftTeams)
            .doc(userId)
            .delete();
      }

      // Clear from local storage
      await _storage.remove(_storageKey);
      print('[SUCCESS] Draft team cleared from Firestore and local storage');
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
      final authService = Get.find<AuthService>();
      final userId = authService.currentUser?.uid;

      if (userId != null && userId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.draftTeams)
            .doc(userId)
            .get();

        if (doc.exists && doc.data() != null) {
          final response = doc.data()!;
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
            'formationName': response['formation'] != null
                ? response['formation']['name']
                : null,
            'hasManager':
                (response['managerName'] as String?)?.isNotEmpty == true ||
                response['coach'] != null,
            'managerName':
                response['managerName'] ??
                (response['coach'] != null ? response['coach']['name'] : null),
            'isComplete': response['isComplete'] ?? false,
            'lastSavedAt': response['lastSavedAt'],
          };
        }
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
          'formationName': map['formation'] != null
              ? map['formation']['name']
              : null,
          'hasManager':
              (map['managerName'] as String?)?.isNotEmpty == true ||
              map['coach'] != null,
          'managerName':
              map['managerName'] ??
              (map['coach'] != null ? map['coach']['name'] : null),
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
