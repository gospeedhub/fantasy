import 'dart:async';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/premier_league_player_model.dart';
import '../models/draft_team_model.dart';
import '../services/auth_service.dart';
import '../services/premier_league_service.dart';
import '../services/api_service.dart';
import '../services/unified_points_service.dart';
import '../constants/firestore_collections.dart';

/// Controller for managing team display and statistics
/// Handles data fetching, processing, and state management for team management screen
/// Uses the new teamManagementStats collection for live data and ApiService for history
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
  final RxString selectedManagerName = ''.obs;
  final RxMap<String, dynamic> teamStatistics = <String, dynamic>{}.obs;

  // Gameweek filtering state
  final RxInt currentGameweek = 0.obs;
  final RxInt selectedGameweek = 0.obs;
  final RxList<int> availableGameweeks = <int>[].obs;
  final RxBool isLoadingHistory = false.obs;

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
      // Only show loading if we have no data at all to prevent flicker
      if (!hasTeam.value && !hasDraftTeam.value) {
        isLoading.value = true;
      }

      // Get current user
      final user = _authService.user.value;
      if (user == null) {
        print('[WARNING] No authenticated user found');
        isLoading.value = false;
        return;
      }

      _currentUserId = user.uid;
      print('[DEBUG] Initializing team management for user: $_currentUserId');

      // Set up real-time listeners first (this will handle live stats)
      await _setupFirestoreListeners();

      // NEW: Load available gameweeks for history filtering
      await _loadGameweekInfo();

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

    // Only listen to live stats if it's the current gameweek (0 is used for current view)
    if (selectedGameweek.value != 0 &&
        selectedGameweek.value != currentGameweek.value) {
      print(
        '[DEBUG] Historical view active (GW ${selectedGameweek.value}), skipping live listener',
      );
      return;
    }

    // Listen to teamManagementStats collection
    print(
      '[DEBUG] Setting up listener for teamManagementStats/$_currentUserId',
    );
    _teamManagementStatsStream?.cancel(); // Cancel existing stream if any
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
        print('[DEBUG] Team management data found, loading immediately...');
        _handleTeamManagementDataUpdate(teamManagementDoc.data()!);
      } else {
        print('[DEBUG] No team management data found, checking fallback...');
        await _handleNoTeamData();
      }
    } catch (e) {
      print('[ERROR] Error checking for existing team data: $e');
      // Even on error, try fallback just in case
      await _handleNoTeamData();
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

      // Load manager name if available
      if (teamData.containsKey('managerName') &&
          teamData['managerName'] != null &&
          teamData['managerName'].toString().isNotEmpty) {
        selectedManagerName.value = teamData['managerName'];
      } else if (teamData.containsKey('coach') && teamData['coach'] != null) {
        // Legacy fallback
        try {
          final coachData = teamData['coach'];
          if (coachData is Map &&
              coachData.containsKey('name') &&
              coachData['name'] != null &&
              coachData['name'].toString().isNotEmpty) {
            selectedManagerName.value = coachData['name'];
          } else {
            selectedManagerName.value =
                _authService.user.value?.displayName ?? '';
          }
        } catch (e) {
          print('[ERROR] Error parsing legacy coach name: $e');
          selectedManagerName.value =
              _authService.user.value?.displayName ?? '';
        }
      } else {
        selectedManagerName.value = _authService.user.value?.displayName ?? '';
      }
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
        // FORCE load from userTeams
        await _loadTeamFromUserTeamsDoc(userTeamDoc);

        // Ensure hasTeam is true
        if (selectedPlayers.isNotEmpty) {
          hasTeam.value = true;
          showProcessingState.value =
              true; // Show processing while waiting for stats
        }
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

      // Load manager name if available
      if (data.containsKey('managerName') &&
          data['managerName'] != null &&
          data['managerName'].toString().isNotEmpty) {
        selectedManagerName.value = data['managerName'];
      } else if (data.containsKey('coach') && data['coach'] != null) {
        // Legacy fallback
        try {
          final coachData = data['coach'];
          if (coachData is Map &&
              coachData.containsKey('name') &&
              coachData['name'] != null &&
              coachData['name'].toString().isNotEmpty) {
            selectedManagerName.value = coachData['name'];
          } else {
            selectedManagerName.value =
                _authService.user.value?.displayName ?? '';
          }
        } catch (e) {
          print('[ERROR] Error parsing legacy coach from user teams doc: $e');
          selectedManagerName.value =
              _authService.user.value?.displayName ?? '';
        }
      } else {
        selectedManagerName.value = _authService.user.value?.displayName ?? '';
      }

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

        // FORCE load from userTeams to ensure we have data to show
        await _loadTeamFromUserTeamsDoc(userTeamDoc);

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

    // Bridge historical management data keys to PremierLeaguePlayer fromJson keys
    final mappedData = Map<String, dynamic>.from(playerData);
    if (!mappedData.containsKey('id') && mappedData.containsKey('playerId')) {
      mappedData['id'] = mappedData['playerId'];
    }
    if (!mappedData.containsKey('teamName') && mappedData.containsKey('team')) {
      mappedData['teamName'] = mappedData['team'];
    }

    return PremierLeaguePlayer.fromJson(mappedData);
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

      if (selectedGameweek.value == 0 ||
          selectedGameweek.value == currentGameweek.value) {
        // Refresh gameweek info as well to ensure it's up to date
        await _loadGameweekInfo();

        final teamDoc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.teamManagementStats)
            .doc(_currentUserId!)
            .get();

        if (teamDoc.exists) {
          _handleTeamManagementDataUpdate(teamDoc.data()!);
        } else {
          await _handleNoTeamData();
        }
      } else {
        await _loadHistoricalData(selectedGameweek.value);
      }

      isLoading.value = false;
    } catch (e) {
      print('[ERROR] Error refreshing team data: $e');
      isLoading.value = false;
    }
  }

  /// Load current and available gameweeks with retry logic
  Future<void> _loadGameweekInfo({int retryCount = 0}) async {
    try {
      final apiService = ApiService();

      // Get current gameweek from various sources for robustness
      int latestGw = 0;

      try {
        // 1. Try ApiService
        final gwData = await apiService.getCurrentGameweek();
        latestGw = gwData['current'] ?? 0;
      } catch (e) {
        print('[WARNING] Failed to fetch current gameweek from API: $e');
      }

      // 2. Try UnifiedPointsService if API failed or returned 0
      if (latestGw == 0) {
        try {
          final unifiedService = Get.find<UnifiedPointsService>();
          latestGw = unifiedService.currentGameweek.value;
          print(
            '[INFO] Got current gameweek from UnifiedPointsService: $latestGw',
          );
        } catch (_) {}
      }

      // 3. Last fallback if still 0
      if (latestGw == 0) latestGw = 1;

      currentGameweek.value = latestGw;

      // Get available history weeks from API (specific weeks with standings)
      List<int> history = [];
      try {
        history = await apiService.getGameweeksWithHistory();
      } catch (e) {
        print('[WARNING] Failed to fetch history weeks from API: $e');
      }

      // NEW: Ensure ALL weeks from 1 to currentGameweek are available
      // This fixes the issue where only "Total" and the current week were shown
      for (int i = 1; i <= currentGameweek.value; i++) {
        if (!history.contains(i)) {
          history.add(i);
        }
      }

      history.sort((a, b) => b.compareTo(a)); // Sort descending
      availableGameweeks.assignAll(history);

      print(
        '[DEBUG] Gameweek info loaded: Current=${currentGameweek.value}, Total Available=${availableGameweeks.length} (Weeks: $availableGameweeks)',
      );
    } catch (e) {
      print(
        '[ERROR] Failed to load gameweek info (attempt ${retryCount + 1}): $e',
      );

      // Retry logic: up to 3 times with exponential backoff
      if (retryCount < 3) {
        final delay = Duration(seconds: (retryCount + 1) * 2);
        print('[DEBUG] Retrying gameweek info load in ${delay.inSeconds}s...');
        await Future.delayed(delay);
        return _loadGameweekInfo(retryCount: retryCount + 1);
      }

      // Final fallback if all retries fail
      if (currentGameweek.value == 0) currentGameweek.value = 1;
      if (availableGameweeks.isEmpty) {
        availableGameweeks.assignAll([1]);
        print('[WARNING] Using fallback gameweek info (Week 1 only)');
      }
    }
  }

  /// Switch the selected gameweek and reload data
  Future<void> selectGameweek(int gameweek) async {
    if (selectedGameweek.value == gameweek) return;

    print('[DEBUG] Switching to Gameweek $gameweek');
    selectedGameweek.value = gameweek;

    if (gameweek == 0 || gameweek == currentGameweek.value) {
      // Switch back to live listener
      await _setupFirestoreListeners();
      await refreshTeamData();
    } else {
      // Load historical snapshot
      _teamManagementStatsStream?.cancel();
      await _loadHistoricalData(gameweek);
    }
  }

  /// Load historical team management data for a specific gameweek
  Future<void> _loadHistoricalData(int gameweek) async {
    try {
      if (_currentUserId == null) return;

      isLoadingHistory.value = true;
      print(
        '[DEBUG] Loading historical data for user $_currentUserId GW$gameweek',
      );

      final apiService = ApiService();
      final historicalStats = await apiService.getHistoricalTeamManagementStats(
        _currentUserId!,
        gameweek,
      );

      _handleTeamManagementDataUpdate(historicalStats);
      isLoadingHistory.value = false;
      print('[SUCCESS] Historical data loaded for GW$gameweek');
    } catch (e) {
      print('[ERROR] Failed to load historical data: $e');
      isLoadingHistory.value = false;
      // You might want to handle partial failures or show an error state in the UI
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
    return await DraftTeamService.getDraftTeamInfo();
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
        'managerName':
            data['managerName'] ??
            (data['coach'] is Map ? data['coach']['name'] : null),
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
