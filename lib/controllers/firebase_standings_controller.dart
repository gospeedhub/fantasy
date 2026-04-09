import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'dart:async';
import '../utils/network_config.dart';

/// Team standing data model
class TeamStanding {
  final int teamId;
  final String teamName;
  final String teamShortName;
  final String teamLogoUrl;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDifference;
  final int points;
  final int position;
  final int previousPosition;
  final String form;
  final DateTime lastUpdated;
  final String season;
  final int gameweek;
  final bool positionChanged;
  final bool pointsChanged;
  final bool goalsChanged;

  TeamStanding({
    required this.teamId,
    required this.teamName,
    required this.teamShortName,
    required this.teamLogoUrl,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.goalDifference,
    required this.points,
    required this.position,
    required this.previousPosition,
    required this.form,
    required this.lastUpdated,
    required this.season,
    required this.gameweek,
    required this.positionChanged,
    required this.pointsChanged,
    required this.goalsChanged,
  });

  factory TeamStanding.fromMap(Map<String, dynamic> map) {
    return TeamStanding(
      teamId: _parseInt(map['teamId']),
      teamName: map['teamName'] ?? 'Unknown Team',
      teamShortName: map['teamShortName'] ?? 'UNK',
      teamLogoUrl: map['teamLogoUrl'] ?? '',
      played: _parseInt(map['played']),
      won: _parseInt(map['won']),
      drawn: _parseInt(map['drawn']),
      lost: _parseInt(map['lost']),
      goalsFor: _parseInt(map['goalsFor']),
      goalsAgainst: _parseInt(map['goalsAgainst']),
      goalDifference: _parseInt(map['goalDifference']),
      points: _parseInt(map['points']),
      position: _parseInt(map['position']),
      previousPosition: _parseInt(map['previousPosition']),
      form: map['form'] ?? '',
      lastUpdated: _parseDateTime(map['lastUpdated']) ?? DateTime.now(),
      season: map['season'] ?? '',
      gameweek: _parseInt(map['gameweek']),
      positionChanged: map['positionChanged'] ?? false,
      pointsChanged: map['pointsChanged'] ?? false,
      goalsChanged: map['goalsChanged'] ?? false,
    );
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    if (value.runtimeType.toString().contains('Timestamp')) {
      try {
        return value.toDate();
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  TeamStanding copyWith({
    int? teamId,
    String? teamName,
    String? teamShortName,
    String? teamLogoUrl,
    int? played,
    int? won,
    int? drawn,
    int? lost,
    int? goalsFor,
    int? goalsAgainst,
    int? goalDifference,
    int? points,
    int? position,
    int? previousPosition,
    String? form,
    DateTime? lastUpdated,
    String? season,
    int? gameweek,
    bool? positionChanged,
    bool? pointsChanged,
    bool? goalsChanged,
  }) {
    return TeamStanding(
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
      teamShortName: teamShortName ?? this.teamShortName,
      teamLogoUrl: teamLogoUrl ?? this.teamLogoUrl,
      played: played ?? this.played,
      won: won ?? this.won,
      drawn: drawn ?? this.drawn,
      lost: lost ?? this.lost,
      goalsFor: goalsFor ?? this.goalsFor,
      goalsAgainst: goalsAgainst ?? this.goalsAgainst,
      goalDifference: goalDifference ?? this.goalDifference,
      points: points ?? this.points,
      position: position ?? this.position,
      previousPosition: previousPosition ?? this.previousPosition,
      form: form ?? this.form,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      season: season ?? this.season,
      gameweek: gameweek ?? this.gameweek,
      positionChanged: positionChanged ?? this.positionChanged,
      pointsChanged: pointsChanged ?? this.pointsChanged,
      goalsChanged: goalsChanged ?? this.goalsChanged,
    );
  }

  /// Get the full logo URL, handling both absolute and relative paths
  String get fullLogoUrl {
    if (teamLogoUrl.isEmpty) return '';
    if (teamLogoUrl.startsWith('http')) return teamLogoUrl;
    return '${NetworkConfig.backendUrl}$teamLogoUrl';
  }
}

/// Position change animation data
class PositionChange {
  final int teamId;
  final int oldPosition;
  final int newPosition;
  final DateTime timestamp;
  final String changeType; // 'up', 'down', 'same'

  PositionChange({
    required this.teamId,
    required this.oldPosition,
    required this.newPosition,
    required this.timestamp,
    required this.changeType,
  });
}

/// Firebase Standings Controller with real-time data management
class FirebaseStandingsController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Observable data
  final RxList<TeamStanding> _standings = <TeamStanding>[].obs;
  final RxMap<int, TeamStanding> _teamStandings = <int, TeamStanding>{}.obs;
  final RxList<PositionChange> _recentChanges = <PositionChange>[].obs;
  final RxBool _isConnected = true.obs;
  final RxBool _isInitialized = false.obs;
  final RxString _lastUpdateTime = ''.obs;
  final RxInt _totalUpdates = 0.obs;
  final RxString _currentSeason = ''.obs; // Start empty to force dynamic fetch

  // Stream subscription
  StreamSubscription<QuerySnapshot>? _standingsSubscription;

  // Getters
  List<TeamStanding> get standings => _standings;
  Map<int, TeamStanding> get teamStandings => _teamStandings;
  List<PositionChange> get recentChanges => _recentChanges;
  bool get isConnected => _isConnected.value;
  bool get isInitialized => _isInitialized.value;
  String get lastUpdateTime => _lastUpdateTime.value;
  int get totalUpdates => _totalUpdates.value;
  String get currentSeason => _currentSeason.value;

  @override
  void onInit() {
    super.onInit();
    debugPrint('[INFO] FirebaseStandingsController: Initializing...');
    _initializeStandings();

    // Safety timeout for production web to prevent endless loading
    Future.delayed(const Duration(seconds: 10), () {
      if (!_isInitialized.value) {
        debugPrint(
          '[WARNING] FirebaseStandingsController: Safety timeout reached. Forcing initialized to true.',
        );
        _isInitialized.value = true;
      }
    });
  }

  @override
  void onClose() {
    debugPrint('[INFO] FirebaseStandingsController: Disposing...');
    _standingsSubscription?.cancel();
    super.onClose();
  }

  /// Reinitialize for a new user (called when user logs in)
  Future<void> reinitializeForNewUser() async {
    debugPrint(
      '🔄 FirebaseStandingsController: Reinitializing for new user...',
    );
    clearAllData();
    await _initializeStandings();
  }

  /// Clear all data in the controller
  void clearAllData() {
    debugPrint('🧹 FirebaseStandingsController: Clearing all data...');
    _standingsSubscription?.cancel();
    _standings.clear();
    _teamStandings.clear();
    _recentChanges.clear();
    _isInitialized.value = false;
    _isConnected.value = true;
    _lastUpdateTime.value = '';
    _totalUpdates.value = 0;
  }

  /// Initialize standings with real-time listener
  Future<void> _initializeStandings() async {
    try {
      debugPrint(
        '[INFO] FirebaseStandingsController: Setting up real-time listener...',
      );

      // 1. Fetch Current Season from System Config first
      final configDoc = await _firestore
          .collection('systemConfig')
          .doc('gameweekConfig')
          .get();

      if (configDoc.exists && configDoc.data() != null) {
        final data = configDoc.data()!;
        final rawSeason = data['season'] as String?;
        if (rawSeason != null && rawSeason.isNotEmpty) {
           _currentSeason.value = rawSeason;
           debugPrint('[INFO] FirebaseStandingsController: System season resolved: $rawSeason');
        }
      }

      if (_currentSeason.value.isEmpty) {
        throw Exception('Current season not configured in Firestore');
      }

      final seasonId = _currentSeason.value.replaceAll('/', '_');
      debugPrint(
        '[INFO] FirebaseStandingsController: Path: standings/$seasonId/teams',
      );

      // Set up real-time listener for the specific season's teams
      _standingsSubscription = _firestore
          .collection('standings')
          .doc(seasonId)
          .collection('teams')
          .orderBy('position')
          .snapshots()
          .listen(_onStandingsUpdate, onError: _onStandingsError);

      // Don't set initialized here - wait for first data snapshot
      // This ensures mobile devices wait for actual data before showing empty state
      debugPrint(
        '[SUCCESS] FirebaseStandingsController: Real-time listener established, waiting for first snapshot...',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseStandingsController: Failed to initialize - $e',
      );
      _isConnected.value = false;
      _isInitialized.value =
          true; // Set initialized to true even on error to prevent endless loading
    }
  }

  /// Handle standings updates from Firebase
  void _onStandingsUpdate(QuerySnapshot snapshot) {
    try {
      debugPrint(
        '[INFO] FirebaseStandingsController: Received standings update with ${snapshot.docs.length} teams',
      );

      final List<TeamStanding> newStandings = [];
      final Map<int, TeamStanding> newTeamStandings = {};

      for (final doc in snapshot.docs) {
        final standing = TeamStanding.fromMap(
          doc.data() as Map<String, dynamic>,
        );
        newStandings.add(standing);
        newTeamStandings[standing.teamId] = standing;
      }

      // Check for position changes
      _checkPositionChanges(newTeamStandings);

      // Update observables
      _standings.value = newStandings;
      _teamStandings.value = newTeamStandings;
      _lastUpdateTime.value = DateTime.now().toIso8601String();
      _totalUpdates.value++;
      _isConnected.value = true;

      // Mark as initialized after receiving first data snapshot
      if (!_isInitialized.value) {
        _isInitialized.value = true;
        debugPrint(
          '[SUCCESS] FirebaseStandingsController: Initialized with ${snapshot.docs.length} teams',
        );
      }

      debugPrint(
        '[SUCCESS] FirebaseStandingsController: Standings updated successfully',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseStandingsController: Failed to process standings update - $e',
      );
      _isConnected.value = false;

      // Mark as initialized even on error to prevent endless loading
      if (!_isInitialized.value) {
        _isInitialized.value = true;
      }
    }
  }

  /// Handle standings stream errors
  void _onStandingsError(dynamic error) {
    debugPrint('[ERROR] FirebaseStandingsController: Stream error - $error');

    // Check if it's a missing index error and print the URL
    if (error.toString().contains('FAILED_PRECONDITION')) {
      debugPrint(
        '[IMPORTANT] FirebaseStandingsController: Missing Firestore Index!',
      );
      debugPrint('[ACTION] Please create the index using the link below:');
      // Extract URL if present in error message
      final regex = RegExp(r'https://console\.firebase\.google\.com[^\s]*');
      final match = regex.firstMatch(error.toString());
      if (match != null) {
        debugPrint(match.group(0));
      } else {
        debugPrint(
          'Check your Flutter console for the direct Firebase Console link.',
        );
      }
    }

    _isConnected.value = false;

    // Crucial: Set initialized to true on error to stop endless loading
    if (!_isInitialized.value) {
      _isInitialized.value = true;
      debugPrint(
        '[WARNING] FirebaseStandingsController: Forcing initialized=true after stream error',
      );
    }
  }

  /// Check for position changes and track them
  void _checkPositionChanges(Map<int, TeamStanding> newStandings) {
    final Map<int, TeamStanding> oldStandings = Map.from(_teamStandings);

    for (final entry in newStandings.entries) {
      final teamId = entry.key;
      final newStanding = entry.value;
      final oldStanding = oldStandings[teamId];

      if (oldStanding != null && oldStanding.position != newStanding.position) {
        final change = PositionChange(
          teamId: teamId,
          oldPosition: oldStanding.position,
          newPosition: newStanding.position,
          timestamp: DateTime.now(),
          changeType: newStanding.position < oldStanding.position
              ? 'up'
              : 'down',
        );

        _recentChanges.add(change);

        // Keep only last 10 changes
        if (_recentChanges.length > 10) {
          _recentChanges.removeAt(0);
        }

        debugPrint(
          '[INFO] FirebaseStandingsController: Team $teamId moved from position ${oldStanding.position} to ${newStanding.position}',
        );
      }
    }
  }

  /// Get standing for specific team
  TeamStanding? getTeamStanding(int teamId) {
    return _teamStandings[teamId];
  }

  /// Get teams that changed position recently
  List<TeamStanding> getTeamsWithPositionChanges() {
    return _standings.where((standing) => standing.positionChanged).toList();
  }

  /// Get teams that changed points recently
  List<TeamStanding> getTeamsWithPointsChanges() {
    return _standings.where((standing) => standing.pointsChanged).toList();
  }

  /// Get teams that changed goals recently
  List<TeamStanding> getTeamsWithGoalsChanges() {
    return _standings.where((standing) => standing.goalsChanged).toList();
  }

  /// Get recent position changes for specific team
  List<PositionChange> getTeamRecentChanges(int teamId) {
    return _recentChanges.where((change) => change.teamId == teamId).toList();
  }

  /// Clear recent changes
  void clearRecentChanges() {
    _recentChanges.clear();
  }

  /// Refresh standings manually (restarts listener)
  Future<void> refreshStandings() async {
    try {
      debugPrint(
        '[INFO] FirebaseStandingsController: Manual refresh requested - restarting listener',
      );
      _standingsSubscription?.cancel();
      await _initializeStandings();
    } catch (e) {
      debugPrint(
        '[ERROR] FirebaseStandingsController: Failed to refresh standings - $e',
      );
    }
  }

  /// Get connection status
  String getConnectionStatus() {
    if (!_isInitialized.value) return 'Initializing...';
    if (!_isConnected.value) return 'Disconnected';
    return 'Connected';
  }

  /// Get last update time formatted
  String getFormattedLastUpdate() {
    if (_lastUpdateTime.value.isEmpty) return 'Never';

    try {
      final lastUpdate = DateTime.parse(_lastUpdateTime.value);
      final now = DateTime.now();
      final difference = now.difference(lastUpdate);

      if (difference.inSeconds < 60) {
        return '${difference.inSeconds}s ago';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes}m ago';
      } else {
        return '${difference.inHours}h ago';
      }
    } catch (e) {
      return 'Unknown';
    }
  }
}
