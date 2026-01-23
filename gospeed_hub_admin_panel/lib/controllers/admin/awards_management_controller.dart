import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/admin/awards_admin_service.dart';
import '../../models/admin/award_model.dart';
import '../../services/toast_service.dart';
import '../../constants/firestore_collections.dart';

/// Controller for award management
class AwardsManagementController extends GetxController {
  final AwardsAdminService _service = Get.find<AwardsAdminService>();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final RxList<AwardModel> awards = <AwardModel>[].obs;
  final RxBool isLoading = false.obs;
  String? selectedCategory; // 'weekly' or 'season'
  
  // Winners data
  final RxList<Map<String, dynamic>> weeklyWinners = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> seasonalWinners = <Map<String, dynamic>>[].obs;
  final RxList<int> availableGameweeks = <int>[].obs;
  final RxInt selectedGameweek = 0.obs;
  final RxBool isLoadingWinners = false.obs;
  final RxString winnersType = 'weekly'.obs; // 'weekly' or 'season'
  final RxBool isSeasonComplete = false.obs;
  final RxInt currentGameweek = 1.obs;
  final RxInt totalGameweeks = 38.obs; // Premier League has 38 gameweeks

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
      // Get current gameweek from systemConfig
      final systemConfigDoc = await _firestore
          .collection(FirestoreCollections.systemConfig)
          .doc('gameweekConfig')
          .get();

      if (systemConfigDoc.exists) {
        final data = systemConfigDoc.data();
        currentGameweek.value = data?['currentGameweek'] ?? 1;
        totalGameweeks.value = data?['totalGameweeks'] ?? 38;
      }

      // Season is complete if current gameweek >= total gameweeks
      // Also check if we're past the season end date if available
      isSeasonComplete.value = currentGameweek.value >= totalGameweeks.value;
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error checking season status: $e');
      // Default to season ongoing if we can't determine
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
          return aCatOrder.compareTo(bCatOrder); // 0.compareTo(1) = -1, so Season first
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
    } else if (categoryLower == 'weekly') {
      return 1; // Weekly comes second
    } else {
      return 2; // Unknown categories go last
    }
  }

  Future<void> createAward(AwardModel award) async {
    try {
      final createdAward = await _service.createAward(award);
      
      // Add to local list immediately if it matches the current filter
      if (selectedCategory == null || createdAward.category == selectedCategory) {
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
      print('[SUCCESS] AwardsManagementController: Award updated: ${updatedAward.id}');
      
      // Update local list immediately
      final index = awards.indexWhere((a) => a.id == awardId);
      if (index != -1) {
        // If award matches current filter, update it
        if (selectedCategory == null || updatedAward.category == selectedCategory) {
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
        print('[SUCCESS] AwardsManagementController: Award deleted successfully');
        
        // Remove from local list immediately
        awards.removeWhere((award) => award.id == awardId);
        
        ToastService.showSuccess('Award deleted successfully');
        
        // Silently refresh in background to ensure consistency
        _silentRefresh();
      } else {
        print('[ERROR] AwardsManagementController: Delete operation returned false');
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
      print('[INFO] AwardsManagementController: Background refresh failed (non-critical): $e');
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
        final gameweekBreakdown = data['gameweekBreakdown'] as Map<String, dynamic>?;
        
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
      print('[ERROR] AwardsManagementController: Error loading available gameweeks: $e');
    }
  }

  /// Load weekly winners for a specific gameweek
  Future<void> loadWeeklyWinners({int? gameweek, String season = '2025/26'}) async {
    try {
      isLoadingWinners.value = true;
      final targetGameweek = gameweek ?? selectedGameweek.value;
      
      if (targetGameweek == 0) {
        weeklyWinners.clear();
        return;
      }

      // Try to get from gameweekRankings collection first
      final safeSeason = season.replaceAll('/', '-');
      final gameweekRankingsDoc = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .doc('${targetGameweek}_$safeSeason')
          .get();

      if (gameweekRankingsDoc.exists) {
        final data = gameweekRankingsDoc.data();
        final rankings = data?['rankings'] as List<dynamic>?;
        
        if (rankings != null && rankings.isNotEmpty) {
          // Weekly: Show only top 1 winner
          weeklyWinners.value = rankings
              .take(1)
              .map((r) => r as Map<String, dynamic>)
              .toList();
          return;
        }
      }

      // Fallback: Query from userPoints collection gameweekBreakdown
      final userPointsSnapshot = await _firestore
          .collection(FirestoreCollections.userPoints)
          .limit(1000)
          .get();

      final List<Map<String, dynamic>> gameweekUsers = [];

      for (final doc in userPointsSnapshot.docs) {
        final data = doc.data();
        final gameweekBreakdown = data['gameweekBreakdown'] as Map<String, dynamic>?;
        
        if (gameweekBreakdown != null && gameweekBreakdown.containsKey(targetGameweek.toString())) {
          final gameweekData = gameweekBreakdown[targetGameweek.toString()] as Map<String, dynamic>;
          // gameweekBreakdown structure: { "total": 311, "teamPerformance": 311, "updatedAt": timestamp }
          final points = gameweekData['total'] as int? ?? 
                        gameweekData['points'] as int? ?? 
                        gameweekData['teamPerformance'] as int? ?? 0;
          
          if (points > 0) {
            gameweekUsers.add({
              'userId': doc.id,
              'displayName': data['displayName'] ?? 'Unknown User',
              'teamName': data['teamName'] ?? 'Unknown Team',
              'points': points,
              'gameweek': targetGameweek,
              'season': season,
            });
          }
        }
      }

      // Sort by points descending
      gameweekUsers.sort((a, b) => (b['points'] as int).compareTo(a['points'] as int));

      // Assign ranks - Weekly: Show only top 1 winner
      final topUsers = gameweekUsers.take(1).toList();
      weeklyWinners.value = topUsers
          .asMap()
          .entries
          .map((entry) {
            final index = entry.key;
            final user = Map<String, dynamic>.from(entry.value);
            user['rank'] = index + 1;
            return user;
          })
          .toList();
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading weekly winners: $e');
      ToastService.showError('Failed to load weekly winners');
    } finally {
      isLoadingWinners.value = false;
    }
  }

  /// Load seasonal winners/leaders
  /// Only uses seasonalRankings collection (no fallback)
  /// Shows top 1 if season complete (Winner), top 3 if season ongoing (Contenders)
  Future<void> loadSeasonalWinners({String season = '2025/26'}) async {
    try {
      isLoadingWinners.value = true;
      final safeSeason = season.replaceAll('/', '-');

      // Check season status
      await _checkSeasonStatus();

      // Get from seasonalRankings collection only
      final seasonalRankingsDoc = await _firestore
          .collection(FirestoreCollections.seasonalRankings)
          .doc(safeSeason)
          .get();

      if (!seasonalRankingsDoc.exists) {
        seasonalWinners.clear();
        ToastService.showError('Seasonal rankings not available yet');
        return;
      }

      final data = seasonalRankingsDoc.data();
      final rankings = data?['rankings'] as List<dynamic>?;
      
      if (rankings == null || rankings.isEmpty) {
        seasonalWinners.clear();
        return;
      }

      // Determine how many to show based on season status
      // Season complete: Show only top 1 (the Winner)
      // Season ongoing: Show top 3 (the Contenders/Leaders)
      final limit = isSeasonComplete.value ? 1 : 3;

      seasonalWinners.value = rankings
          .take(limit)
          .map((r) {
            final ranking = r as Map<String, dynamic>;
            return {
              'userId': ranking['userId'] ?? '',
              'displayName': ranking['userDisplayName'] ?? ranking['displayName'] ?? 'Unknown User',
              'teamName': ranking['teamName'] ?? 'Unknown Team',
              'rank': ranking['rank'] ?? 0,
              'points': ranking['totalSeasonPoints'] ?? ranking['totalPoints'] ?? 0,
              'season': season,
            };
          })
          .toList();
    } catch (e) {
      print('[ERROR] AwardsManagementController: Error loading seasonal winners: $e');
      ToastService.showError('Failed to load seasonal winners');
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
    }
  }

  /// Get award for a specific position and category
  /// Returns the award that matches the rank position and category
  AwardModel? getAwardForPosition(int rank, String category) {
    try {
      // Find award that matches position and category, and is active
      for (final award in awards) {
        if (award.isActive &&
            award.category == category &&
            award.position == rank) {
          return award;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}

