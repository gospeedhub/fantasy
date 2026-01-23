import 'dart:async';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/premier_league_player_model.dart';
import '../services/auth_service.dart';
import '../services/premier_league_service.dart';
import '../constants/firestore_collections.dart';

/// Controller for managing team display and statistics
/// Handles data fetching, processing, and state management for team management screen
/// Uses the new teamManagementStats collection for all data
/// COMPLETELY INDEPENDENT of TeamController and backend APIs
class TeamManagementController extends GetxController {
  late AuthService _authService;

  // Observable state
  final RxBool isLoading = true.obs;
  final RxBool hasTeam = false.obs;
  final RxBool hasDraftTeam = false.obs; // New: draft team state
  final RxBool showProcessingState = false.obs; // New: processing state flag
  final RxString teamName = 'My Team'.obs;
  final RxDouble totalScore = 0.0.obs;
  final RxList<PremierLeaguePlayer> selectedPlayers =
      <PremierLeaguePlayer>[].obs;
  final RxList<PremierLeaguePlayer> substitutes = <PremierLeaguePlayer>[].obs;
  final RxMap<String, dynamic> teamStatistics = <String, dynamic>{}.obs;

  // Stream subscriptions
  StreamSubscription<DocumentSnapshot>? _teamManagementStatsStream;

  String? _currentUserId;

  @override
  void onInit() {
    super.onInit();
    _initializeServices();
  }

  /// Initialize required services
  void _initializeServices() {
    try {
      _authService = Get.find<AuthService>();

      // Get current user immediately
      final user = _authService.user.value;
      if (user != null) {
        _currentUserId = user.uid;
        print('[DEBUG] Services initialized, user ID: $_currentUserId');
      } else {
        print('[DEBUG] Services initialized, but no user found');
      }

      // Listen to authentication state changes
      _authService.user.listen((user) {
        if (user != null && user.uid != _currentUserId) {
          print('[DEBUG] Auth state changed, new user ID: ${user.uid}');
          _currentUserId = user.uid;
          _initializeController();
        } else if (user == null && _currentUserId != null) {
          print('[DEBUG] User logged out');
          _currentUserId = null;
          hasTeam.value = false;
          isLoading.value = false;
        }
      });

      _initializeController();
    } catch (e) {
      print('[ERROR] Failed to initialize services: $e');
      // Retry after a short delay
      Future.delayed(const Duration(milliseconds: 100), () {
        try {
          _authService = Get.find<AuthService>();

          // Get current user on retry
          final user = _authService.user.value;
          if (user != null) {
            _currentUserId = user.uid;
            print(
              '[DEBUG] Services initialized on retry, user ID: $_currentUserId',
            );
          } else {
            print('[DEBUG] Services initialized on retry, but no user found');
          }

          // Listen to authentication state changes
          _authService.user.listen((user) {
            if (user != null && user.uid != _currentUserId) {
              print('[DEBUG] Auth state changed, new user ID: ${user.uid}');
              _currentUserId = user.uid;
              _initializeController();
            } else if (user == null && _currentUserId != null) {
              print('[DEBUG] User logged out');
              _currentUserId = null;
              hasTeam.value = false;
              isLoading.value = false;
            }
          });

          _initializeController();
        } catch (retryError) {
          print('[ERROR] Failed to initialize services on retry: $retryError');
        }
      });
    }
  }

  @override
  void onClose() {
    _teamManagementStatsStream?.cancel();
    super.onClose();
  }

  /// Initialize the controller and load team data
  Future<void> _initializeController() async {
    try {
      isLoading.value = true;

      // Get current user
      final user = _authService.user.value;
      if (user == null) {
        print('[WARNING] No authenticated user found');
        isLoading.value = false;
        return;
      }

      _currentUserId = user.uid;
      print('[DEBUG] Initializing team management for user: $_currentUserId');

      // Set up real-time listeners first
      await _setupFirestoreListeners();

      // Check if user just saved a team (arrived from team builder) - do this after listeners
      await _checkIfJustSavedTeam();

      isLoading.value = false;
    } catch (e) {
      print('[ERROR] Error initializing team management controller: $e');
      isLoading.value = false;
    }
  }

  /// Set up real-time Firestore listeners for teamManagementStats collection
  Future<void> _setupFirestoreListeners() async {
    if (_currentUserId == null) {
      print('[DEBUG] Cannot setup listeners: _currentUserId is null');
      return;
    }

    print('[DEBUG] Setting up Firestore listeners for user: $_currentUserId');

    // First, check if there's any team data using a direct query
    await _checkForExistingTeamData();

    // Listen to teamManagementStats collection
    print(
      '[DEBUG] Setting up listener for teamManagementStats/$_currentUserId',
    );
    _teamManagementStatsStream = FirebaseFirestore.instance
        .collection(FirestoreCollections.teamManagementStats)
        .doc(_currentUserId!)
        .snapshots()
        .listen(
          (snapshot) async {
            print(
              '[DEBUG] teamManagementStats snapshot received: exists=${snapshot.exists}',
            );
            if (snapshot.exists) {
              print('[DEBUG] Team management data found');
              _handleTeamManagementDataUpdate(snapshot.data()!);
            } else {
              print('[DEBUG] No team management data found');
              await _handleNoTeamData();
            }
          },
          onError: (error) {
            print('[ERROR] Error in teamManagementStats listener: $error');
          },
        );
  }

  /// Check for existing team data in teamManagementStats collection
  Future<void> _checkForExistingTeamData() async {
    try {
      print('[DEBUG] Checking for existing team management data...');

      // Check teamManagementStats collection
      final teamManagementDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();
      print(
        '[DEBUG] teamManagementStats check: exists=${teamManagementDoc.exists}',
      );

      if (teamManagementDoc.exists) {
        print(
          '[DEBUG] Team management data found: ${teamManagementDoc.data()?.keys.toList()}',
        );
      } else {
        print('[DEBUG] No team management data found');
      }
    } catch (e) {
      print('[ERROR] Error checking for existing team data: $e');
    }
  }

  /// Handle team management data updates from teamManagementStats collection
  void _handleTeamManagementDataUpdate(Map<String, dynamic> teamData) {
    try {
      print('[SUCCESS] Team management data updated from Firestore');
      print('[DEBUG] Team data keys: ${teamData.keys.toList()}');
      print('[DEBUG] Team name: ${teamData['teamName']}');
      print('[DEBUG] Players data: ${teamData['playersData']?.length ?? 0}');
      print(
        '[DEBUG] Has teamStatistics: ${teamData.containsKey('teamStatistics')}',
      );

      // Hide processing state when team data becomes available
      if (showProcessingState.value) {
        print('[DEBUG] Team data available, hiding processing state');
        showProcessingState.value = false;
      }

      // Update basic team info
      teamName.value = teamData['teamName'] ?? 'My Team';
      hasTeam.value = true;

      print('[DEBUG] Updated hasTeam.value to: ${hasTeam.value}');

      // Load team statistics from the comprehensive data
      _loadTeamStatisticsFromManagementData(teamData);

      // Load team players from the comprehensive data
      _loadTeamPlayersFromManagementData(teamData);
    } catch (e) {
      print('[ERROR] Error handling team management data update: $e');
    }
  }

  /// Handle when no team data exists
  Future<void> _handleNoTeamData() async {
    print(
      '[INFO] No team data found in teamManagementStats. Checking userTeams as fallback...',
    );

    if (_currentUserId == null) {
      _clearAllTeamData();
      return;
    }

    try {
      final userTeamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.userTeams)
          .doc(_currentUserId!)
          .get();

      if (userTeamDoc.exists) {
        print(
          '[INFO] Team found in userTeams collection. Loading as fallback...',
        );
        await _loadTeamFromUserTeamsDoc(userTeamDoc);
      } else {
        print('[INFO] No team data found in userTeams collection either');
        _clearAllTeamData();
      }
    } catch (e) {
      print('[ERROR] Error in fallback team detection: $e');
      _clearAllTeamData();
    }
  }

  /// Clear all team data from state
  void _clearAllTeamData() {
    hasTeam.value = false;
    selectedPlayers.clear();
    substitutes.clear();
    teamStatistics.clear();
    totalScore.value = 0.0;
    teamName.value = 'My Team';
  }

  /// Load team data from userTeams document and fetch players
  Future<void> _loadTeamFromUserTeamsDoc(DocumentSnapshot doc) async {
    try {
      final data = doc.data() as Map<String, dynamic>?;
      if (data == null) {
        _clearAllTeamData();
        return;
      }

      print('[DEBUG] Loading team from userTeams doc: ${data['teamName']}');

      teamName.value = data['teamName'] ?? 'My Team';

      final selectedPlayerIds = List<String>.from(
        data['selectedPlayers'] ?? [],
      );
      final substituteIds = List<String>.from(data['substitutes'] ?? []);

      final service = Get.find<PremierLeagueService>();

      // Fetch starting XI
      print('[DEBUG] Fetching ${selectedPlayerIds.length} starting players...');
      final startingPlayers = await service.getPlayersByIds(selectedPlayerIds);
      selectedPlayers.assignAll(startingPlayers);

      // Fetch substitutes
      print('[DEBUG] Fetching ${substituteIds.length} substitute players...');
      final subPlayers = await service.getPlayersByIds(substituteIds);
      substitutes.assignAll(subPlayers);

      hasTeam.value = true;

      // Since teamManagementStats is missing (otherwise this wouldn't be called as a fallback),
      // we must show the processing state.
      showProcessingState.value = true;

      print(
        '[SUCCESS] Team loaded from userTeams fallback with ${selectedPlayers.length + substitutes.length} players. Processing state enabled.',
      );
    } catch (e) {
      print('[ERROR] Error loading team from userTeams fallback: $e');
      _clearAllTeamData();
    }
  }

  /// Mark that user just saved a team (called from team builder)
  void markTeamJustSaved() {
    print('[DEBUG] Team just saved - setting processing state');
    showProcessingState.value = true;

    // Auto-hide processing state after 20 seconds as fallback
    Future.delayed(const Duration(seconds: 20), () {
      if (showProcessingState.value) {
        showProcessingState.value = false;
        print('[DEBUG] Processing state auto-hidden after timeout');
      }
    });
  }

  /// Check if user just saved a team and should see processing state
  Future<void> _checkIfJustSavedTeam() async {
    if (_currentUserId == null) return;

    try {
      print('[DEBUG] Checking if user just saved a team...');

      // Add a small delay to ensure we catch the processing state
      await Future.delayed(const Duration(milliseconds: 500));

      // Check team states
      final states = await checkTeamStates();
      hasTeam.value = states['hasTeam'] ?? false;
      hasDraftTeam.value = states['hasDraftTeam'] ?? false;

      // Check if user has a team in userTeams collection
      final userTeamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.userTeams)
          .doc(_currentUserId!)
          .get();

      // Check if teamManagementStats doesn't exist yet
      final teamManagementDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();

      print('[DEBUG] userTeamDoc exists: ${userTeamDoc.exists}');
      print('[DEBUG] teamManagementDoc exists: ${teamManagementDoc.exists}');
      print(
        '[DEBUG] hasTeam: ${hasTeam.value}, hasDraftTeam: ${hasDraftTeam.value}',
      );

      // If user has a team but no management stats, show processing state
      if (userTeamDoc.exists && !teamManagementDoc.exists) {
        print('[DEBUG] User just saved team, showing processing state');
        showProcessingState.value = true;

        // Auto-hide processing state after 20 seconds as fallback
        Future.delayed(const Duration(seconds: 20), () {
          if (showProcessingState.value) {
            showProcessingState.value = false;
            print('[DEBUG] Processing state auto-hidden after timeout');
          }
        });
      } else {
        print(
          '[DEBUG] No processing state needed - team data already available or no team',
        );
      }
    } catch (e) {
      print('[ERROR] Error checking if user just saved team: $e');
    }
  }

  /// Load team statistics from team management data
  void _loadTeamStatisticsFromManagementData(Map<String, dynamic> teamData) {
    if (teamData.containsKey('teamStatistics')) {
      final stats = Map<String, dynamic>.from(teamData['teamStatistics']);
      teamStatistics.value = stats;

      // Calculate total score from the comprehensive statistics
      totalScore.value = _calculateTotalScoreFromManagementData(stats);

      print('[SUCCESS] Team statistics loaded: ${stats.keys.toList()}');
      print('[DEBUG] Total score calculated: ${totalScore.value}');
    } else {
      print('[INFO] Team statistics are being computed...');
      teamStatistics.value = {
        'status': 'computing',
        'message': 'Team statistics are being calculated...',
      };
      totalScore.value = 0.0;
    }
  }

  /// Calculate total team score from team management statistics
  double _calculateTotalScoreFromManagementData(Map<String, dynamic> stats) {
    return (stats['totalFantasyPoints'] as num?)?.toDouble() ??
        (stats['totalScore'] as num?)?.toDouble() ??
        0.0;
  }

  /// Load team players from team management data
  void _loadTeamPlayersFromManagementData(Map<String, dynamic> teamData) {
    try {
      // Get players data directly from the comprehensive data
      final playersData = List<Map<String, dynamic>>.from(
        teamData['playersData'] ?? [],
      );
      final selectedPlayerIds = List<String>.from(
        teamData['selectedPlayers'] ?? [],
      );
      final substituteIds = List<String>.from(teamData['substitutes'] ?? []);

      print(
        '[DEBUG] Loading players: ${selectedPlayerIds.length} selected, ${substituteIds.length} substitutes',
      );
      print('[DEBUG] Players data available: ${playersData.length} players');

      // Convert players data to PremierLeaguePlayer objects
      final allPlayers = playersData
          .map(
            (playerData) =>
                _convertToPremierLeaguePlayerFromManagementData(playerData),
          )
          .toList();

      // Separate selected players and substitutes based on IDs
      final selectedPlayersList = <PremierLeaguePlayer>[];
      final substitutesList = <PremierLeaguePlayer>[];

      for (final player in allPlayers) {
        if (selectedPlayerIds.contains(player.id)) {
          selectedPlayersList.add(player);
        } else if (substituteIds.contains(player.id)) {
          substitutesList.add(player);
        }
      }

      selectedPlayers.value = selectedPlayersList;
      substitutes.value = substitutesList;

      print(
        '[SUCCESS] Loaded ${selectedPlayers.length} selected players and ${substitutes.length} substitutes',
      );
    } catch (e) {
      print('[ERROR] Error loading team players: $e');
      selectedPlayers.clear();
      substitutes.clear();
    }
  }

  /// Convert player data from team management data to PremierLeaguePlayer model
  PremierLeaguePlayer _convertToPremierLeaguePlayerFromManagementData(
    Map<String, dynamic> playerData,
  ) {
    print('[DEBUG] Converting player data for: ${playerData['name']}');
    print('[DEBUG] Player data keys: ${playerData.keys.toList()}');

    return PremierLeaguePlayer(
      id: playerData['playerId']?.toString() ?? '',
      name: playerData['name'] ?? 'Unknown Player',
      position: playerData['position'] ?? 'MID',
      teamId: playerData['teamId']?.toString() ?? '',
      teamName: playerData['team'] ?? 'Unknown Team',
      teamShortName: playerData['teamShortName'] ?? 'UNK',
      nationality: playerData['nationality'] ?? '',
      age: (playerData['age'] as num?)?.toInt() ?? 0,
      price: (playerData['marketValue'] as num?)?.toDouble() ?? 0.0,
      points:
          (playerData['marketValue'] as num?)?.toInt() ??
          0, // Player cost/value
      imageUrl: playerData['imageUrl'] ?? '',
      photoUrl: playerData['photoUrl'] ?? '',
      stats: playerData['breakdown'] ?? {},
      isInjured: playerData['isInjured'] ?? false,
      injuryStatus: playerData['injuryStatus'] ?? '',
      form: (playerData['form'] as num?)?.toInt() ?? 0,
      totalPoints:
          (playerData['totalPoints'] as num?)?.toInt() ??
          0, // Fantasy performance
    );
  }

  /// Get top performers from team statistics
  List<PremierLeaguePlayer> getTopPerformers() {
    // Get all players (selected + substitutes) and sort by totalPoints
    final allPlayers = [...selectedPlayers, ...substitutes];

    // Sort by totalPoints in descending order
    allPlayers.sort((a, b) => b.totalPoints.compareTo(a.totalPoints));

    // Return top 5 performers
    return allPlayers.take(5).toList();
  }

  /// Get position distribution from team statistics
  Map<String, int> getPositionDistribution() {
    // Calculate position distribution from actual loaded players
    final allPlayers = [...selectedPlayers, ...substitutes];
    final positionCount = <String, int>{};

    for (final player in allPlayers) {
      positionCount[player.position] =
          (positionCount[player.position] ?? 0) + 1;
    }

    return positionCount;
  }

  /// Get average score from team statistics
  double getAverageScore() {
    // Calculate average from actual loaded players
    final allPlayers = [...selectedPlayers, ...substitutes];
    if (allPlayers.isEmpty) return 0.0;

    final totalPoints = allPlayers.fold<int>(
      0,
      (sum, player) => sum + player.totalPoints,
    );
    return totalPoints / allPlayers.length;
  }

  /// Get total players count
  int getTotalPlayers() {
    return selectedPlayers.length + substitutes.length;
  }

  /// Refresh team data manually from teamManagementStats collection
  Future<void> refreshTeamData() async {
    if (_currentUserId == null) {
      print('[DEBUG] Cannot refresh team data: _currentUserId is null');
      return;
    }

    try {
      print('[DEBUG] Manually refreshing team data for user: $_currentUserId');
      isLoading.value = true;

      final teamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();

      print(
        '[DEBUG] teamManagementStats refresh result: ${teamDoc.exists ? 'Found team data' : 'No team data'}',
      );

      if (teamDoc.exists) {
        print(
          '[DEBUG] Team data from collection: ${teamDoc.data()?.keys.toList()}',
        );
        _handleTeamManagementDataUpdate(teamDoc.data()!);
      } else {
        print('[DEBUG] No team data found, calling _handleNoTeamData');
        await _handleNoTeamData();
      }

      isLoading.value = false;
    } catch (e) {
      print('[ERROR] Error refreshing team data: $e');
      isLoading.value = false;
    }
  }

  /// Debug method to check team data manually
  Future<void> debugCheckTeamData() async {
    if (_currentUserId == null) {
      print('[DEBUG] Cannot check team data: _currentUserId is null');
      return;
    }

    print('[DEBUG] === DEBUG TEAM DATA CHECK ===');
    print('[DEBUG] Current user ID: $_currentUserId');
    print('[DEBUG] Current hasTeam.value: ${hasTeam.value}');
    print('[DEBUG] Current isLoading.value: ${isLoading.value}');

    // Check teamManagementStats collection
    try {
      final teamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();
      print(
        '[DEBUG] teamManagementStats result: ${teamDoc.exists ? 'Found' : 'Not found'}',
      );
      if (teamDoc.exists) {
        final data = teamDoc.data()!;
        print('[DEBUG] Team data keys: ${data.keys.toList()}');
        print('[DEBUG] Team name: ${data['teamName']}');
        print('[DEBUG] Players data: ${data['playersData']?.length ?? 0}');
        print(
          '[DEBUG] Has teamStatistics: ${data.containsKey('teamStatistics')}',
        );
      }
    } catch (e) {
      print('[DEBUG] teamManagementStats error: $e');
    }

    print('[DEBUG] === END DEBUG CHECK ===');
  }

  /// Check if user is authenticated
  bool get isAuthenticated => _authService.user.value != null;

  /// Get current user ID
  String? get currentUserId => _currentUserId;

  // ============================================================================
  // TEAM DELETION METHODS (INDEPENDENT OF BACKEND)
  // ============================================================================

  /// Delete the user's fantasy team completely (independent of backend)
  Future<bool> deleteFantasyTeam() async {
    if (_currentUserId == null) {
      print('[ERROR] Cannot delete team: No user ID');
      return false;
    }

    try {
      print('[DEBUG] Deleting fantasy team for user: $_currentUserId');

      // Delete from userTeams collection
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.userTeams)
          .doc(_currentUserId!)
          .delete();

      // Delete from teamManagementStats collection
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .delete();

      // Clear local state
      hasTeam.value = false;
      hasDraftTeam.value = false; // Ensure draft state is also cleared
      selectedPlayers.clear();
      substitutes.clear();
      teamStatistics.clear();
      totalScore.value = 0.0;
      teamName.value = 'My Team';
      showProcessingState.value = false; // Clear any processing state

      print('[SUCCESS] Fantasy team deleted successfully');
      return true;
    } catch (e) {
      print('[ERROR] Failed to delete fantasy team: $e');
      return false;
    }
  }

  // ============================================================================
  // DRAFT TEAM MANAGEMENT METHODS (INDEPENDENT OF BACKEND)
  // ============================================================================

  /// Check if user has a draft team
  Future<bool> checkHasDraftTeam() async {
    if (_currentUserId == null) return false;

    try {
      final draftDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .get();
      return draftDoc.exists;
    } catch (e) {
      print('[ERROR] Error checking draft team: $e');
      return false;
    }
  }

  /// Get draft team information with accurate player count
  Future<Map<String, dynamic>?> getDraftTeamInfo() async {
    if (_currentUserId == null) return null;

    try {
      final draftDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .get();

      if (!draftDoc.exists) return null;

      final data = draftDoc.data()!;

      // Get accurate player count from selectedPlayerIds (starting XI only)
      final selectedPlayerIds = data['selectedPlayerIds'] as List? ?? [];
      final playerCount = selectedPlayerIds.length;

      return {
        'teamId': data['teamId'],
        'teamName': data['teamName'],
        'playerCount': playerCount, // Accurate count of starting XI players
        'hasFormation': data['formation'] != null,
        'hasCoach': data['coach'] != null,
        'totalPlayers':
            (selectedPlayerIds.length) +
            ((data['substitutePlayerIds'] as List?)?.length ??
                0), // Total players including substitutes
      };
    } catch (e) {
      print('[ERROR] Error getting draft team info: $e');
      return null;
    }
  }

  /// Clear draft team (independent of backend)
  Future<void> clearDraftTeam() async {
    if (_currentUserId == null) return;

    try {
      print('[DEBUG] Clearing draft team for user: $_currentUserId');

      // Delete from draft_teams collection
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .delete();

      // Update local state
      hasDraftTeam.value = false;

      print('[SUCCESS] Draft team cleared successfully');
    } catch (e) {
      print('[ERROR] Failed to clear draft team: $e');
    }
  }

  /// Clear draft team when team is successfully saved (call this after team save)
  Future<void> clearDraftTeamAfterSave() async {
    if (_currentUserId == null) return;

    try {
      print(
        '[DEBUG] Clearing draft team after successful save for user: $_currentUserId',
      );

      // Delete from draft_teams collection
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .delete();

      // Update local state
      hasDraftTeam.value = false;

      print('[SUCCESS] Draft team cleared after save successfully');
    } catch (e) {
      print('[ERROR] Failed to clear draft team after save: $e');
    }
  }

  /// Continue draft (get draft team data for team builder)
  Future<Map<String, dynamic>?> getDraftTeamForBuilder() async {
    if (_currentUserId == null) return null;

    try {
      final draftDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .get();

      if (!draftDoc.exists) return null;

      final data = draftDoc.data()!;
      return {
        'teamId': data['teamId'],
        'teamName': data['teamName'],
        'selectedPlayers': data['selectedPlayers'] ?? [],
        'substitutes': data['substitutes'] ?? [],
        'formation': data['formation'],
        'coach': data['coach'],
      };
    } catch (e) {
      print('[ERROR] Error getting draft team for builder: $e');
      return null;
    }
  }

  // ============================================================================
  // FORMATION MANAGEMENT (INDEPENDENT OF TEAMCONTROLLER)
  // ============================================================================

  /// Get current team formation from teamManagementStats
  Future<Map<String, dynamic>?> getCurrentFormation() async {
    if (_currentUserId == null) return null;

    try {
      final teamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();

      if (!teamDoc.exists) return null;

      final data = teamDoc.data()!;
      return data['formation'];
    } catch (e) {
      print('[ERROR] Error getting current formation: $e');
      return null;
    }
  }

  // ============================================================================
  // UTILITY METHODS
  // ============================================================================

  /// Check if user has any team data (saved or draft)
  Future<Map<String, bool>> checkTeamStates() async {
    if (_currentUserId == null) {
      return {'hasTeam': false, 'hasDraftTeam': false};
    }

    try {
      // Check for saved team in teamManagementStats (processed data)
      final teamManagementDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.teamManagementStats)
          .doc(_currentUserId!)
          .get();

      // Check for raw team data in userTeams collection
      final userTeamDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.userTeams)
          .doc(_currentUserId!)
          .get();

      // Check for draft team
      final draftDoc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.draftTeams)
          .doc(_currentUserId!)
          .get();

      // User has a team if either processed data exists OR raw team data exists
      final hasTeam = teamManagementDoc.exists || userTeamDoc.exists;

      print(
        '[DEBUG] Team states check - teamManagement: ${teamManagementDoc.exists}, userTeam: ${userTeamDoc.exists}, draft: ${draftDoc.exists}',
      );

      return {'hasTeam': hasTeam, 'hasDraftTeam': draftDoc.exists};
    } catch (e) {
      print('[ERROR] Error checking team states: $e');
      return {'hasTeam': false, 'hasDraftTeam': false};
    }
  }

  /// Force refresh all team data
  Future<void> forceRefreshTeamData() async {
    if (_currentUserId == null) return;

    try {
      isLoading.value = true;

      // Check team states
      final states = await checkTeamStates();
      hasTeam.value = states['hasTeam'] ?? false;
      hasDraftTeam.value = states['hasDraftTeam'] ?? false;

      // If we have a team, reload the data
      if (hasTeam.value) {
        await refreshTeamData();
      } else {
        await _handleNoTeamData();
      }

      isLoading.value = false;
    } catch (e) {
      print('[ERROR] Error force refreshing team data: $e');
      isLoading.value = false;
    }
  }
}
