import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/admin/awards_admin_service.dart';
import '../../services/admin/admin_api_service.dart';
import '../../models/admin/award_model.dart';
import '../../services/toast_service.dart';
import '../../constants/firestore_collections.dart';

/// Controller for award management
class AwardsManagementController extends GetxController {
  final AwardsAdminService _service = Get.find<AwardsAdminService>();
  final AdminApiService _apiService = AdminApiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final RxList<AwardModel> awards = <AwardModel>[].obs;
  final RxBool isLoading = false.obs;
  String? selectedCategory; // 'weekly' or 'season'

  // Winners data
  final RxList<Map<String, dynamic>> weeklyWinners =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> seasonalWinners =
      <Map<String, dynamic>>[].obs;
  final RxList<int> availableGameweeks = <int>[].obs;
  final RxInt selectedGameweek = 0.obs;
  final RxBool isLoadingWinners = false.obs;
  final RxBool isTriggeringWinner = false.obs;
  final RxString winnersType = 'weekly'.obs; // 'weekly' or 'season'
  final RxBool isSeasonComplete = false.obs;
  final RxBool isWinnerFinalized = false.obs;
  final RxInt currentGameweek = 1.obs;
  final RxInt totalGameweeks = 38.obs; // Premier League has 38 gameweeks

  // Prediction winners data
  final RxList<Map<String, dynamic>> predictionWinners =
      <Map<String, dynamic>>[].obs;
  final RxBool isLoadingPredictionWinner = false.obs;
  final RxBool isTriggeringPredictionWinner = false.obs;
  // Admin inputs the actual PL champion when finalizing prediction winner
  final RxString actualChampionTeamId = ''.obs;
  final RxString actualChampionTeamName = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadAwards();
    loadAvailableGameweeks();
    _checkSeasonStatus();
  }

  /// Check if season is complete by comparing current gameweek with total gameweeks
  Future<void> _checkSeasonStatus() async {
    try {
      final systemConfigDoc = await _firestore
          .collection(FirestoreCollections.systemConfig)
          .doc('gameweekConfig')
          .get();

      if (systemConfigDoc.exists) {
        final data = systemConfigDoc.data();
        currentGameweek.value = data?['currentGameweek'] ?? 1;
        totalGameweeks.value = data?['totalGameweeks'] ?? 38;
      }

      // If we've reached the last gameweek or past it, mark as complete
      isSeasonComplete.value = currentGameweek.value >= totalGameweeks.value;
    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error checking season status: $e',
      );
      isSeasonComplete.value = false;
    }
  }

  Future<void> loadAwards({String? category}) async {
    try {
      isLoading.value = true;
      selectedCategory = category;
      final awardsList = await _service.getAwards(category: category);
      // Sort awards: Season first, then Weekly; within each category, sort by position (1st, 2nd, 3rd)
      // This overrides the backend's displayOrder sorting
      awardsList.sort((a, b) {
        // Step 1: Sort by category - Season (0) comes before Weekly (1)
        final aCatOrder = _getCategoryOrder(a.category);
        final bCatOrder = _getCategoryOrder(b.category);
        if (aCatOrder != bCatOrder) {
          return aCatOrder.compareTo(
            bCatOrder,
          ); // 0.compareTo(1) = -1, so Season first
        }

        // Step 2: Sort by position - 1st comes before 2nd, 2nd before 3rd
        final aPos = a.position ?? 999; // Null positions go last
        final bPos = b.position ?? 999;
        return aPos.compareTo(bPos); // 1.compareTo(2) = -1, so 1st before 2nd
      });

      awards.value = awardsList;
    } catch (e) {
      print('Error loading awards: $e');
      ToastService.showError('Failed to load awards');
    } finally {
      isLoading.value = false;
    }
  }

  /// Helper method to get category order (season = 0 comes first, weekly = 1 comes second)
  int _getCategoryOrder(String category) {
    final categoryLower = category.toLowerCase().trim();
    if (categoryLower == 'season') {
      return 0; // Season comes first
    } else if (categoryLower == 'prediction') {
      return 1; // Prediction comes second
    } else if (categoryLower == 'weekly') {
      return 2; // Weekly comes third
    } else {
      return 3; // Unknown categories go last
    }
  }

  Future<void> createAward(AwardModel award) async {
    try {
      final createdAward = await _service.createAward(award);

      // Add to local list immediately if it matches the current filter
      if (selectedCategory == null ||
          createdAward.category == selectedCategory) {
        awards.add(createdAward);
        // Sort by category and position
        awards.sort((a, b) {
          final aCategoryOrder = _getCategoryOrder(a.category);
          final bCategoryOrder = _getCategoryOrder(b.category);
          if (aCategoryOrder != bCategoryOrder) {
            return aCategoryOrder.compareTo(bCategoryOrder);
          }
          final aPosition = a.position ?? 999;
          final bPosition = b.position ?? 999;
          return aPosition.compareTo(bPosition);
        });
      }

      ToastService.showSuccess('Award created successfully');

      // Silently refresh in background to ensure consistency
      _silentRefresh();
    } catch (e) {
      ToastService.showError('Failed to create award');
      rethrow;
    }
  }

  Future<void> updateAward(String awardId, AwardModel award) async {
    try {
      print('[INFO] AwardsManagementController: Updating award $awardId');
      final updatedAward = await _service.updateAward(awardId, award);
      print(
        '[SUCCESS] AwardsManagementController: Award updated: ${updatedAward.id}',
      );

      // Update local list immediately
      final index = awards.indexWhere((a) => a.id == awardId);
      if (index != -1) {
        // If award matches current filter, update it
        if (selectedCategory == null ||
            updatedAward.category == selectedCategory) {
          awards[index] = updatedAward;
          // Re-sort by category and position
          awards.sort((a, b) {
            final aCategoryOrder = _getCategoryOrder(a.category);
            final bCategoryOrder = _getCategoryOrder(b.category);
            if (aCategoryOrder != bCategoryOrder) {
              return aCategoryOrder.compareTo(bCategoryOrder);
            }
            final aPosition = a.position ?? 999;
            final bPosition = b.position ?? 999;
            return aPosition.compareTo(bPosition);
          });
        } else {
          // If category changed and doesn't match filter, remove it
          awards.removeAt(index);
        }
      }

      ToastService.showSuccess('Award updated successfully');

      // Silently refresh in background to ensure consistency
      _silentRefresh();
    } catch (e) {
      print('[ERROR] AwardsManagementController: Failed to update award: $e');
      final errorMessage = e.toString().contains('HTTP')
          ? 'Failed to update award. Please check your connection and try again.'
          : 'Failed to update award: ${e.toString().replaceAll('Exception: ', '')}';
      ToastService.showError(errorMessage);
      rethrow;
    }
  }

  Future<void> deleteAward(String awardId) async {
    try {
      print('[INFO] AwardsManagementController: Deleting award $awardId');
      final success = await _service.deleteAward(awardId);
      if (success) {
        print(
          '[SUCCESS] AwardsManagementController: Award deleted successfully',
        );

        // Remove from local list immediately
        awards.removeWhere((award) => award.id == awardId);

        ToastService.showSuccess('Award deleted successfully');

        // Silently refresh in background to ensure consistency
        _silentRefresh();
      } else {
        print(
          '[ERROR] AwardsManagementController: Delete operation returned false',
        );
        ToastService.showError('Failed to delete award. Please try again.');
      }
    } catch (e) {
      print('[ERROR] AwardsManagementController: Failed to delete award: $e');
      final errorMessage = e.toString().contains('HTTP')
          ? 'Failed to delete award. Please check your connection and try again.'
          : 'Failed to delete award: ${e.toString().replaceAll('Exception: ', '')}';
      ToastService.showError(errorMessage);
      rethrow;
    }
  }

  /// Silently refresh awards in the background without showing loading state
  Future<void> _silentRefresh() async {
    try {
      final awardsList = await _service.getAwards(category: selectedCategory);
      awards.value = awardsList;
    } catch (e) {
      // Silently fail - don't show error for background refresh
      print(
        '[INFO] AwardsManagementController: Background refresh failed (non-critical): $e',
      );
    }
  }

  // ============================================================================
  // WINNERS MANAGEMENT
  // ============================================================================

  /// Load available gameweeks that have rankings data
  Future<void> loadAvailableGameweeks({String season = '2025/26'}) async {
    try {
      final safeSeason = season.replaceAll('/', '-');

      // Try to get from gameweekRankings collection
      final gameweekRankingsSnapshot = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .where('season', isEqualTo: safeSeason)
          .get();

      if (gameweekRankingsSnapshot.docs.isNotEmpty) {
        final gameweeks = gameweekRankingsSnapshot.docs
            .map((doc) {
              final data = doc.data();
              return data['gameweek'] as int?;
            })
            .where((gw) => gw != null)
            .cast<int>()
            .toList();

        gameweeks.sort();
        availableGameweeks.value = gameweeks;

        // Set selected gameweek to the latest if available
        if (gameweeks.isNotEmpty && selectedGameweek.value == 0) {
          selectedGameweek.value = gameweeks.last;
        }
        return;
      }

      // Fallback: Query userPoints to find gameweeks with data
      final userPointsSnapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .limit(100)
          .get();

      final Set<int> gameweeks = {};

      for (final doc in userPointsSnapshot.docs) {
        final data = doc.data();
        final gameweekBreakdown =
            data['gameweekBreakdown'] as Map<String, dynamic>?;

        if (gameweekBreakdown != null) {
          for (final key in gameweekBreakdown.keys) {
            final gameweek = int.tryParse(key);
            if (gameweek != null) {
              gameweeks.add(gameweek);
            }
          }
        }
      }

      final gameweeksList = gameweeks.toList()..sort();
      availableGameweeks.value = gameweeksList;

      // Set selected gameweek to the latest if available
      if (gameweeksList.isNotEmpty && selectedGameweek.value == 0) {
        selectedGameweek.value = gameweeksList.last;
      }
    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error loading available gameweeks: $e',
      );
    }
  }

  /// Load the finalized weekly winner for the selected gameweek.
  /// Reads from `weekly_winners` — written by WinnerSelectionService.
  Future<void> loadWeeklyWinners({
    int? gameweek,
    String season = '2025/26',
  }) async {
    try {
      isLoadingWinners.value = true;
      final targetGameweek = gameweek ?? selectedGameweek.value;

      if (targetGameweek == 0) {
        weeklyWinners.clear();
        return;
      }

      final safeSeason = season.replaceAll('/', '-');
      final docId = 'gw_${targetGameweek}_$safeSeason';

      final doc = await _firestore
          .collection(FirestoreCollections.weeklyWinners)
          .doc(docId)
          .get();

      if (doc.exists) {
        isWinnerFinalized.value = true;
        final data = doc.data()!;
        if (data.containsKey('winners')) {
          final List<dynamic> winnersList = data['winners'] as List<dynamic>;
          weeklyWinners.value = winnersList.map((w) {
            final winnerData = w as Map<String, dynamic>;
            int pts = ((winnerData['totalPoints'] as num?) ?? 0).toInt();
            return {
              'userId': winnerData['userId'] ?? '',
              'displayName': winnerData['displayName'] ?? 'Unknown User',
              'teamName': winnerData['teamName'] ?? 'No Team',
              'points': pts,
              'rank': winnerData['rank'] ?? 1,
              'gameweek': data['gameweek'] ?? targetGameweek,
              'season': data['originalSeason'] ?? season,
            };
          }).toList();
        } else {
          // Fallback for old single-winner format
          int pts =
              ((data['trueTotalPoints'] ?? data['totalPoints']) as num? ?? 0)
                  .toInt();
          weeklyWinners.value = [
            {
              'userId': data['winnerUserId'] ?? '',
              'displayName': data['winnerDisplayName'] ?? 'Unknown User',
              'teamName': data['winnerTeamName'] ?? 'No Team',
              'points': pts,
              'rank': 1,
              'gameweek': data['gameweek'] ?? targetGameweek,
              'season': data['originalSeason'] ?? season,
            },
          ];
        }
        return;
      }

      // 2. If no finalized winner, mark as NOT finalized and load live rankings
      isWinnerFinalized.value = false;
      final rankingsDocId = '${targetGameweek}_$safeSeason';
      final rankingsDoc = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .doc(rankingsDocId)
          .get();

      if (rankingsDoc.exists) {
        final data = rankingsDoc.data()!;
        final List<dynamic> standings =
            data['standings'] ?? data['rankings'] ?? [];

        // Take top 3 live contenders and ensure they are sorted by totalPoints
        final contenders = standings.cast<Map<String, dynamic>>().toList();
        contenders.sort((a, b) {
          int ptsA = ((a['totalPoints'] ?? a['points']) as num? ?? 0).toInt();
          int ptsB = ((b['totalPoints'] ?? b['points']) as num? ?? 0).toInt();
          return ptsB.compareTo(ptsA);
        });

        final top3Raw = contenders.take(3).toList();
        final List<Map<String, dynamic>> top3 = [];

        for (int i = 0; i < top3Raw.length; i++) {
          final r = top3Raw[i];
          final uid = (r['userId'] as String? ?? '').trim();

          // For live rankings, we might want to enrichment names/teams if missing in rankings doc
          // (matching logic in loadSeasonalWinners)
          top3.add({
            'userId': uid,
            'displayName':
                r['userDisplayName'] ?? r['displayName'] ?? 'Unknown User',
            'teamName': r['teamName'] ?? 'No Team',
            'points': ((r['totalPoints'] ?? r['points']) as num? ?? 0).toInt(),
            'rank': r['rank'] ?? (i + 1),
            'gameweek': targetGameweek,
            'season': season,
            'isOngoing': true,
          });
        }
        weeklyWinners.value = top3;
      } else {
        weeklyWinners.clear();
      }
    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error loading weekly winner: $e',
      );
      ToastService.showError('Failed to load weekly winner');
      weeklyWinners.clear();
    } finally {
      isLoadingWinners.value = false;
    }
  }

  /// Load the finalized season winner or current top 3 leaders.
  /// Reads from `season_winners` first, fallbacks to `seasonalRankings`.
  Future<void> loadSeasonalWinners({String season = '2025/26'}) async {
    try {
      isLoadingWinners.value = true;
      final safeSeason = season.replaceAll('/', '-');
      final docId = 'season_$safeSeason';

      // 1. Try to load finalized winner
      final finalizedDoc = await _firestore
          .collection(FirestoreCollections.seasonWinners)
          .doc(docId)
          .get();

      if (finalizedDoc.exists) {
        final data = finalizedDoc.data()!;
        if (data.containsKey('winners')) {
          final List<dynamic> winnersList = data['winners'] as List<dynamic>;
          seasonalWinners.value = winnersList.map((w) {
            final winnerData = w as Map<String, dynamic>;
            int pts = ((winnerData['totalPoints'] as num?) ?? 0).toInt();
            return {
              'userId': winnerData['userId'] ?? '',
              'displayName': winnerData['displayName'] ?? 'Unknown User',
              'teamName': winnerData['teamName'] ?? 'No Team',
              'points': pts,
              'rank': winnerData['rank'] ?? 1,
              'season': data['originalSeason'] ?? season,
              'isOngoing': false,
            };
          }).toList();
        } else {
          // Fallback for old format
          int pts(String key) => ((data[key] as num?) ?? 0).toInt();
          seasonalWinners.value = [
            {
              'userId': data['winnerUserId'] ?? '',
              'displayName': data['winnerDisplayName'] ?? 'Unknown User',
              'teamName': data['winnerTeamName'] ?? 'No Team',
              'rank': 1,
              'points': pts('trueTotalPoints') > 0
                  ? pts('trueTotalPoints')
                  : pts('totalPoints'),
              'totalPoints': pts('totalPoints'),
              'trueTotalPoints': pts('trueTotalPoints'),
              'tieBreakers': data['tieBreakers'] ?? {},
              'season': data['originalSeason'] ?? season,
              'isOngoing': false,
            },
          ];
        }

        isWinnerFinalized.value = true;
        isSeasonComplete.value = true; // Always complete if finalized
        return;
      }

      // 2. If no finalized winner, just like before, it's not finalized
      isWinnerFinalized.value = false;

      // 3. Load top 3 from seasonal rankings (Ongoing View)
      final rankingsDoc = await _firestore
          .collection(FirestoreCollections.seasonalRankings)
          .doc(safeSeason)
          .get();

      if (rankingsDoc.exists) {
        final data = rankingsDoc.data()!;
        final rankingsList = (data['rankings'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();

        // Ensure they are sorted by points descending before taking top 3
        final contenders = rankingsList.toList();
        contenders.sort((a, b) {
          int ptsA =
              ((a['totalSeasonPoints'] ?? a['seasonPoints'] ?? a['points'])
                          as num? ??
                      0)
                  .toInt();
          int ptsB =
              ((b['totalSeasonPoints'] ?? b['seasonPoints'] ?? b['points'])
                          as num? ??
                      0)
                  .toInt();
          return ptsB.compareTo(ptsA);
        });

        // Take top 3 to fetch their profiles
        final top3Raw = contenders.take(3).toList();
        final userIds = top3Raw
            .map((r) => r['userId'] as String? ?? '')
            .where((id) => id.isNotEmpty)
            .toList();

        // Batch fetch user profiles, team names, and draft teams
        final userProfiles = <String, Map<String, dynamic>>{};
        final teamProfiles = <String, Map<String, dynamic>>{};
        final draftProfiles = <String, Map<String, dynamic>>{};

        if (userIds.isNotEmpty) {
          // 1. Fetch User Profiles
          final userDocs = await Future.wait(
            userIds.map(
              (uid) => _firestore
                  .collection(FirestoreCollections.users)
                  .doc(uid.trim())
                  .get(),
            ),
          );
          for (final uDoc in userDocs) {
            if (uDoc.exists) userProfiles[uDoc.id] = uDoc.data() ?? {};
          }

          // 2. Fetch from userTeams for finalized team names
          final teamDocs = await Future.wait(
            userIds.map(
              (uid) => _firestore
                  .collection(FirestoreCollections.userTeams)
                  .doc(uid.trim())
                  .get(),
            ),
          );
          for (final tDoc in teamDocs) {
            if (tDoc.exists) teamProfiles[tDoc.id] = tDoc.data() ?? {};
          }

          // 3. Fetch from draft_teams for users who haven't finalized (Final fallback)
          final draftDocs = await Future.wait(
            userIds.map(
              (uid) =>
                  _firestore.collection('draft_teams').doc(uid.trim()).get(),
            ),
          );
          for (final dDoc in draftDocs) {
            if (dDoc.exists) draftProfiles[dDoc.id] = dDoc.data() ?? {};
          }
        }

        final List<Map<String, dynamic>> top3 = [];
        for (int i = 0; i < top3Raw.length; i++) {
          final r = top3Raw[i];
          final uid = (r['userId'] as String? ?? '').trim();
          final profile = userProfiles[uid] ?? {};
          final tDoc = teamProfiles[uid];
          final dDoc = draftProfiles[uid];

          final hasTeamDoc = tDoc != null;
          final teamDocName = tDoc != null
              ? (tDoc['teamName'] as String?)
              : null;
          final draftName = dDoc != null ? (dDoc['teamName'] as String?) : null;

          String finalTeamName;
          if (profile['teamName'] != null &&
              (profile['teamName'] as String).isNotEmpty) {
            finalTeamName = profile['teamName'];
          } else if (r['teamName'] != null &&
              (r['teamName'] as String).isNotEmpty) {
            finalTeamName = r['teamName'];
          } else if (teamDocName != null && teamDocName.isNotEmpty) {
            finalTeamName = teamDocName;
          } else if (draftName != null && draftName.isNotEmpty) {
            finalTeamName = draftName;
          } else if (!hasTeamDoc) {
            finalTeamName = 'No Team';
          } else {
            finalTeamName = 'Unnamed Team';
          }

          top3.add({
            'userId': uid,
            'displayName':
                profile['displayName'] ?? r['displayName'] ?? 'Unknown User',
            'teamName': finalTeamName,
            'rank': r['rank'] ?? (i + 1),
            'points':
                (r['totalSeasonPoints'] as num? ??
                        r['seasonPoints'] as num? ??
                        r['points'] as num? ??
                        0)
                    .toInt(),
            'isOngoing': true,
          });
        }
        seasonalWinners.value = top3;
      } else {
        seasonalWinners.clear();
      }
    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error loading season winner: $e',
      );
      ToastService.showError('Failed to load season winner');
      seasonalWinners.clear();
    } finally {
      isLoadingWinners.value = false;
    }
  }

  /// Change selected gameweek and reload winners
  void changeGameweek(int gameweek) {
    selectedGameweek.value = gameweek;
    if (winnersType.value == 'weekly') {
      loadWeeklyWinners(gameweek: gameweek);
    }
  }

  /// Switch between weekly and seasonal winners
  void switchWinnersType(String type) {
    winnersType.value = type;
    if (type == 'weekly') {
      loadWeeklyWinners();
    } else {
      loadSeasonalWinners();
      loadPredictionWinner(); // also load prediction winner when viewing season tab
    }
  }

  // ============================================================================
  // WINNER FINALIZATION — calls backend WinnerSelectionService
  // ============================================================================

  /// Trigger the backend to calculate and permanently record the weekly winner.
  /// This calls POST /api/admin/winners/weekly/:gameweek
  Future<void> triggerWeeklyWinner({String season = '2025/26'}) async {
    final gameweek = selectedGameweek.value;
    if (gameweek == 0) {
      ToastService.showError('Please select a gameweek first.');
      return;
    }
    try {
      isTriggeringWinner.value = true;
      final result = await _apiService.post(
        '/api/admin/winners/weekly/$gameweek',
        {'season': season},
      );
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winnerName =
            data?['winnerDisplayName'] ?? data?['winnerUserId'] ?? 'Unknown';
        ToastService.showSuccess('✅ GW$gameweek winner saved: $winnerName');
        // Refresh winners list
        await loadWeeklyWinners(gameweek: gameweek, season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ?? 'Failed to finalize winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerWeeklyWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringWinner.value = false;
    }
  }

  /// Trigger the backend to calculate and permanently record the season winner.
  /// This calls POST /api/admin/winners/season
  Future<void> triggerSeasonWinner({String season = '2025/26'}) async {
    try {
      isTriggeringWinner.value = true;
      final result = await _apiService.post('/api/admin/winners/season', {
        'season': season,
      });
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winnerTeam =
            data?['winnerTeamName'] ?? data?['winnerUserId'] ?? 'Unknown';
        ToastService.showSuccess('🏆 Season winner saved: $winnerTeam');
        // Refresh seasonal winners
        await loadSeasonalWinners(season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ?? 'Failed to finalize season winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerSeasonWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringWinner.value = false;
    }
  }

  /// Get award for a specific position and category
  AwardModel? getAwardForPosition(int rank, String category) {
    try {
      for (final award in awards) {
        if (award.isActive && award.category == category) {
          // For prediction, we usually only have one award with position null
          if (category == 'prediction') {
            return award;
          }
          if (award.position == rank) {
            return award;
          }
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ============================================================================
  // PREDICTION WINNER
  // ============================================================================

  /// Load the finalized seasonal prediction winner from `season_prediction_winners`.
  Future<void> loadPredictionWinner({String season = '2025/26'}) async {
    try {
      isLoadingPredictionWinner.value = true;
      final safeSeason = season.replaceAll('/', '-');
      final docId = 'pred_$safeSeason';

      final doc = await _firestore
          .collection(FirestoreCollections.seasonPredictionWinners)
          .doc(docId)
          .get();

      if (!doc.exists) {
        predictionWinners.clear();
        return;
      }

      final data = doc.data()!;
      if (data.containsKey('winners')) {
        final List<dynamic> winnersList = data['winners'] as List<dynamic>;
        predictionWinners.value = winnersList.map((w) {
          final winnerData = w as Map<String, dynamic>;
          return {
            'winnerUserId': winnerData['userId'] ?? '',
            'winnerDisplayName': winnerData['displayName'] ?? 'Unknown User',
            'winnerTeamName': winnerData['teamName'] ?? 'No Team',
            'winnerPredictedTeam': data['actualWinnerTeamName'] ?? '',
            'rank': winnerData['rank'] ?? 1,
            'totalCorrectPredictors': data['totalCorrectPredictors'] ?? 1,
            'season': data['originalSeason'] ?? season,
          };
        }).toList();
      } else {
        // Fallback for old single winner format
        predictionWinners.value = [
          {
            'winnerUserId': data['winnerUserId'] ?? '',
            'winnerDisplayName': data['winnerDisplayName'] ?? 'Unknown User',
            'winnerTeamName': data['winnerTeamName'] ?? 'No Team',
            'winnerPredictedTeam': data['winnerPredictedTeam'] ?? '',
            'actualWinnerTeamName': data['actualWinnerTeamName'] ?? '',
            'totalCorrectPredictors': data['totalCorrectPredictors'] ?? 1,
            'season': data['originalSeason'] ?? season,
            'rank': 1,
          },
        ];
      }
    } catch (e) {
      print(
        '[ERROR] AwardsManagementController: Error loading prediction winner: $e',
      );
      ToastService.showError('Failed to load prediction winner');
      predictionWinners.clear();
    } finally {
      isLoadingPredictionWinner.value = false;
    }
  }

  /// Trigger the backend to finalize and record the seasonal prediction winner.
  /// Calls POST /api/admin/winners/season-prediction
  /// The backend auto-detects the PL champion from standings/{season}/teams (position=1).
  Future<void> triggerPredictionWinner({String season = '2025/26'}) async {
    try {
      isTriggeringPredictionWinner.value = true;
      final result = await _apiService.post(
        '/api/admin/winners/season-prediction',
        {'season': season},
      );
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        final winner =
            data?['winnerDisplayName'] ?? data?['winnerUserId'] ?? 'Unknown';
        final champion = data?['actualWinnerTeamName'] ?? '';
        ToastService.showSuccess(
          '🔮 Winner saved: $winner (predicted $champion)',
        );
        await loadPredictionWinner(season: season);
      } else {
        ToastService.showError(
          result['error']?.toString() ??
              'Failed to finalize prediction winner.',
        );
      }
    } catch (e) {
      print('[ERROR] triggerPredictionWinner: $e');
      ToastService.showError(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
      );
    } finally {
      isTriggeringPredictionWinner.value = false;
    }
  }
}
