import 'dart:convert';
import 'dart:async';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/premier_league_player_model.dart';
import '../models/premier_league_team_model.dart';
import '../models/team_buildbudget_model.dart';
import '../models/formation_model.dart';
import '../models/user_team_model.dart';
import '../models/draft_team_model.dart';
import '../services/premier_league_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/activity_tracking_service.dart';
import '../services/usage_logging_service.dart';
import '../services/toast_service.dart';
import '../services/direct_firestore_service.dart';
import '../constants/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

class TeamController extends GetxController {
  // Base storage keys - will be combined with user ID
  static const String _baseStorageKey = 'fantasy_team_selected_players_v4';
  static const String _baseFormationStorageKey = 'fantasy_team_formation_v3';
  static const String _baseTeamNameStorageKey = 'fantasy_team_name_v2';

  // Current user-specific storage keys
  String _storageKey = '';
  String _formationStorageKey = '';
  String _teamNameStorageKey = '';

  // Budget system (50 points for all team building)
  static const int totalBudget = ScoringSystem.leagueBudget;

  // League mode tracking (now always true since we use 50-point system)
  final RxBool isLeagueMode = true.obs;

  final RxList<PremierLeaguePlayer> selected = <PremierLeaguePlayer>[].obs;
  final RxList<PremierLeaguePlayer> substitutes = <PremierLeaguePlayer>[].obs;
  final Rx<Formation?> selectedFormation = Rx<Formation?>(null);
  final RxList<PremierLeagueTeam> allTeams = <PremierLeagueTeam>[].obs;
  final RxString selectedManagerName = ''.obs;
  final RxString captainId = ''.obs;
  final RxString viceCaptainId = ''.obs;
  final RxString teamName = 'My Team'.obs;
  final RxBool isViewMode = false.obs; // True when user can only view, not edit
  final Rx<UserTeam?> currentSavedTeam = Rx<UserTeam?>(null);
  final RxBool hasTeam = false.obs; // Observable for team existence state
  final Rx<DraftTeam?> currentDraftTeam = Rx<DraftTeam?>(null);
  final RxBool hasDraftTeam = false.obs; // Observable for draft team existence
  final RxBool isTeamDataLoading = true.obs; // Loading state for team data
  final RxBool isPlayerDataLoading = false.obs; // Loading state for player data
  final Rx<Map<String, dynamic>?> draftTeamInfo = Rx<Map<String, dynamic>?>(
    null,
  ); // Reactive draft team info
  final Rx<String?> selectedTeamId = Rx<String?>(
    null,
  ); // Track which team is being drafted from

  final GetStorage _box = GetStorage();
  final ApiService _apiService = ApiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Firebase stream subscriptions for event-based updates
  StreamSubscription<DocumentSnapshot>? _userTeamSubscription;
  StreamSubscription<DocumentSnapshot>? _draftTeamSubscription;
  bool _listenersSetup = false;

  // Budget calculations using position-based costs (50-point system)
  int get usedBudget {
    return selected.fold(
      0,
      (sum, p) => sum + ScoringSystem.getPlayerCost(p.position),
    );
  }

  int get remainingBudget {
    return (totalBudget - usedBudget).clamp(0, totalBudget);
  }

  double get usedBudgetPercent {
    return (usedBudget / totalBudget).clamp(0.0, 1.0);
  }

  // Budget status
  String get budgetStatus {
    if (remainingBudget == 0) return 'Points Budget Full';
    if (selected.length >= ScoringSystem.maxTeamSize) return 'Starting XI Full';
    if (selected.length + substitutes.length >= ScoringSystem.totalMaxTeamSize)
      return 'Team Full';
    if (usedBudgetPercent >= 0.9) return 'Points Budget Critical';
    if (usedBudgetPercent >= 0.7) return 'Points Budget High';
    return 'Points Budget Healthy';
  }

  Color get budgetStatusColor {
    if (remainingBudget == 0 || selected.length >= ScoringSystem.maxTeamSize)
      return Colors.red;
    if (selected.length + substitutes.length >= ScoringSystem.totalMaxTeamSize)
      return Colors.red;
    if (usedBudgetPercent >= 0.9) return Colors.orange;
    if (usedBudgetPercent >= 0.7) return Colors.yellow;
    return Colors.green;
  }

  // Formation validation using points system
  bool get isValidFormation {
    final gkCount = selected.where((p) => p.position == 'GK').length;
    final defCount = selected.where((p) => p.position == 'DEF').length;
    final midCount = selected.where((p) => p.position == 'MID').length;
    final fwdCount = selected.where((p) => p.position == 'FWD').length;

    return ScoringSystem.isValidFormation(
      goalkeeperCount: gkCount,
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }

  String get formationDisplay {
    if (!isValidFormation) return 'Invalid Formation';

    final defCount = selected.where((p) => p.position == 'DEF').length;
    final midCount = selected.where((p) => p.position == 'MID').length;
    final fwdCount = selected.where((p) => p.position == 'FWD').length;

    return ScoringSystem.getFormationDisplay(
      defenderCount: defCount,
      midfielderCount: midCount,
      forwardCount: fwdCount,
    );
  }

  // Team statistics
  double get averagePlayerPoints =>
      selected.isEmpty ? 0.0 : usedBudget / selected.length;
  int get totalTeamPoints => usedBudget;

  // Points tier distribution
  Map<String, int> get pointsTierDistribution {
    final distribution = <String, int>{};
    for (final player in selected) {
      final tier = player.pointsTier;
      distribution[tier] = (distribution[tier] ?? 0) + 1;
    }
    return distribution;
  }

  @override
  void onInit() {
    super.onInit();

    // Initialize user-specific storage keys
    _initializeUserSpecificKeys();

    _restoreFromStorage();
    _restoreFormationFromStorage();
    _restoreTeamNameFromStorage();

    // Ensure default formation is set if none restored
    if (selectedFormation.value == null) {
      print('TeamController: No formation restored, setting default 4-4-2');
      selectedFormation.value = defaultFormation;
    }

    // Initialize team state (direct Firebase query + event listeners)
    initializeTeamState();

    ever<List<PremierLeaguePlayer>>(selected, (_) => _persistToStorage());
    ever<List<PremierLeaguePlayer>>(substitutes, (_) => _persistToStorage());
    ever<Formation?>(selectedFormation, (_) => _persistFormationToStorage());
    ever<String>(teamName, (_) => _persistTeamNameToStorage());
    ever<String?>(selectedTeamId, (teamId) => _updateManagerFromTeam(teamId));
  }

  @override
  void onClose() {
    // Clean up Firestore listeners
    _userTeamSubscription?.cancel();
    _draftTeamSubscription?.cancel();
    _listenersSetup = false;
    super.onClose();
  }

  /// Initialize user-specific storage keys based on current user
  void _initializeUserSpecificKeys() {
    try {
      final currentUserId = _getCurrentUserId();
      if (currentUserId.isNotEmpty) {
        _storageKey = '${_baseStorageKey}_$currentUserId';
        _formationStorageKey = '${_baseFormationStorageKey}_$currentUserId';
        _teamNameStorageKey = '${_baseTeamNameStorageKey}_$currentUserId';

        print(
          '🔑 TeamController: Initialized user-specific storage keys for user: $currentUserId',
        );
        print(
          '🔑 Storage keys: $_storageKey, $_formationStorageKey, $_teamNameStorageKey',
        );
      } else {
        // Fallback to base keys if no user ID (shouldn't happen in normal flow)
        _storageKey = _baseStorageKey;
        _formationStorageKey = _baseFormationStorageKey;
        _teamNameStorageKey = _baseTeamNameStorageKey;

        print(
          '[WARNING] TeamController: No user ID found, using base storage keys',
        );
      }
    } catch (e) {
      print(
        '[ERROR] TeamController: Error initializing user-specific keys: $e',
      );
      // Fallback to base keys
      _storageKey = _baseStorageKey;
      _formationStorageKey = _baseFormationStorageKey;
      _teamNameStorageKey = _baseTeamNameStorageKey;
    }
  }

  // Initialize team state on startup (direct Firebase query + event listeners)
  Future<void> initializeTeamState() async {
    if (_isInitialized) {
      print('[DEBUG] TeamController: Already initialized, skipping');
      return;
    }

    try {
      // Set transition flag during initialization
      _isTransitioning = true;

      // Only show loading if we don't have any data yet to prevent flicker during back navigation
      if (!hasTeam.value && !hasDraftTeam.value) {
        isTeamDataLoading.value = true;
      }

      print(
        '[INFO] TeamController: Starting team state check from Firebase...',
      );

      final userId = _getCurrentUserId();
      if (userId.isEmpty) {
        print('[WARNING] TeamController: No user ID, cannot load team state');
        _isTransitioning = false;
        return;
      }

      // 1. Initial state check: Query Firebase directly
      await _checkTeamStateFromFirebase(userId);

      // 2. Set up event listeners for real-time updates
      _setupFirestoreListeners(userId);

      // Clear transition flag and validate state
      _isTransitioning = false;
      isTeamDataLoading.value = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Sanitize data once on initialization
        _validateAndSanitizeTeamState();
        _validateTeamState();
      });

      _isInitialized = true;
      print(
        '[SUCCESS] TeamController: Team state initialized and listeners setup',
      );
    } catch (e) {
      print('[ERROR] TeamController: Error initializing team state: $e');
      // Only stop loading if it's NOT a permission error (which implies we should wait/retry)
      if (e.toString().contains('permission-denied')) {
        print(
          '[INFO] TeamController: Permission denied, keeping loading state active while waiting for auth update.',
        );
      } else {
        isTeamDataLoading.value = false;
      }
    } finally {
      _isTransitioning = false;
    }
  }

  /// Check team state directly from Firebase (one-time initial query)
  Future<void> _checkTeamStateFromFirebase(String userId) async {
    try {
      print('[INFO] TeamController: Checking team state from Firebase...');

      // Check for saved team (userTeams collection)
      final userTeamDoc = await _firestore
          .collection(FirestoreCollections.userTeams)
          .doc(userId)
          .get();

      if (userTeamDoc.exists) {
        print('[INFO] TeamController: Found saved team in Firebase');
        await _loadTeamFromFirebaseDoc(userTeamDoc);
        return; // Team found, stop here
      } else if (selected.isNotEmpty) {
        // LOCAL DATA HINT: We have local data but get() failed. Retry with server.
        print(
          '[INFO] TeamController: Local data exists but not found in cache. Retrying from server...',
        );
        final serverUserTeamDoc = await _firestore
            .collection(FirestoreCollections.userTeams)
            .doc(userId)
            .get(const GetOptions(source: Source.server));

        if (serverUserTeamDoc.exists) {
          print('[INFO] TeamController: Found saved team in Firebase (Server)');
          await _loadTeamFromFirebaseDoc(serverUserTeamDoc);
          return;
        }
      }

      // Check for draft team (draft_teams collection)
      final draftTeamDoc = await _firestore
          .collection(FirestoreCollections.draftTeams)
          .doc(userId)
          .get();

      if (draftTeamDoc.exists) {
        print('[INFO] TeamController: Found draft team in Firebase');
        await _loadDraftTeamFromFirebaseDoc(draftTeamDoc);
        return; // Draft team found, stop here
      }

      // NO DATA IN FIREBASE - Check local storage as a final fallback
      print(
        '[INFO] TeamController: No team or draft in Firebase, checking local storage...',
      );
      final localDraft = await DraftTeamService.loadDraftTeam();
      if (localDraft != null) {
        print('[SUCCESS] TeamController: Found draft in local storage');
        _restoreDraftTeamState(localDraft);
        return;
      }

      // No team found anywhere
      print('[INFO] TeamController: No team or draft found - transition now');
      _transitionToNoTeamState();
    } catch (e) {
      print(
        '[ERROR] TeamController: Error checking team state from Firebase: $e',
      );

      // Final fallback on error
      final localDraft = await DraftTeamService.loadDraftTeam();
      if (localDraft != null) {
        _restoreDraftTeamState(localDraft);
      } else {
        _transitionToNoTeamState();
      }
    }
  }

  /// Set up Firestore listeners for event-based updates
  void _setupFirestoreListeners(String userId) {
    if (_listenersSetup) {
      print('[DEBUG] TeamController: Listeners already setup, skipping');
      return;
    }

    try {
      print('[INFO] TeamController: Setting up Firestore event listeners...');

      // Listen to userTeams collection (team creation/deletion/updates)
      _userTeamSubscription = _firestore
          .collection(FirestoreCollections.userTeams)
          .doc(userId)
          .snapshots()
          .listen(
            (snapshot) {
              print(
                '[EVENT] TeamController: UserTeam document changed, exists=${snapshot.exists}',
              );
              if (snapshot.exists) {
                _loadTeamFromFirebaseDoc(snapshot);
              } else {
                // Team deleted, check for draft
                _checkDraftTeamAfterTeamDeleted(userId);
              }
            },
            onError: (error) {
              print(
                '[ERROR] TeamController: Error in userTeam listener: $error',
              );
            },
          );

      // Listen to draft_teams collection (draft creation/deletion/updates)
      _draftTeamSubscription = _firestore
          .collection(FirestoreCollections.draftTeams)
          .doc(userId)
          .snapshots()
          .listen(
            (snapshot) {
              print(
                '[EVENT] TeamController: DraftTeam document changed, exists=${snapshot.exists}',
              );
              if (snapshot.exists) {
                // Only load draft if no saved team exists
                if (!hasTeam.value) {
                  _loadDraftTeamFromFirebaseDoc(snapshot);
                }
              } else {
                // Draft deleted, update state if needed
                if (hasDraftTeam.value && !hasTeam.value) {
                  _transitionToNoTeamState();
                }
              }
            },
            onError: (error) {
              print(
                '[ERROR] TeamController: Error in draftTeam listener: $error',
              );
            },
          );

      _listenersSetup = true;
      print('[SUCCESS] TeamController: Firestore listeners setup successfully');
    } catch (e) {
      print('[ERROR] TeamController: Error setting up Firestore listeners: $e');
    }
  }

  /// Initialize team state synchronously for immediate UI display
  /// NOTE: Now uses Firebase directly (same as initializeTeamState)
  Future<void> initializeTeamStateSynchronously() async {
    // Reset initialization flag to allow re-initialization
    _isInitialized = false;
    // Use the same Firebase-based initialization
    await initializeTeamState();
  }

  // Validate team integrity - ensure max 3 players per team
  bool validateTeamIntegrity(String? newPlayerTeamId) {
    if (newPlayerTeamId == null) return true;

    int count = 0;
    for (final player in selected) {
      if (player.teamId == newPlayerTeamId) count++;
    }
    for (final player in substitutes) {
      if (player.teamId == newPlayerTeamId) count++;
    }

    // Max 3 players from the same team
    if (count >= 3) {
      debugPrint(
        '[ERROR] TeamController: Max 3 players from team $newPlayerTeamId allowed.',
      );
      return false;
    }

    return true;
  }

  // Get count of players from a specific team
  int getPlayerCountFromTeam(String teamId) {
    int count = 0;
    for (final player in selected) {
      if (player.teamId == teamId) count++;
    }
    for (final player in substitutes) {
      if (player.teamId == teamId) count++;
    }
    return count;
  }

  // Get total count of players in a specific position
  int getPositionCount(String position) {
    int count = 0;
    for (final player in selected) {
      if (player.position == position) count++;
    }
    for (final player in substitutes) {
      if (player.position == position) count++;
    }
    return count;
  }

  // Check if position is full in the current FORMATION (Starting XI)
  bool isFormationPositionFull(String position) {
    // FAIL-SECURE: If no formation is selected, assume limits are breached to prevent cheating.
    if (selectedFormation.value == null) {
      print(
        '[ERROR] isFormationPositionFull: No formation selected! Blocking addition.',
      );
      // Attempt to self-heal but safely defer state modifications to after build phase
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (selectedFormation.value == null) {
          selectedFormation.value = defaultFormation;
          print('[INFO] Auto-corrected to default formation.');
        }
      });
      return true; // Block invalid op. User can retry now that default is set.
    }

    final currentCount = selected.where((p) => p.position == position).length;
    final limit = selectedFormation.value!.positions[position] ?? 0;

    print(
      '[DEBUG] Formation Check: ${position}, Current: $currentCount, Limit: $limit (${selectedFormation.value!.name})',
    );

    return currentCount >= limit;
  }

  // Check if position is full (Total Squad Limit) - Renamed for clarity
  bool isSquadPositionFull(String position) {
    final count = getPositionCount(position);
    switch (position) {
      case 'GK':
        return count >= ScoringSystem.maxGK;
      case 'DEF':
        return count >= ScoringSystem.maxDEF;
      case 'MID':
        return count >= ScoringSystem.maxMID;
      case 'FWD':
        return count >= ScoringSystem.maxFWD;
      default:
        return true;
    }
  }

  // Smart Filtering Helpers
  // -----------------------

  // Check if the team limit (3 players) is reached for a specific team
  bool isTeamLimitReached(String teamId) {
    if (teamId.isEmpty) return false;
    final count =
        selected.where((p) => p.teamId == teamId).length +
        substitutes.where((p) => p.teamId == teamId).length;
    return count >= 3;
  }

  // Check if position limit is reached based on current phase (XI vs Squad)
  bool isPositionLimitReachedForCurrentPhase(String position) {
    // Phase 1: Filling Starting XI
    if (selected.length < 11) {
      return isFormationPositionFull(position);
    }
    // Phase 2: Filling Substitutes
    else {
      return isSquadPositionFull(position);
    }
  }

  // Deprecated alias for backward compatibility
  bool isPositionFull(String position) => isSquadPositionFull(position);

  // Get the team ID of the current team (returns null if mixed teams)
  String? getCurrentTeamId() {
    if (selected.isEmpty) return null;

    final firstTeamId = selected.first.teamId;

    // Check if all players are from the same team
    for (final player in selected) {
      if (player.teamId != firstTeamId) {
        return null; // Mixed teams
      }
    }

    // Check substitutes as well
    for (final player in substitutes) {
      if (player.teamId != firstTeamId) {
        return null; // Mixed teams
      }
    }

    return firstTeamId;
  }

  bool isInTeam(String playerId) => selected.any((p) => p.id == playerId);
  bool isInSubstitutes(String playerId) =>
      substitutes.any((p) => p.id == playerId);
  bool isInAnyTeam(String playerId) =>
      isInTeam(playerId) || isInSubstitutes(playerId);

  Future<void> addPlayer(PremierLeaguePlayer player) async {
    // Prevent concurrent player operations
    if (isPlayerOperationLoading.value) {
      print('TeamController: Player operation already in progress');
      return;
    }

    isPlayerOperationLoading.value = true;

    try {
      // Check if in view mode
      if (isViewMode.value) {
        ToastService.showWarning(
          'You can only view your team during non-drafting periods.',
        );
        return;
      }

      if (isInTeam(player.id) || isInSubstitutes(player.id)) return;

      // Rule 1: Max 3 Players per Premier League Team
      if (getPlayerCountFromTeam(player.teamId) >= 3) {
        ToastService.showError(
          'You already have 3 players from ${player.teamName}. Limit reached.',
        );
        return;
      }

      // Rule 2: Check Max Team Size (Starters)
      if (selected.length >= ScoringSystem.maxTeamSize) {
        ToastService.showError(
          'Your starting XI is full (${ScoringSystem.maxTeamSize} players). Add to substitutes instead.',
        );
        return;
      }

      // Rule 3: STRICT FORMATION CHECK for Starting XI
      // We must check if the specific position in the formation is full.
      print(
        '[DEBUG] addPlayer: Checking formation limit for ${player.position}...',
      );
      print('[DEBUG] Current Formation: ${selectedFormation.value?.name}');
      print('[DEBUG] Limits: ${selectedFormation.value?.positions}');

      if (isFormationPositionFull(player.position)) {
        final formationName = selectedFormation.value?.name ?? 'Formation';
        final limit = selectedFormation.value?.positions[player.position] ?? 0;
        print('[DEBUG] BLOCKED: Limit reached ($limit) for ${player.position}');

        ToastService.showError(
          'Cannot add more ${player.positionDisplay}s to Starting XI. $formationName allows only $limit.',
        );
        return;
      }

      // Rule 4: Check Total Position Limits (Squad)
      // Just in case checking formation doesn't cover total squad limits (e.g. if formation is valid but squad is weird)
      if (isSquadPositionFull(player.position)) {
        ToastService.showError(
          'Cannot add more ${player.positionDisplay}s. Squad limit reached.',
        );
        return;
      }

      // Rule 5: Restrict Starting XI to Max 1 Goalkeeper
      // (Redundant with Formation check usually, but good for safety)
      if (player.position == 'GK') {
        final currentGKs = selected.where((p) => p.position == 'GK').length;
        if (currentGKs >= 1) {
          ToastService.showError(
            'You can only have 1 Goalkeeper in your starting XI.',
          );
          return;
        }
      }

      // Add player
      selected.add(player);

      // Enhanced snackbar showing remaining positions
      String message = '${player.name} added to your starting XI!';

      if (selectedFormation.value != null) {
        final remaining = remainingPositions;
        final remainingList = remaining.entries
            .where((entry) => entry.value > 0)
            .map((entry) => '${entry.value} ${entry.key}')
            .join(', ');
        if (remainingList.isNotEmpty) {
          message += '\nRemaining positions: $remainingList';
        }
      }

      // message += '\nBudget remaining: $remainingBudget points';

      // Get.snackbar(
      //   'Player Added',
      //   message,
      //   duration: const Duration(milliseconds: 2000),
      //   backgroundColor: Colors.green,
      //   colorText: Colors.white,
      // );

      // Update reactive draft team info if we have a draft team
      if (hasDraftTeam.value) {
        _updateDraftTeamInfo();
      }
    } catch (error) {
      print('TeamController: Error adding player: $error');
      // Get.snackbar(
      //   'Error',
      //   'Failed to add player: $error',
      //   backgroundColor: Colors.red,
      //   colorText: Colors.white,
      // );
    } finally {
      isPlayerOperationLoading.value = false;
    }
  }

  Future<void> removePlayer(String playerId) async {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    final player = selected.firstWhere((p) => p.id == playerId);
    final playerCost = ScoringSystem.getPlayerCost(player.position);

    // Remove player (budget is automatically recalculated)
    selected.removeWhere((p) => p.id == playerId);

    // Get.snackbar(
    //   'Player Removed',
    //   '${player.name} (${playerCost} points) removed from your starting XI.\nBudget remaining: $remainingBudget points.',
    //   duration: const Duration(milliseconds: 1500),
    //   backgroundColor: Colors.blue,
    //   colorText: Colors.white,
    // );

    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      if (_isTransitioning) {
        _updateDraftTeamInfoSilently();
      } else {
        _updateDraftTeamInfo();
      }
    }
  }

  Future<void> addSubstitute(PremierLeaguePlayer player) async {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    if (isInAnyTeam(player.id)) return;

    // Rule 1: Max 3 Players per Premier League Team
    if (getPlayerCountFromTeam(player.teamId) >= 3) {
      ToastService.showError(
        'You already have 3 players from ${player.teamName}. Limit reached.',
      );
      return;
    }

    // Rule: Must complete Starting XI first
    if (selected.length < ScoringSystem.maxTeamSize) {
      ToastService.showWarning(
        'Please complete your Starting XI (${ScoringSystem.maxTeamSize} players) before adding substitutes.',
      );
      return;
    }

    // Check if we already have max substitutes
    if (substitutes.length >= ScoringSystem.maxSubstitutes) {
      ToastService.showError(
        'You can only have ${ScoringSystem.maxSubstitutes} substitute players.',
      );
      return;
    }

    // Rule 3: Check Total Position Limits
    if (isPositionFull(player.position)) {
      ToastService.showError(
        'Cannot add more ${player.positionDisplay}s. Position limit reached for full squad.',
      );
      return;
    }

    substitutes.add(player);
    // Get.snackbar(
    //   'Substitute Added',
    //   '${player.name} (${playerCost} points) added to your substitutes!\nBudget remaining: $remainingBudget points',
    //   duration: const Duration(milliseconds: 1500),
    //   backgroundColor: Colors.green,
    //   colorText: Colors.white,
    // );

    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      if (_isTransitioning) {
        _updateDraftTeamInfoSilently();
      } else {
        _updateDraftTeamInfo();
      }
    }
  }

  Future<void> removeSubstitute(String playerId) async {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    final player = substitutes.firstWhere((p) => p.id == playerId);
    final playerCost = ScoringSystem.getPlayerCost(player.position);

    // Remove substitute (budget is automatically recalculated)
    substitutes.removeWhere((p) => p.id == playerId);

    // Get.snackbar(
    //   'Substitute Removed',
    //   '${player.name} (${playerCost} points) removed from your substitutes.\nBudget remaining: $remainingBudget points.',
    //   duration: const Duration(milliseconds: 1500),
    //   backgroundColor: Colors.blue,
    //   colorText: Colors.white,
    // );

    // Update reactive draft team info if we have a draft team
    if (hasDraftTeam.value) {
      if (_isTransitioning) {
        _updateDraftTeamInfoSilently();
      } else {
        _updateDraftTeamInfo();
      }
    }
  }

  void toggleCaptain(String playerId) {
    if (captainId.value == playerId) {
      captainId.value = '';
    } else {
      captainId.value = playerId;
      if (viceCaptainId.value == playerId) {
        viceCaptainId.value = '';
      }
    }
  }

  void toggleViceCaptain(String playerId) {
    if (viceCaptainId.value == playerId) {
      viceCaptainId.value = '';
    } else {
      viceCaptainId.value = playerId;
      if (captainId.value == playerId) {
        captainId.value = '';
      }
    }
  }

  /// Swap a player between starting XI and substitutes
  void substitutePlayer(String playerId, {required bool toStartingXI}) {
    if (toStartingXI) {
      // Move from substitutes to starting XI
      final player = substitutes.firstWhere((p) => p.id == playerId);

      // Check if we can add to starting XI (formation constraints)
      if (!canAddPlayerToPosition(player.position)) {
        ToastService.showWarning(
          'Position ${player.position} is full in your starting XI.',
        );
        return;
      }

      // Remove from substitutes and add to starting XI
      substitutes.removeWhere((p) => p.id == playerId);
      selected.add(player);

      ToastService.showSuccess(
        '${player.name} moved from substitutes to starting XI!',
      );
      unawaited(_persistLineupAfterSubstitution());
    } else {
      // Move from starting XI to substitutes
      final player = selected.firstWhere((p) => p.id == playerId);

      // Remove from starting XI and add to substitutes
      selected.removeWhere((p) => p.id == playerId);
      substitutes.add(player);

      ToastService.showInfo(
        '${player.name} moved from starting XI to substitutes!',
      );
      unawaited(_persistLineupAfterSubstitution());
    }
  }

  /// Perform a substitution: swap a starting XI player with a substitute
  void performSubstitution(
    String startingXIPlayerId,
    String substitutePlayerId,
  ) {
    final startingXIPlayer = selected.firstWhere(
      (p) => p.id == startingXIPlayerId,
    );
    final substitutePlayer = substitutes.firstWhere(
      (p) => p.id == substitutePlayerId,
    );

    // Check if positions are compatible
    if (startingXIPlayer.position != substitutePlayer.position) {
      ToastService.showWarning(
        'Can only substitute players of the same position.',
      );
      return;
    }

    // Preserve list index so FootballPitchWidget keeps the same formation slot
    // (pitch maps slots using order of players per position in `selected`).
    final starterIndex = selected.indexWhere((p) => p.id == startingXIPlayerId);
    if (starterIndex < 0) return;

    selected.removeAt(starterIndex);
    substitutes.removeWhere((p) => p.id == substitutePlayerId);

    selected.insert(starterIndex, substitutePlayer);
    substitutes.add(startingXIPlayer);

    ToastService.showSuccess(
      'Substitution made: ${substitutePlayer.name} ↔ ${startingXIPlayer.name}',
    );
    unawaited(_persistLineupAfterSubstitution());
  }

  // Add a flag to prevent concurrent clear operations
  bool _isClearingTeam = false;

  // Loading state for UI
  final RxBool isLoading = false.obs;

  // Loading state for player operations to prevent race conditions
  final RxBool isPlayerOperationLoading = false.obs;

  // Flag to prevent state validation during transitions
  bool _isTransitioning = false;

  // Initialization flag to prevent multiple initializations
  bool _isInitialized = false;

  // Method to update draft team state from Firestore
  void updateDraftTeamState(Map<String, dynamic> draftData) {
    try {
      // Update draft team observable - create DraftTeam object manually
      currentDraftTeam.value = DraftTeam(
        teamId: draftData['teamId'] as String?,
        teamName: draftData['teamName'] ?? 'My Team',
        selectedPlayerIds: List<String>.from(
          draftData['selectedPlayerIds'] ?? [],
        ),
        substitutePlayerIds: List<String>.from(
          draftData['substitutePlayerIds'] ?? [],
        ),
        formation: draftData['formation'] != null
            ? Formation.fromJson(draftData['formation'])
            : null,
        managerName:
            draftData['managerName'] as String? ??
            (draftData['coach'] != null ? draftData['coach']['name'] : null),
        totalTeamValue: draftData['totalTeamValue']?.toInt() ?? 0,
        remainingBudget: draftData['remainingBudget']?.toInt() ?? 50,
        lastSavedAt: draftData['lastSavedAt'] != null
            ? DateTime.parse(draftData['lastSavedAt'])
            : DateTime.now(),
        isComplete: draftData['isComplete'] ?? false,
        captainId: draftData['captainId'] as String?,
        viceCaptainId: draftData['viceCaptainId'] as String?,
      );
      hasDraftTeam.value = true;

      print('[SUCCESS] Draft team state updated from Firestore');
    } catch (e) {
      print('[ERROR] Error updating draft team state: $e');
    }
  }

  Future<void> clearTeam() async {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    // Prevent concurrent clear operations
    if (_isClearingTeam) {
      print('TeamController: Clear team operation already in progress');
      return;
    }

    _isClearingTeam = true;
    isLoading.value = true;

    try {
      // Calculate total budget used before clearing
      final totalBudgetUsed = usedBudget;
      final playerCount = selected.length + substitutes.length;

      print(
        'TeamController: Starting to clear $playerCount players (${selected.length} starting XI + ${substitutes.length} substitutes)',
      );
      print('TeamController: Total budget used: $totalBudgetUsed points');

      // Clear the team (both starting XI and substitutes)
      selected.clear();
      substitutes.clear();
      print('TeamController: Team cleared successfully');

      // Save the empty state to Firestore immediately
      await autoSaveDraftTeam();

      // Manually trigger update for GetBuilder listeners
      update();

      // ToastService.showSuccess(
      //   'All players removed. Budget reset to $totalBudget points.',
      // );
    } catch (error) {
      print('TeamController: Error clearing team: $error');
      ToastService.showError('Failed to clear team. Please try again.');
    } finally {
      _isClearingTeam = false;
      isLoading.value = false;
    }
  }

  /// Clear all team data and reset to clean state
  Future<void> clearAllTeamData() async {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    // Calculate total budget used before clearing
    final totalBudgetUsed = usedBudget;
    final playerCount = selected.length + substitutes.length;

    if (playerCount > 0) {
      print(
        'TeamController: Clearing $playerCount players (${selected.length} starting XI + ${substitutes.length} substitutes) in clearAllTeamData',
      );
      print('TeamController: Total budget used: $totalBudgetUsed points');
    }

    _clearTeamDataInternal();
  }

  // Force clear all team data (used during deletion)
  void forceClearAllTeamData() {
    _clearTeamDataInternal();
  }

  // Clear team data for fresh team building (when switching teams)
  void clearTeamForNewSelection() {
    debugPrint(
      '[REFRESHING] TeamController: Clearing team data for new team selection',
    );
    _clearTeamDataInternal();
    hasTeam.value = false; // Reset team state
  }

  // Internal method to clear team data
  void _clearTeamDataInternal() {
    selected.clear();
    substitutes.clear();
    selectedFormation.value = null;
    selectedManagerName.value = '';
    teamName.value = 'My Team';

    // Clear storage
    _box.remove(_storageKey);
    _box.remove(_formationStorageKey);
    // Coach storage removal removed
    _box.remove(_teamNameStorageKey);

    print('Team data cleared successfully');
  }

  // Team naming functionality
  void setTeamName(String name) {
    if (name.trim().isEmpty) {
      ToastService.showError('Team name cannot be empty.');
      return;
    }

    if (name.length > 30) {
      ToastService.showError('Team name must be 30 characters or less.');
      return;
    }

    teamName.value = name.trim();
    ToastService.showSuccess('Team name updated to: ${teamName.value}');
  }

  // Formation management with validation and user guidance
  void selectFormation(Formation formation) {
    // Check if in view mode
    if (isViewMode.value) {
      ToastService.showWarning(
        'You can only view your team during non-drafting periods.',
      );
      return;
    }

    // Check if this is a formation change (not initial selection)
    final isFormationChange =
        selectedFormation.value != null &&
        selectedFormation.value!.name != formation.name;

    // Validate formation compatibility and provide guidance
    final validationResult = _validateFormationChange(formation);

    if (validationResult['isCompatible']) {
      // Formation is compatible, allow change
      selectedFormation.value = formation;

      if (isFormationChange) {
        ToastService.showSuccess(
          'Switched to ${formation.name} formation successfully!',
        );
      }
    } else {
      // Formation incompatible, show guidance but still allow change
      selectedFormation.value = formation;

      if (isFormationChange) {
        // Show detailed message with colored instructions
        _showFormationChangeSnackbar(validationResult['message']);
      }
    }
  }

  // Validate formation change and provide user guidance
  Map<String, dynamic> _validateFormationChange(Formation newFormation) {
    final currentPlayers = selected;
    final currentCounts = <String, int>{
      'GK': currentPlayers.where((p) => p.position == 'GK').length,
      'DEF': currentPlayers.where((p) => p.position == 'DEF').length,
      'MID': currentPlayers.where((p) => p.position == 'MID').length,
      'FWD': currentPlayers.where((p) => p.position == 'FWD').length,
    };

    final requiredCounts = newFormation.positions;
    final issues = <String>[];
    final suggestions = <String>[];

    // Check each position requirement
    for (final entry in requiredCounts.entries) {
      final position = entry.key;
      final required = entry.value;
      final current = currentCounts[position] ?? 0;

      if (current < required) {
        final needed = required - current;
        issues.add('Need $needed more ${position}${needed > 1 ? 's' : ''}');
        suggestions.add('Add $needed ${position}${needed > 1 ? 's' : ''}');
      } else if (current > required) {
        final excess = current - required;
        issues.add('Too many ${position}s (remove $excess)');
        suggestions.add('Remove $excess ${position}${excess > 1 ? 's' : ''}');
      }
    }

    // Generate specific and explicit guidance message
    String message;
    if (issues.isEmpty) {
      message =
          'Formation ${newFormation.name} is perfect for your current team!';
      return {'isCompatible': true, 'message': message};
    } else {
      // Create explicit instructions for each position
      final explicitInstructions = <String>[];

      for (final entry in requiredCounts.entries) {
        final position = entry.key;
        final required = entry.value;
        final current = currentCounts[position] ?? 0;

        if (current < required) {
          final needed = required - current;
          explicitInstructions.add(
            'Add $needed ${position}${needed > 1 ? 's' : ''}',
          );
        } else if (current > required) {
          final excess = current - required;
          explicitInstructions.add(
            'Remove $excess ${position}${excess > 1 ? 's' : ''}',
          );
        }
      }

      // Separate add and remove instructions
      final addInstructions = explicitInstructions
          .where((s) => s.startsWith('Add'))
          .toList();
      final removeInstructions = explicitInstructions
          .where((s) => s.startsWith('Remove'))
          .toList();

      // Create comprehensive message with both add and remove instructions
      final instructionParts = <String>[];
      if (addInstructions.isNotEmpty) {
        instructionParts.add('${addInstructions.join(', ')}');
      }
      if (removeInstructions.isNotEmpty) {
        instructionParts.add('${removeInstructions.join(', ')}');
      }

      message =
          'To complete ${newFormation.name}: ${instructionParts.join(', ')}';

      return {
        'isCompatible': false,
        'message': message,
        'addInstructions': addInstructions,
        'removeInstructions': removeInstructions,
      };
    }
  }

  Formation? get currentFormation => selectedFormation.value;

  // Show formation change toast with instructions
  void _showFormationChangeSnackbar(String message) {
    ToastService.showInfo(message);
  }

  // Build colored text spans for add/remove instructions
  List<TextSpan> _buildColoredTextSpans(String message) {
    final spans = <TextSpan>[];
    final parts = message.split(' ');

    for (int i = 0; i < parts.length; i++) {
      final part = parts[i];

      if (part.startsWith('Add')) {
        // Find the complete add instruction
        final addInstruction = <String>[];
        while (i < parts.length &&
            !parts[i].startsWith('Remove') &&
            !parts[i].startsWith('To')) {
          addInstruction.add(parts[i]);
          i++;
        }
        i--; // Adjust for the loop increment

        spans.add(
          TextSpan(
            text: '${addInstruction.join(' ')} ',
            style: const TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      } else if (part.startsWith('Remove')) {
        // Find the complete remove instruction
        final removeInstruction = <String>[];
        while (i < parts.length &&
            !parts[i].startsWith('Add') &&
            !parts[i].startsWith('To')) {
          removeInstruction.add(parts[i]);
          i++;
        }
        i--; // Adjust for the loop increment

        spans.add(
          TextSpan(
            text: '${removeInstruction.join(' ')} ',
            style: const TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: '$part '));
      }
    }

    return spans;
  }

  // Manager management derived from team
  void _updateManagerFromTeam(String? teamId) {
    if (teamId == null) {
      selectedManagerName.value = '';
      return;
    }
    final team = allTeams.firstWhereOrNull((t) => t.id == teamId);
    selectedManagerName.value = team?.manager ?? '';
  }

  String get currentManagerName => selectedManagerName.value;

  // Get remaining positions based on effective formation (selected or default)
  Map<String, int> get remainingPositions {
    final formation = effectiveFormation;
    final current = <String, int>{};

    for (final player in selected) {
      current[player.position] = (current[player.position] ?? 0) + 1;
    }

    final remaining = <String, int>{};
    for (final entry in formation.positions.entries) {
      final remainingCount = (entry.value - (current[entry.key] ?? 0)).clamp(
        0,
        entry.value,
      );
      if (remainingCount > 0) {
        remaining[entry.key] = remainingCount;
      }
    }

    return remaining;
  }

  // Get filled positions based on effective formation (selected or default)
  Map<String, int> get filledPositions {
    final formation = effectiveFormation;
    final current = <String, int>{};

    for (final player in selected) {
      current[player.position] = (current[player.position] ?? 0) + 1;
    }

    final filled = <String, int>{};
    for (final entry in formation.positions.entries) {
      final filledCount = (current[entry.key] ?? 0).clamp(0, entry.value);
      filled[entry.key] = filledCount;
    }

    return filled;
  }

  // Formation progress
  double get formationProgress {
    final formation = effectiveFormation;
    int totalRequired = 0;
    int totalFilled = 0;

    for (final entry in formation.positions.entries) {
      totalRequired += entry.value;
      totalFilled += selected.where((p) => p.position == entry.key).length;
    }

    return totalRequired > 0 ? totalFilled / totalRequired : 0.0;
  }

  // Check if formation is complete (Starting XI only)
  bool get isFormationComplete {
    final formation = effectiveFormation;
    for (final entry in formation.positions.entries) {
      final currentCount = selected
          .where((p) => p.position == entry.key)
          .length;
      if (currentCount != entry.value) return false;
    }

    return true;
  }

  // Check if entire squad is complete (Starting XI + Substitutes)
  bool get isSquadComplete {
    // Must have full starting XI
    if (!isFormationComplete) return false;

    // Must have full substitutes (Total 16)
    return (selected.length + substitutes.length) >=
        ScoringSystem.totalMaxTeamSize;
  }

  // Get formation validation message with actionable guidance
  String get formationValidationMessage {
    if (selectedFormation.value == null)
      return 'Default formation (4-4-2) applied automatically';

    if (isFormationComplete) return 'Formation complete! Your team is ready.';

    final formation = selectedFormation.value!;
    final issues = <String>[];
    final suggestions = <String>[];

    // Analyze current team composition
    for (final entry in formation.positions.entries) {
      final currentCount = selected
          .where((p) => p.position == entry.key)
          .length;
      if (currentCount < entry.value) {
        final needed = entry.value - currentCount;
        issues.add('Need $needed more ${entry.key}${needed > 1 ? 's' : ''}');
        suggestions.add('Add $needed ${entry.key}${needed > 1 ? 's' : ''}');
      } else if (currentCount > entry.value) {
        final excess = currentCount - entry.value;
        issues.add('Too many ${entry.key}s (remove $excess)');
        suggestions.add('Remove $excess ${entry.key}${excess > 1 ? 's' : ''}');
      }
    }

    if (issues.isEmpty) return 'Formation complete!';

    // Create explicit instructions for each position
    final explicitInstructions = <String>[];

    for (final entry in formation.positions.entries) {
      final position = entry.key;
      final required = entry.value;
      final current = selected.where((p) => p.position == position).length;

      if (current < required) {
        final needed = required - current;
        explicitInstructions.add(
          'Add $needed ${position}${needed > 1 ? 's' : ''}',
        );
      } else if (current > required) {
        final excess = current - required;
        explicitInstructions.add(
          'Remove $excess ${position}${excess > 1 ? 's' : ''}',
        );
      }
    }

    // Prioritize adding over removing for better user experience
    final addInstructions = explicitInstructions
        .where((s) => s.startsWith('Add'))
        .toList();
    final removeInstructions = explicitInstructions
        .where((s) => s.startsWith('Remove'))
        .toList();

    if (addInstructions.isNotEmpty) {
      return 'To complete ${formation.name}: ${addInstructions.join(', ')}';
    } else if (removeInstructions.isNotEmpty) {
      return 'To complete ${formation.name}: ${removeInstructions.join(', ')}';
    }

    return issues.join(', ');
  }

  // Get default formation (4-4-2)
  Formation get defaultFormation {
    return Formation(
      id: '4-4-2',
      name: '4-4-2',
      positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
      description: 'Classic balanced formation',
    );
  }

  // Get effective formation (selected or default)
  Formation get effectiveFormation {
    return selectedFormation.value ?? defaultFormation;
  }

  // Get formation status color
  Color get formationStatusColor {
    if (isFormationComplete) return Colors.green;
    if (formationProgress >= 0.7) return Colors.orange;
    return Colors.red;
  }

  // Public method to check if a player can be added to a position
  bool canAddPlayerToPosition(String position) {
    final formation = effectiveFormation;
    final currentCount = selected.where((p) => p.position == position).length;
    final maxCount = formation.positions[position] ?? 0;

    return currentCount < maxCount;
  }

  // Get players by position
  List<PremierLeaguePlayer> getPlayersByPosition(String position) {
    return selected.where((p) => p.position == position).toList();
  }

  // Get team value (now in points)
  int get teamValue => usedBudget;

  // Team size getters
  int get startingXISize => selected.length;
  int get substitutesSize => substitutes.length;
  int get totalTeamSize => selected.length + substitutes.length;

  // Check if team is full
  bool get isStartingXIFull => selected.length >= ScoringSystem.maxTeamSize;
  bool get isSubstitutesFull =>
      substitutes.length >= ScoringSystem.maxSubstitutes;
  bool get isTeamFull => totalTeamSize >= ScoringSystem.totalMaxTeamSize;

  // Check if team is ready to save (Formation complete + 5 subs)
  bool get isReadyToSave =>
      isFormationComplete && substitutes.length == ScoringSystem.maxSubstitutes;

  // Get budget breakdown
  Map<String, dynamic> get budgetBreakdown {
    return {
      'totalBudget': totalBudget,
      'usedBudget': usedBudget,
      'remainingBudget': remainingBudget,
      'usagePercentage': usedBudgetPercent,
      'budgetStatus': budgetStatus,
      'budgetStatusColor': budgetStatusColor,
      'averagePlayerPoints': averagePlayerPoints,
      'pointsTierDistribution': pointsTierDistribution,
      'startingXISize': startingXISize,
      'substitutesSize': substitutesSize,
      'totalTeamSize': totalTeamSize,
      'isStartingXIFull': isStartingXIFull,
      'isSubstitutesFull': isSubstitutesFull,
      'isTeamFull': isTeamFull,
      'isLeagueMode': true,
      'isReadyToSave': isReadyToSave,
    };
  }

  // Save general fantasy team (without league ID)
  Future<bool> saveGeneralFantasyTeam() async {
    try {
      if (!isReadyToSave) {
        print(
          '[ERROR] TeamController: Cannot save - team incomplete (Formation: $isFormationComplete, Subs: ${substitutes.length})',
        );
        String errorMsg = 'Team incomplete.';
        if (!isFormationComplete) {
          errorMsg = formationValidationMessage;
        } else if (substitutes.length < ScoringSystem.maxSubstitutes) {
          errorMsg = 'You must select 5 substitutes.';
        }
        ToastService.showError(errorMsg);
        return false;
      }

      // Validate team integrity - check if all players are from the same team
      // REMOVED: Mixed teams are now allowed.
      // final currentTeamId = getCurrentTeamId();
      // if (currentTeamId == null && selected.isNotEmpty) { ... }

      final userId = _getCurrentUserId();
      print('[DEBUG] TeamController: Creating team data with userId: $userId');

      final teamData = UserTeam(
        userId: userId, // Get actual user ID from auth service
        leagueId: null, // null for general fantasy team
        teamName: teamName.value,
        formation: selectedFormation.value ?? defaultFormation,
        managerName: selectedManagerName.value,
        selectedPlayers: selected.map((p) => p.id).toList(),
        substitutes: substitutes.map((p) => p.id).toList(),
        captain: captainId.value.isEmpty ? null : captainId.value,
        viceCaptain: viceCaptainId.value.isEmpty ? null : viceCaptainId.value,
        totalTeamValue: usedBudget,
        remainingBudget: remainingBudget,
        lastUpdatedAt: DateTime.now(),
        isComplete: isFormationComplete,
      );

      print('[DEBUG] TeamController: Team data created:');
      print('[DEBUG] TeamController: - userId: ${teamData.userId}');
      print('[DEBUG] TeamController: - teamName: ${teamData.teamName}');
      print(
        '[DEBUG] TeamController: - selectedPlayers: ${teamData.selectedPlayers.length}',
      );

      final teamJson = teamData.toJson();
      print('[DEBUG] TeamController: Team JSON userId: ${teamJson['userId']}');

      final savedTeamData = await _apiService.saveGeneralFantasyTeam(teamJson);
      print('Save result: ${savedTeamData.toString()}');

      if (savedTeamData.isNotEmpty) {
        final savedTeam = UserTeam.fromJson(savedTeamData);
        currentSavedTeam.value = savedTeam;

        // Use proper state transition
        _transitionToCompleteTeam();

        // Clear draft team since we now have a saved team
        // Use addPostFrameCallback to ensure state transition completes first
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await _clearDraftTeamState();
        });

        // Track team save activity
        Get.find<ActivityTrackingService>().trackTeamActivity('save');

        // Log to usage logs for admin panel
        try {
          final usageLogging = Get.find<UsageLoggingService>();
          await usageLogging.logAction(
            'team_save',
            screen: 'team_builder',
            metadata: {
              'teamName': teamData.teamName,
              'formation': teamData.formation,
              'playerCount': teamData.selectedPlayers.length,
              'totalValue': teamData.totalTeamValue,
            },
          );
        } catch (e) {
          print('[WARNING] Failed to log team save to usage logs: $e');
        }
        // The next screen will trigger a refresh which will eventually set this to false
        isTeamDataLoading.value = true;

        // Don't show snackbar here - let the calling screen handle it
        return true;
      } else {
        // Don't show snackbar here - let the calling screen handle it
        return false;
      }
    } catch (e) {
      // Don't show snackbar here - let the calling screen handle it
      print('[ERROR] TeamController: Error saving team: $e');
      rethrow;
    }
  }

  /// Persists XI + bench (including slot order in [selected]) after a sub.
  /// Skips [isTeamDataLoading] / draft-clearing hooks so the preview UI does not flash.
  Future<void> _persistLineupAfterSubstitution() async {
    if (!isReadyToSave) return;
    try {
      final userId = _getCurrentUserId();
      final teamData = UserTeam(
        userId: userId,
        leagueId: null,
        teamName: teamName.value,
        formation: selectedFormation.value ?? defaultFormation,
        managerName: selectedManagerName.value,
        selectedPlayers: selected.map((p) => p.id).toList(),
        substitutes: substitutes.map((p) => p.id).toList(),
        captain: captainId.value.isEmpty ? null : captainId.value,
        viceCaptain: viceCaptainId.value.isEmpty ? null : viceCaptainId.value,
        totalTeamValue: usedBudget,
        remainingBudget: remainingBudget,
        lastUpdatedAt: DateTime.now(),
        isComplete: isFormationComplete,
      );
      final savedTeamData =
          await _apiService.saveGeneralFantasyTeam(teamData.toJson());
      if (savedTeamData.isNotEmpty) {
        currentSavedTeam.value = UserTeam.fromJson(savedTeamData);
      }
    } catch (e) {
      print('[ERROR] TeamController: _persistLineupAfterSubstitution: $e');
      ToastService.showError('Could not save lineup. Please try again.');
    }
  }

  // Load general fantasy team
  Future<bool> loadGeneralFantasyTeam() async {
    try {
      // Set player data loading state
      isPlayerDataLoading.value = true;

      final existingTeamData = await _apiService.getGeneralFantasyTeam();

      if (existingTeamData.isNotEmpty) {
        final existingTeam = UserTeam.fromJson(existingTeamData);
        // Load team data into controller
        teamName.value = existingTeam.teamName;
        selectedFormation.value = existingTeam.formation;

        // Load manager name with fallback
        final authService = Get.find<AuthService>();
        if (existingTeam.managerName.isNotEmpty) {
          selectedManagerName.value = existingTeam.managerName;
        } else {
          selectedManagerName.value = authService.user.value?.displayName ?? '';
        }

        // Clear existing data first to prevent duplicates
        selected.clear();
        substitutes.clear();

        // Batch load all players at once
        final service = Get.find<PremierLeagueService>();
        final allPlayerIds = [
          ...existingTeam.selectedPlayers,
          ...existingTeam.substitutes,
        ];

        final allPlayers = await service.getPlayersByIds(allPlayerIds);

        // Create lookup map for fast access
        final playerMap = {for (var p in allPlayers) p.id: p};

        // Assign selected players
        final selectedPlayers = existingTeam.selectedPlayers
            .map((id) => playerMap[id])
            .where((p) => p != null)
            .cast<PremierLeaguePlayer>()
            .toList();
        selected.assignAll(selectedPlayers);

        // Assign substitute players
        final substitutePlayers = existingTeam.substitutes
            .map((id) => playerMap[id])
            .where((p) => p != null)
            .cast<PremierLeaguePlayer>()
            .toList();
        substitutes.assignAll(substitutePlayers);

        // Assign captain and vice-captain
        captainId.value = existingTeam.captain ?? '';
        viceCaptainId.value = existingTeam.viceCaptain ?? '';

        // Set current saved team
        currentSavedTeam.value = existingTeam;

        // Use proper state transition based on team completion status
        if (existingTeam.isComplete) {
          _transitionToCompleteTeam();
        } else {
          _transitionToDraftMode();
        }

        // Clear player data loading state
        isPlayerDataLoading.value = false;
        return true;
      } else {
        currentSavedTeam.value = null;
        _transitionToNoTeamState();
        // Clear player data loading state
        isPlayerDataLoading.value = false;
        return false;
      }
    } catch (e) {
      print('Error loading general fantasy team: $e');
      // Clear player data loading state on error
      isPlayerDataLoading.value = false;
      return false;
    }
  }

  // Delete general fantasy team
  Future<bool> deleteGeneralFantasyTeam() async {
    // Set loading state at the start
    isLoading.value = true;

    try {
      if (currentSavedTeam.value == null) {
        ToastService.showWarning('No general fantasy team to delete.');
        return false;
      }

      // Calculate total budget used before deletion
      final totalBudgetUsed = usedBudget;
      final playerCount = selected.length + substitutes.length;

      if (playerCount > 0) {
        print(
          'TeamController: Deleting team with $playerCount players (${selected.length} starting XI + ${substitutes.length} substitutes)',
        );
        print('TeamController: Total budget used: $totalBudgetUsed points');
      }

      await _apiService.deleteGeneralFantasyTeam();

      // Always clear the team data after deletion attempt
      currentSavedTeam.value = null;
      _transitionToNoTeamState();
      forceClearAllTeamData(); // Force clear regardless of view mode

      // Clear any existing draft team (no need to reset to draft state)
      await _clearDraftTeamState();

      print(
        '[SUCCESS] TeamController: General fantasy team deleted successfully',
      );
      return true;
    } catch (e) {
      print(
        '[ERROR] TeamController: Failed to delete general fantasy team: $e',
      );
      ToastService.showError('Failed to delete team. Please try again.');
      return false;
    } finally {
      // Always clear loading state
      isLoading.value = false;
    }
  }

  // Toggle view mode (for testing purposes - in real app this would be controlled by drafting windows)
  void toggleViewMode() {
    isViewMode.value = !isViewMode.value;
    ToastService.showInfo(
      isViewMode.value
          ? 'Team is now in view-only mode'
          : 'Team is now in edit mode',
    );
  }

  // Get budget display (50-point system)
  String get remainingBudgetDisplay {
    return '${remainingBudget} points';
  }

  // Get used budget display (50-point system)
  String get usedBudgetDisplay {
    return '${usedBudget} points';
  }

  /// Syncs cached/restored players in the controller with fresh rich data
  void syncPlayersWithLatestData(List<PremierLeaguePlayer> latestPlayers) {
    if (latestPlayers.isEmpty) return;

    final playerMap = {for (var p in latestPlayers) p.id: p};

    // Sync selected
    bool selectedChanged = false;
    final syncedSelected = selected.map((player) {
      if (playerMap.containsKey(player.id)) {
        final freshPlayer = playerMap[player.id]!;
        if (freshPlayer.teamShortName != player.teamShortName ||
            freshPlayer.name != player.name) {
          selectedChanged = true;
        }
        return freshPlayer;
      }
      return player;
    }).toList();
    if (selectedChanged) selected.assignAll(syncedSelected);

    // Sync substitutes
    bool subsChanged = false;
    final syncedSubs = substitutes.map((player) {
      if (playerMap.containsKey(player.id)) {
        final freshPlayer = playerMap[player.id]!;
        if (freshPlayer.teamShortName != player.teamShortName ||
            freshPlayer.name != player.name) {
          subsChanged = true;
        }
        return freshPlayer;
      }
      return player;
    }).toList();
    if (subsChanged) substitutes.assignAll(syncedSubs);
  }

  void _persistToStorage() {
    final data = {
      'selected': selected.map((p) => p.toJson()).toList(),
      'substitutes': substitutes.map((p) => p.toJson()).toList(),
      'captainId': captainId.value,
      'viceCaptainId': viceCaptainId.value,
    };
    _box.write(_storageKey, jsonEncode(data));
  }

  void _restoreFromStorage() {
    final raw = _box.read(_storageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> data =
            jsonDecode(raw) as Map<String, dynamic>;

        // Restore selected players
        if (data['selected'] != null) {
          final List<dynamic> selectedList = data['selected'] as List<dynamic>;
          final players = selectedList
              .map(
                (e) => PremierLeaguePlayer.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
          selected.assignAll(players);
        }

        // Restore substitutes
        if (data['substitutes'] != null) {
          final List<dynamic> substitutesList =
              data['substitutes'] as List<dynamic>;
          final subPlayers = substitutesList
              .map(
                (e) => PremierLeaguePlayer.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList();
          substitutes.assignAll(subPlayers);
        }

        // Restore captain and vice-captain
        captainId.value = data['captainId'] as String? ?? '';
        viceCaptainId.value = data['viceCaptainId'] as String? ?? '';

        // Sanitize restored data
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _validateAndSanitizeTeamState();
        });
      } catch (_) {
        // ignore corrupted cache
      }
    }
  }

  void _persistFormationToStorage() {
    if (selectedFormation.value != null) {
      final formation = selectedFormation.value!;
      _box.write(_formationStorageKey, jsonEncode(formation.toJson()));
    }
  }

  void _restoreFormationFromStorage() {
    final raw = _box.read(_formationStorageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> data =
            jsonDecode(raw) as Map<String, dynamic>;
        final formation = Formation.fromJson(data);

        // Validate formation integrity
        int totalPositions = 0;
        formation.positions.forEach((_, count) => totalPositions += count);

        if (totalPositions == 11) {
          selectedFormation.value = formation;
          print(
            '[SUCCESS] TeamController: Restored formation ${formation.name}',
          );
        } else {
          print(
            '[WARNING] TeamController: Restored formation invalid (total $totalPositions), using default.',
          );
          selectedFormation.value = null;
        }
      } catch (e) {
        print('[ERROR] TeamController: Error restoring formation: $e');
        selectedFormation.value = null;
      }
    }
  }

  // Coach storage methods removed

  void _persistTeamNameToStorage() {
    _box.write(_teamNameStorageKey, teamName.value);
  }

  void _restoreTeamNameFromStorage() {
    final savedName = _box.read(_teamNameStorageKey);
    if (savedName is String && savedName.isNotEmpty) {
      teamName.value = savedName;
    }
  }

  /// Clear all team data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] TeamController: Clearing all team data...');

      // Clear all reactive variables
      selected.clear();
      substitutes.clear();
      selectedFormation.value = null;
      selectedManagerName.value = '';
      teamName.value = 'My Team';
      isViewMode.value = false;
      currentSavedTeam.value = null;

      hasTeam.value = false;
      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      draftTeamInfo.value = null;
      selectedTeamId.value = null;

      // Clear user-specific local storage
      if (_storageKey.isNotEmpty) {
        _box.remove(_storageKey);
        _box.remove(_formationStorageKey);
        _box.remove(_teamNameStorageKey);
      }

      // Reset initialization flag to allow re-initialization for next user
      _isInitialized = false;

      // Also clear any old global storage keys to prevent data leakage
      _clearOldGlobalStorageKeys();

      print('[SUCCESS] TeamController: All team data cleared');
    } catch (e) {
      print('[ERROR] TeamController: Error clearing data: $e');
    }
  }

  /// Clear old global storage keys to prevent data leakage between users
  void _clearOldGlobalStorageKeys() {
    try {
      print('[INFO] TeamController: Clearing old global storage keys...');

      // Clear old global keys that don't have user ID
      _box.remove('fantasy_team_selected_players_v3');
      _box.remove('fantasy_team_formation_v2');
      _box.remove('fantasy_team_coach_v1');
      _box.remove('fantasy_team_name_v1');

      // Clear any other potential global keys
      _box.remove('fantasy_team_selected_players_v2');
      _box.remove('fantasy_team_selected_players_v1');
      _box.remove('fantasy_team_formation_v1');

      print('[SUCCESS] TeamController: Old global storage keys cleared');
    } catch (e) {
      print('[ERROR] TeamController: Error clearing old global keys: $e');
    }
  }

  /// Reinitialize controller for new user (called when user logs in)
  Future<void> reinitializeForNewUser() async {
    try {
      print('🔄 TeamController: Reinitializing for new user...');

      // Clear current state
      clearAllData();

      // Reinitialize user-specific keys
      _initializeUserSpecificKeys();

      _restoreFromStorage();
      _restoreFormationFromStorage();
      _restoreTeamNameFromStorage();

      // Initialize team state for new user
      await initializeTeamState();

      print('[SUCCESS] TeamController: Reinitialized for new user');
    } catch (e) {
      print('[ERROR] TeamController: Error reinitializing for new user: $e');
    }
  }

  // Get current user ID from AuthService
  String _getCurrentUserId() {
    try {
      print('[DEBUG] TeamController: Attempting to get current user ID...');
      final authService = Get.find<AuthService>();
      print('[DEBUG] TeamController: AuthService found: true');

      final currentUser = authService.currentUser;
      print(
        '[DEBUG] TeamController: Current user: ${currentUser?.email ?? 'null'}',
      );
      print('[DEBUG] TeamController: User UID: ${currentUser?.uid ?? 'null'}');
      // print('[DEBUG] TeamController: Is signed in: ${authService.isSignedIn}');

      if (currentUser != null) {
        final userId = currentUser.uid;
        print('[SUCCESS] TeamController: Using authenticated user ID: $userId');
        return userId;
      } else {
        print(
          '[WARNING] TeamController: No authenticated user found, returning empty string',
        );
        return ''; // Return empty string instead of fallback to avoid permission errors
      }
    } catch (e) {
      print('[ERROR] TeamController: Error getting user ID: $e');
      return ''; // Return empty string on error
    }
  }

  // ==================== DRAFT TEAM FUNCTIONALITY ====================

  /// Initialize draft team from saved data
  /// Initialize draft team from saved data
  Future<void> initializeDraftTeam() async {
    try {
      isTeamDataLoading.value = true;
      // Use DraftTeamService to load (it now handles Firestore and Local)
      final draftTeam = await DraftTeamService.loadDraftTeam();

      if (draftTeam != null) {
        // Restore using standardized helper
        await _restoreDraftTeamState(draftTeam);

        print(
          '[SUCCESS] Draft team initialized (Firestore/Local): ${draftTeam.teamName}',
        );
      } else {
        // No draft team found
        if (!(hasTeam.value && isViewMode.value)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _transitionToNoTeamState();
          });
          print(
            '[INFO] No draft team found and no complete team - transitioning to no team state',
          );
        }
      }
    } catch (e) {
      print('[ERROR] Error initializing draft team: $e');
      if (!(hasTeam.value && isViewMode.value)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _transitionToNoTeamState();
        });
      }
    } finally {
      isTeamDataLoading.value = false;
    }
  }

  /// Auto-save current team state as draft
  /// Auto-save current team state as draft
  Future<void> autoSaveDraftTeam() async {
    try {
      final draftTeam = DraftTeam(
        teamId: selectedTeamId.value,
        teamName: teamName.value,
        selectedPlayerIds: selected.map((p) => p.id).toList(),
        substitutePlayerIds: substitutes.map((p) => p.id).toList(),
        formation: selectedFormation.value,
        managerName: selectedManagerName.value,
        totalTeamValue: usedBudget,
        remainingBudget: remainingBudget,
        lastSavedAt: DateTime.now(),
        isComplete: _isTeamComplete(),
      );

      // Save to Firestore and Local Storage (DraftTeamService handles both)
      await DraftTeamService.saveDraftTeam(draftTeam);

      currentDraftTeam.value = draftTeam;
      hasDraftTeam.value = true;

      // Update reactive draft team info immediately with accurate player count
      draftTeamInfo.value = {
        'teamId': draftTeam.teamId,
        'teamName': draftTeam.teamName,
        'playerCount':
            draftTeam.selectedPlayerIds.length, // Accurate starting XI count
        'hasFormation': draftTeam.formation != null,
        'hasManager': draftTeam.hasManager,
        'totalPlayers':
            draftTeam.selectedPlayerIds.length +
            draftTeam.substitutePlayerIds.length,
        'isComplete': draftTeam.isComplete,
      };

      print(
        '[SUCCESS] Draft team auto-saved (Firestore + Local): ${draftTeam.teamName} (${draftTeam.selectedPlayerIds.length}/11 players)',
      );
    } catch (e) {
      print('[ERROR] Error auto-saving draft team: $e');
    }
  }

  /// Set the team being drafted from
  void setSelectedTeam(String teamId) {
    selectedTeamId.value = teamId;
    print('[SUCCESS] Selected team for drafting: $teamId');
  }

  /// Check if user is switching to a different team and clear state if needed
  Future<bool> handleTeamChange(String newTeamId) async {
    final currentTeamId = selectedTeamId.value;

    // If no current team or same team, no change needed
    if (currentTeamId == null || currentTeamId == newTeamId) {
      return false;
    }

    // User is switching teams - clear all previous state

    print(
      '[REFRESHING] TeamController: User switching from team $currentTeamId to $newTeamId',
    );

    try {
      // Clear draft team from Firebase and local storage
      await clearDraftTeam();

      // Clear all team data
      clearTeamForNewSelection();

      // Set new team
      setSelectedTeam(newTeamId);

      print(
        '[SUCCESS] TeamController: Successfully cleared previous team state and set new team',
      );

      return true;
    } catch (e) {
      print('[ERROR] TeamController: Error handling team change: $e');
      return false;
    }
  }

  /// Restore team state from draft team
  /// Restore team state from draft team object
  Future<void> _restoreFromDraftTeam(DraftTeam draftTeam) async {
    try {
      // Restore basic info immediately (triggers reactive updates)
      teamName.value = draftTeam.teamName;
      selectedTeamId.value = draftTeam.teamId;

      // Restore formation
      if (draftTeam.formation != null) {
        selectedFormation.value = draftTeam.formation;
      }

      // Restore manager name
      if (draftTeam.managerName != null) {
        selectedManagerName.value = draftTeam.managerName!;
      }

      // Restore players (this is async and properly awaited)
      await _restorePlayersFromDraft(draftTeam);

      print('[SUCCESS] Team state restored from draft');
    } catch (e) {
      print('[ERROR] Error restoring from draft team: $e');
    }
  }

  /// Create a placeholder player for failed loads
  PremierLeaguePlayer _createPlaceholderPlayer(String id) {
    return PremierLeaguePlayer(
      id: id,
      name: 'Unknown Player',
      teamId: '',
      teamShortName: 'UNK',
      position: 'MID', // Default to MID to avoid layout issues
      age: 0,
      nationality: '',
      price: 0,
      photoUrl: '',
      teamName: 'Unknown',
      imageUrl: '',
      points: 0,
      stats: {},
    );
  }

  /// Restore players from draft team using batch loading from Firestore
  Future<void> _restorePlayersFromDraft(DraftTeam draftTeam) async {
    try {
      if (!Get.isRegistered<DirectFirestoreService>()) {
        Get.put(DirectFirestoreService());
      }
      final firestoreService = Get.find<DirectFirestoreService>();

      final allPlayerIds = [
        ...draftTeam.selectedPlayerIds,
        ...draftTeam.substitutePlayerIds,
      ];

      if (allPlayerIds.isEmpty) return;

      // Batch load all players from Firestore directly (no backend API hit)
      final playersData = await firestoreService.getPlayers(allPlayerIds);

      final playerMap = {
        for (var p in playersData)
          p['id'] as String: PremierLeaguePlayer.fromJson(p),
      };

      // Map back to selected/substitutes using the original draft ordering
      final selectedPlayers = draftTeam.selectedPlayerIds
          .map((id) => playerMap[id] ?? _createPlaceholderPlayer(id))
          .toList();

      final substitutePlayers = draftTeam.substitutePlayerIds
          .map((id) => playerMap[id] ?? _createPlaceholderPlayer(id))
          .toList();

      // Assign all players at once (triggers listener immediately)
      selected.assignAll(selectedPlayers);
      substitutes.assignAll(substitutePlayers);

      print(
        '[SUCCESS] Players restored from Firestore: ${selectedPlayers.length} selected, ${substitutePlayers.length} substitutes',
      );
    } catch (e) {
      print('[ERROR] Error restoring players from draft: $e');
    }
  }

  /// Check if current team is complete
  bool _isTeamComplete() {
    return selected.length == 11 &&
        selectedFormation.value != null &&
        selectedManagerName.value.isNotEmpty &&
        remainingBudget >= 0;
  }

  /// Complete draft team and save as final team
  Future<bool> completeDraftTeam() async {
    try {
      if (!_isTeamComplete()) {
        ToastService.showWarning(
          'Please complete your team before finishing the draft.',
        );
        return false;
      }

      // Save as final team
      final success = await saveGeneralFantasyTeam();

      if (success) {
        // Clear draft team
        await DraftTeamService.clearDraftTeam();
        currentDraftTeam.value = null;
        hasDraftTeam.value = false;
        selectedTeamId.value = null;

        ToastService.showSuccess(
          'Your fantasy team has been saved successfully!',
        );

        return true;
      } else {
        ToastService.showError('Failed to save team. Please try again.');
        return false;
      }
    } catch (e) {
      print('[ERROR] Error completing draft team: $e');
      ToastService.showError('Failed to complete team. Please try again.');
      return false;
    }
  }

  /// Clear draft team
  /// Clear draft team
  Future<void> clearDraftTeam() async {
    try {
      // Clear from Firebase and local storage
      await DraftTeamService.clearDraftTeam();

      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      selectedTeamId.value = null;
      draftTeamInfo.value = null; // Clear reactive draft team info

      // Clear current team state (this will handle the refund)
      await clearAllTeamData();

      print('[SUCCESS] Draft team cleared from Firestore and local storage');
    } catch (e) {
      print('[ERROR] Error clearing draft team: $e');
    }
  }

  // Request deduplication for draft team info
  bool _isDraftTeamInfoLoading = false;
  Future<Map<String, dynamic>?>? _pendingDraftTeamInfoRequest;

  /// Get draft team status info with deduplication
  Future<Map<String, dynamic>?> getDraftTeamInfo() async {
    // If already loading, return the pending request
    if (_isDraftTeamInfoLoading && _pendingDraftTeamInfoRequest != null) {
      return await _pendingDraftTeamInfoRequest!;
    }

    // If not loading, start new request
    _isDraftTeamInfoLoading = true;
    _pendingDraftTeamInfoRequest = DraftTeamService.getDraftTeamInfo();

    try {
      final result = await _pendingDraftTeamInfoRequest!;
      return result;
    } finally {
      _isDraftTeamInfoLoading = false;
      _pendingDraftTeamInfoRequest = null;
    }
  }

  /// Update reactive draft team info with deduplication
  Future<void> _updateDraftTeamInfo() async {
    try {
      final info = await getDraftTeamInfo(); // Use deduplicated method
      draftTeamInfo.value = info;

      // Only validate state consistency if not transitioning
      if (!_isTransitioning) {
        _validateTeamState();
      }
    } catch (e) {
      print('[ERROR] Error updating draft team info: $e');
      draftTeamInfo.value = null;
    }
  }

  /// Safely update draft team info without validation (for use during transitions)
  Future<void> _updateDraftTeamInfoSilently() async {
    try {
      final info = await getDraftTeamInfo(); // Use deduplicated method
      draftTeamInfo.value = info;
      print('[DEBUG] Draft team info updated silently');
    } catch (e) {
      print('[ERROR] Error updating draft team info silently: $e');
      draftTeamInfo.value = null;
    }
  }

  /// Validate team state consistency
  void _validateTeamState() {
    // Skip validation during state transitions to prevent flickering
    if (_isTransitioning) {
      print('[DEBUG] Skipping state validation during transition');
      return;
    }

    // Checking for sanitization here causes build errors if triggered during build.
    // Sanitization is now handled explicitly during data loading.

    // If hasTeam is true, isViewMode should be true
    if (hasTeam.value && !isViewMode.value) {
      print('[WARNING] State inconsistency: hasTeam=true but isViewMode=false');
      isViewMode.value = true;
    }

    // If hasDraftTeam is true, should have valid draft info
    if (hasDraftTeam.value && draftTeamInfo.value == null) {
      print(
        '[WARNING] State inconsistency: hasDraftTeam=true but draftTeamInfo=null',
      );
      // Try to reload draft team info
      _updateDraftTeamInfo();
    }

    // If team is complete, should not have draft team
    if (hasTeam.value && isViewMode.value && hasDraftTeam.value) {
      print(
        '[WARNING] State inconsistency: Complete team but still has draft team',
      );
      hasDraftTeam.value = false;
      draftTeamInfo.value = null;
    }
  }

  /// Sanitize team state to remove duplicates and fix overfilled teams
  void _validateAndSanitizeTeamState() {
    bool stateChanged = false;

    // 1. Remove duplicates from Selected (Starting XI)
    final uniqueSelected = <String>{};
    final sanitizedSelected = <PremierLeaguePlayer>[];
    for (final player in selected) {
      if (!uniqueSelected.contains(player.id)) {
        uniqueSelected.add(player.id);
        sanitizedSelected.add(player);
      } else {
        stateChanged = true;
        print(
          '[SANITIZATION] Removed duplicate player ${player.name} from Starting XI',
        );
      }
    }

    // 2. Remove duplicates from Substitutes
    final uniqueSubs = <String>{};
    final sanitizedSubs = <PremierLeaguePlayer>[];
    for (final player in substitutes) {
      // Check if already in subs OR in Starting XI
      if (!uniqueSubs.contains(player.id) &&
          !uniqueSelected.contains(player.id)) {
        uniqueSubs.add(player.id);
        sanitizedSubs.add(player);
      } else {
        stateChanged = true;
        print(
          '[SANITIZATION] Removed duplicate/overlapping player ${player.name} from Substitutes',
        );
      }
    }

    // 3. Enforce Max Team Size (Starting XI = 11)
    if (sanitizedSelected.length > ScoringSystem.maxTeamSize) {
      print(
        '[SANITIZATION] Starting XI has ${sanitizedSelected.length} players. Trimming to ${ScoringSystem.maxTeamSize}.',
      );
      // Move extras to substitutes if there's room, otherwise drop
      final extras = sanitizedSelected.sublist(ScoringSystem.maxTeamSize);
      sanitizedSelected.removeRange(
        ScoringSystem.maxTeamSize,
        sanitizedSelected.length,
      );

      for (final extra in extras) {
        if (sanitizedSubs.length < ScoringSystem.maxSubstitutes) {
          sanitizedSubs.add(extra);
          print(
            '[SANITIZATION] Moved extra player ${extra.name} to Substitutes',
          );
        } else {
          print(
            '[SANITIZATION] Dropped extra player ${extra.name} (Substitutes full)',
          );
        }
      }
      stateChanged = true;
    }

    // 4. Enforce Max Substitutes (Limit = 5)
    if (sanitizedSubs.length > ScoringSystem.maxSubstitutes) {
      print(
        '[SANITIZATION] Substitutes has ${sanitizedSubs.length} players. Trimming to ${ScoringSystem.maxSubstitutes}.',
      );
      sanitizedSubs.removeRange(
        ScoringSystem.maxSubstitutes,
        sanitizedSubs.length,
      );
      stateChanged = true;
    }

    // Apply changes if needed
    if (stateChanged) {
      print('[SANITIZATION] Applying sanitized team state...');
      selected.assignAll(sanitizedSelected);
      substitutes.assignAll(sanitizedSubs);
      _persistToStorage(); // Save clean state
      ToastService.showInfo('Team data sanitized: duplicates/extras removed.');
    }
  }

  /// Force refresh all team states (for pull-to-refresh)
  Future<void> forceRefresh() async {
    print('[DEBUG] TeamController: Force refreshing all team states');
    _isInitialized = false; // Allow re-initialization
    await initializeTeamState();
  }

  /// Ensure state consistency during initialization
  Future<void> ensureStateConsistency() async {
    try {
      // Set transition flag during initialization
      _isTransitioning = true;

      // Use Firebase-based initialization (same as initializeTeamState)
      await initializeTeamState();

      // Clear transition flag and validate state
      _isTransitioning = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _validateTeamState();
      });

      print('[SUCCESS] Team state consistency ensured');
    } catch (e) {
      print('[ERROR] Error ensuring state consistency: $e');
      _isTransitioning = false;
    }
  }

  /// Transition to complete team state
  void _transitionToCompleteTeam() {
    _isTransitioning = true;
    print('[DEBUG] Starting transition to complete team state');

    hasTeam.value = true;
    isViewMode.value = true;
    hasDraftTeam.value = false;
    draftTeamInfo.value = null;

    // Clear draft team state immediately to prevent validation from restoring it
    _clearDraftTeamStateImmediately();

    // Defer validation to next frame to ensure all state changes are complete
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isTransitioning = false;
      _validateTeamState();
    });

    print('[INFO] Transitioned to complete team state');
  }

  /// Transition to draft mode
  void _transitionToDraftMode() {
    _isTransitioning = true;
    print('[DEBUG] Starting transition to draft mode');

    hasTeam.value = false;
    isViewMode.value = false;
    hasDraftTeam.value = true;
    // Keep draftTeamInfo.value

    // Defer validation to next frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isTransitioning = false;
      _validateTeamState();
    });

    print('[INFO] Transitioned to draft mode');
  }

  /// Transition to no team state
  void _transitionToNoTeamState() {
    _isTransitioning = true;
    print('[DEBUG] Starting transition to no team state');

    isTeamDataLoading.value = false; // Loading complete (no team found)
    hasTeam.value = false;
    isViewMode.value = false;
    hasDraftTeam.value = false;
    draftTeamInfo.value = null;

    // Clear any phantom players loaded from local storage
    selected.clear();
    substitutes.clear();
    selectedFormation.value = null;
    selectedManagerName.value = '';
    teamName.value = 'My Team';

    // Defer validation to next frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isTransitioning = false;
      _validateTeamState();
    });

    print('[INFO] Transitioned to no team state (cleared local data)');
  }

  /// Check if user has incomplete draft
  bool get hasIncompleteDraft {
    return hasDraftTeam.value &&
        currentDraftTeam.value != null &&
        !currentDraftTeam.value!.isComplete;
  }

  /// Get draft completion percentage
  double get draftCompletionPercentage {
    if (currentDraftTeam.value == null) return 0.0;
    return currentDraftTeam.value!.completionPercentage;
  }

  /// Get draft status message
  String get draftStatusMessage {
    if (currentDraftTeam.value == null) return 'No Draft';
    return currentDraftTeam.value!.statusMessage;
  }

  // ==================== FIREBASE DIRECT METHODS ====================

  /// Load team from Firebase document snapshot
  Future<void> _loadTeamFromFirebaseDoc(DocumentSnapshot snapshot) async {
    try {
      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) return;

      print('[INFO] TeamController: Loading team from Firebase document...');

      // Convert Firestore data to UserTeam model
      final userTeam = UserTeam.fromJson(data);
      currentSavedTeam.value = userTeam;

      // Load team data into controller
      teamName.value = userTeam.teamName;
      selectedFormation.value = userTeam.formation;
      selectedManagerName.value = userTeam.managerName;

      // Load players
      final service = Get.find<PremierLeagueService>();
      final allPlayerIds = [
        ...userTeam.selectedPlayers,
        ...userTeam.substitutes,
      ];

      final allPlayers = await service.getPlayersByIds(allPlayerIds);
      final playerMap = {for (var p in allPlayers) p.id: p};

      // Assign selected players
      final selectedPlayers = userTeam.selectedPlayers
          .map((id) => playerMap[id])
          .where((p) => p != null)
          .cast<PremierLeaguePlayer>()
          .toList();
      selected.assignAll(selectedPlayers);

      // Assign substitute players
      final substitutePlayers = userTeam.substitutes
          .map((id) => playerMap[id])
          .where((p) => p != null)
          .cast<PremierLeaguePlayer>()
          .toList();
      substitutes.assignAll(substitutePlayers);

      // Transition to complete team state
      if (userTeam.isComplete) {
        _transitionToCompleteTeam();
      }

      // Sanitize loaded data
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _validateAndSanitizeTeamState();
      });

      print('[SUCCESS] TeamController: Team loaded from Firebase');
    } catch (e) {
      print('[ERROR] TeamController: Error loading team from Firebase doc: $e');
    } finally {
      isTeamDataLoading.value = false; // Loading complete
    }
  }

  /// Standardized draft team restoration helper
  /// Standardized draft team restoration helper
  Future<void> _restoreDraftTeamState(DraftTeam draftTeam) async {
    currentDraftTeam.value = draftTeam;
    _transitionToDraftMode();
    selectedTeamId.value = draftTeam.teamId;

    // Restore team state from draft objects (awaited)
    await _restoreFromDraftTeam(draftTeam);

    // Update reactive draft team info silently
    _updateDraftTeamInfoSilently();

    // Sanitize restored draft data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _validateAndSanitizeTeamState();
    });
  }

  /// Load draft team from Firebase document snapshot
  Future<void> _loadDraftTeamFromFirebaseDoc(DocumentSnapshot snapshot) async {
    try {
      final data = snapshot.data() as Map<String, dynamic>?;
      if (data == null) return;

      print(
        '[INFO] TeamController: Loading draft team from Firebase document...',
      );

      // Convert Firestore data to DraftTeam model
      final draftTeam = DraftTeam.fromJson(data);

      // Restore using standardized helper
      await _restoreDraftTeamState(draftTeam);

      print('[SUCCESS] TeamController: Draft team loaded from Firebase');
    } catch (e) {
      print(
        '[ERROR] TeamController: Error loading draft team from Firebase doc: $e',
      );
    } finally {
      isTeamDataLoading.value = false; // Loading complete
    }
  }

  /// Check for draft team after saved team is deleted
  Future<void> _checkDraftTeamAfterTeamDeleted(String userId) async {
    try {
      final draftDoc = await _firestore
          .collection(FirestoreCollections.draftTeams)
          .doc(userId)
          .get();

      if (draftDoc.exists) {
        await _loadDraftTeamFromFirebaseDoc(draftDoc);
      } else {
        _transitionToNoTeamState();
      }
    } catch (e) {
      print(
        '[ERROR] TeamController: Error checking draft after team deleted: $e',
      );
      _transitionToNoTeamState();
    }
  }

  /// Clear draft team state immediately (synchronous, for use during transitions)
  void _clearDraftTeamStateImmediately() {
    try {
      print('[DEBUG] Immediately clearing draft team state');

      // Clear reactive state immediately
      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      selectedTeamId.value = null;
      draftTeamInfo.value = null;

      // Clear from local storage and Firestore (via Service)
      DraftTeamService.clearDraftTeam();

      print('[SUCCESS] Draft team state cleared immediately');
    } catch (e) {
      print('[ERROR] Error immediately clearing draft team state: $e');
    }
  }

  /// Clear draft team state when team is saved (public method)
  Future<void> clearDraftTeamState() async {
    await _clearDraftTeamState();
  }

  /// Clear draft team state when team is saved (private implementation)
  Future<void> _clearDraftTeamState() async {
    try {
      print('[DEBUG] Starting draft team state clearing');

      // Set transition flag to prevent validation during clearing
      _isTransitioning = true;

      // Clear from Firebase and Local Storage (DraftTeamService handles both)
      await DraftTeamService.clearDraftTeam();

      // Clear reactive state
      currentDraftTeam.value = null;
      hasDraftTeam.value = false;
      selectedTeamId.value = null;
      draftTeamInfo.value = null;

      print('[SUCCESS] Draft team state cleared after team save');
    } catch (e) {
      print('[ERROR] Error clearing draft team state: $e');
    } finally {
      // Clear transition flag and validate state
      _isTransitioning = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _validateTeamState();
      });
    }
  }
}
