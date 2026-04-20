import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:get/get.dart';
import '../models/referral_model.dart';
import '../models/user_model.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';
import '../services/referral_service.dart';
import '../services/auth_service.dart';
import '../services/smart_invite_service.dart';
import '../services/toast_service.dart';
import '../controllers/unified_points_controller.dart';

class ReferralController extends GetxController {
  late final ReferralService _referralService;
  late final AuthService _authService;

  // Unified points integration
  UnifiedPointsController? _unifiedPointsController;
  final RxBool useUnifiedPoints =
      true.obs; // Flag to enable/disable unified points integration

  final Rx<ReferralStatsModel?> stats = Rx<ReferralStatsModel?>(null);
  final RxList<PointsTransactionModel> transactions =
      <PointsTransactionModel>[].obs;
  final RxMap<String, dynamic> hierarchy = <String, dynamic>{}.obs;
  final RxBool isLoading = false.obs;
  final RxBool isValidatingCode = false.obs;
  final RxString lastValidatedCode = ''.obs;
  final Rx<Map<String, dynamic>?> codeValidationResult =
      Rx<Map<String, dynamic>?>(null);

  // Network visualization state
  final RxMap<String, UserModel> networkUsers = <String, UserModel>{}.obs;
  final RxBool isLoadingNetwork = false.obs;
  final RxBool useScalableNetwork = true.obs;
  
  // Pagination limits for each level
  final RxInt limitLevel1 = 5.obs;
  final RxInt limitLevel2 = 5.obs;
  final RxInt limitLevel3 = 5.obs;


  // Internal reactive state for Firestore streams
  final Rx<DocumentSnapshot<Map<String, dynamic>>?> _userDoc = Rx(null);
  final Rx<DocumentSnapshot<Map<String, dynamic>>?> _hierarchyDoc = Rx(null);
  final RxList<ReferralModel> _recentReferrals = <ReferralModel>[].obs;

  final List<StreamSubscription> _subscriptions = [];

  @override
  void onInit() {
    super.onInit();
    try {
      _referralService = Get.find<ReferralService>();
      _authService = Get.find<AuthService>();

      _initializeUnifiedPointsController();

      // Listen to auth changes to setup/teardown listeners
      ever(_authService.user, (user) {
        if (user != null) {
          _setupReferralListeners();
        } else {
          _cancelSubscriptions();
          clearAllData();
        }
      });

      // Initial setup if already logged in
      if (_authService.isSignedIn) {
        _setupReferralListeners();
      }
    } catch (e) {
      print('ReferralController initialization warning: $e');
    }
  }

  @override
  void onClose() {
    _cancelSubscriptions();
    super.onClose();
  }

  void _cancelSubscriptions() {
    for (var s in _subscriptions) s.cancel();
    _subscriptions.clear();
  }

  /// Initialize unified points controller
  void _initializeUnifiedPointsController() {
    try {
      _unifiedPointsController = Get.find<UnifiedPointsController>();
      print('[SUCCESS] ReferralController: UnifiedPointsController found');
      print(
        '[DEBUG] ReferralController: UnifiedPointsController hasUserPoints = ${_unifiedPointsController!.hasUserPoints}',
      );
    } catch (e) {
      print(
        '[INFO] ReferralController: UnifiedPointsController not available yet: $e',
      );
    }
  }

  // ============================================================================
  // UNIFIED POINTS INTEGRATION METHODS
  // ============================================================================

  /// Calculate referral-specific points from unified data
  int _calculateReferralPointsFromUnifiedData(
    Map<String, dynamic> unifiedData,
  ) {
    try {
      // Get referral points from the breakdown
      final breakdown = unifiedData['breakdown'] as Map<String, dynamic>?;
      if (breakdown == null) return 0;

      // Include referral points and referral signup bonus (5 points), but EXCLUDE general signup bonus (30 points)
      final referralPoints = (breakdown['referralPoints'] ?? 0) as int;
      // Note: signup_bonus (30) lives in signupBonus breakdown field and is intentionally excluded from this referral-specific KPI

      final total = referralPoints;

      print(
        '[INFO] ReferralController: Calculated referral points: $total (Ref: $referralPoints)',
      );
      return total;
    } catch (e) {
      print(
        '[ERROR] ReferralController: Failed to calculate referral points: $e',
      );
      return 0;
    }
  }

  /// Get unified points data for referral statistics
  Map<String, dynamic>? getUnifiedPointsData() {
    if (!useUnifiedPoints.value || _unifiedPointsController == null) {
      return null;
    }

    final userPoints = _unifiedPointsController!.currentUserPoints;
    if (userPoints == null) {
      return null;
    }

    return {
      'totalPoints': userPoints.totalPoints,
      'rank': userPoints.rank,
      'percentile': userPoints.percentile,
      'referralPoints': userPoints.breakdown.referralPoints,
      'lastUpdated': userPoints.lastUpdated,
      'breakdown': userPoints.breakdown.toMap(),
    };
  }

  /// Get unified referral points from transactions
  List<Map<String, dynamic>> getUnifiedReferralTransactions() {
    if (!useUnifiedPoints.value || _unifiedPointsController == null) {
      return [];
    }

    final transactions = _unifiedPointsController!.userTransactions;
    final referralTransactions = transactions
        .where(
          (transaction) =>
              transaction.source == 'referralPoints' ||
              transaction.source == 'referral_signup' ||
              (transaction.metadata['description']
                      ?.toString()
                      .toLowerCase()
                      .contains('referral') ??
                  false),
        )
        .map((transaction) => transaction.toMap())
        .toList();

    print(
      '[INFO] ReferralController: Found ${referralTransactions.length} referral transactions',
    );

    return referralTransactions;
  }

  /// Get total referral points from unified system
  int getTotalReferralPoints() {
    if (!useUnifiedPoints.value || _unifiedPointsController == null) {
      return 0;
    }

    final userPoints = _unifiedPointsController!.currentUserPoints;
    return userPoints?.breakdown.referralPoints ?? 0;
  }

  /// Check if unified points system is available and has data
  bool get hasUnifiedPointsData =>
      useUnifiedPoints.value &&
      _unifiedPointsController != null &&
      _unifiedPointsController!.hasUserPoints;

  // ============================================================================
  // LEGACY REFERRAL METHODS (ENHANCED WITH UNIFIED POINTS)
  // ============================================================================

  void _setupReferralListeners() {
    _cancelSubscriptions(); // robust reset

    final userId = _authService.currentUser?.uid;
    if (userId == null) return;

    isLoading.value = true; // Briefly show loading to indicate switch

    // User Doc Listener
    _subscriptions.add(
      _referralService.streamUserDoc(userId).listen((doc) {
        _userDoc.value = doc;
        _updateStats();
      }, onError: (e) => print('Error in user doc stream: $e')),
    );

    // Hierarchy Listener
    _subscriptions.add(
      _referralService.streamHierarchyDoc(userId).listen((doc) {
        _hierarchyDoc.value = doc;
        _updateStats();
      }, onError: (e) => print('Error in hierarchy stream: $e')),
    );

    // Recent Referrals Listener
    _subscriptions.add(
      _referralService.streamRecentReferrals(userId).listen((list) {
        _recentReferrals.assignAll(list);
        _updateStats();
        // Proactively fetch network user details as soon as we have stats
      fetchNetworkUsers();
      }, onError: (e) => print('Error in recent referrals stream: $e')),
    );

    // Also listen to unified points changes to re-combine
    if (_unifiedPointsController != null) {
      _subscriptions.add(
        _unifiedPointsController!.totalPointsStream.listen(
          (_) => _updateStats(),
        ),
      );
    }

    isLoading.value = false;
  }

  void _updateStats() {
    try {
      final userDoc = _userDoc.value;
      final hierarchyDoc = _hierarchyDoc.value;

      // Base data from user doc
      final userData = userDoc?.data() ?? {};
      final hierarchyData = hierarchyDoc?.data() ?? {};

      // Unified data
      Map<String, dynamic>? unifiedData;

      // Lazy load UnifiedPointsController if missing
      if (_unifiedPointsController == null) {
        _initializeUnifiedPointsController();
        // If successfully found, setup listeners now
        if (_unifiedPointsController != null) {
          _subscriptions.add(
            _unifiedPointsController!.totalPointsStream.listen(
              (_) => _updateStats(),
            ),
          );
        }
      }

      if (hasUnifiedPointsData) {
        unifiedData = getUnifiedPointsData();
      }

      // Calculate Points (Strictly from Unified if available, else 0)
      int totalPoints = 0;
      if (unifiedData != null) {
        totalPoints = _calculateReferralPointsFromUnifiedData(unifiedData);
      }

      // Transactions
      List<PointsTransactionModel> recentTransactions = [];
      if (unifiedData != null) {
        final unifiedTrans = getUnifiedReferralTransactions();
        recentTransactions = unifiedTrans.map<PointsTransactionModel>((t) {
          // Explicitly map 'source' from unified transaction to 'type' for the UI model
          final Map<String, dynamic> map = Map<String, dynamic>.from(t);
          if (map['type'] == null || map['type'].toString().isEmpty) {
            map['type'] = map['source'];
          }
          return PointsTransactionModel.fromMap(map);
        }).toList().cast<PointsTransactionModel>();
      }

      // Update the reactive list for UI
      transactions.assignAll(recentTransactions);

      stats.value = ReferralStatsModel(
        totalPoints: totalPoints,
        totalReferrals: (userData['totalReferrals'] as int?) ?? 0,
        inviteCode: userData['inviteCode'] as String?,
        inviteLink: null,
        referralLevel: (userData['referralLevel'] as int?) ?? 0,
        hasReceivedTeamDraftingPoints:
            (userData['hasReceivedTeamDraftingPoints'] as bool?) ?? false,
        network: ReferralNetworkModel(
          // These are legacy fields. When scalable network is enabled, they will be overwritten
          // by `refreshScalableNetwork()` before the UI renders.
          level1: _parseList(hierarchyData['level1']),
          level2: _parseList(hierarchyData['level2']),
          level3: _parseList(hierarchyData['level3']),
          userNames: _parseMap(hierarchyData['userNames']),
          invitedBy: _parseMap(hierarchyData['invitedBy']),
          total: (hierarchyData['totalNetwork'] as int?) ?? 0,
          level1Count: (hierarchyData['level1Count'] as int?) ?? _parseList(hierarchyData['level1']).length,
          level2Count: (hierarchyData['level2Count'] as int?) ?? _parseList(hierarchyData['level2']).length,
          level3Count: (hierarchyData['level3Count'] as int?) ?? _parseList(hierarchyData['level3']).length,
        ),
        recentReferrals: List<ReferralModel>.from(_recentReferrals),
        recentTransactions: List<PointsTransactionModel>.from(
          recentTransactions,
        ),
      );

      // Prefer scalable network storage if enabled.
      if (useScalableNetwork.value) {
        refreshScalableNetwork();
      }
    } catch (e) {
      print('Error updating referral stats: $e');
    }
  }

  Future<void> refreshScalableNetwork() async {
    final me = _authService.currentUser?.uid;
    final current = stats.value;
    if (me == null || current == null) return;

    try {
      // Only show blocking loader if we have no data yet.
      if (current.network.level1.isEmpty &&
          current.network.level2.isEmpty &&
          current.network.level3.isEmpty) {
        isLoadingNetwork.value = true;
      }

      final l1Docs = await _referralService.getNetworkEntries(
        userId: me,
        level: 1,
        limit: limitLevel1.value,
      );
      final l2Docs = await _referralService.getNetworkEntries(
        userId: me,
        level: 2,
        limit: limitLevel2.value,
      );
      final l3Docs = await _referralService.getNetworkEntries(
        userId: me,
        level: 3,
        limit: limitLevel3.value,
      );

      List<String> idsFrom(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) =>
          docs.map((d) => (d.data()['referredUserId'] ?? d.id).toString()).toList();

      Map<String, String> namesFrom(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
        final out = <String, String>{};
        for (final d in docs) {
          final data = d.data();
          final uid = (data['referredUserId'] ?? d.id).toString();
          final name = (data['displayName'] ?? '').toString().trim();
          if (name.isNotEmpty) out[uid] = name;
        }
        return out;
      }

      Map<String, String> invitedByFrom(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
        final out = <String, String>{};
        for (final d in docs) {
          final data = d.data();
          final uid = (data['referredUserId'] ?? d.id).toString();
          final inviter = (data['invitedBy'] ?? '').toString().trim();
          if (inviter.isNotEmpty) out[uid] = inviter;
        }
        return out;
      }

      final level1 = idsFrom(l1Docs);
      final level2 = idsFrom(l2Docs);
      final level3 = idsFrom(l3Docs);

      final userNames = <String, String>{
        ...namesFrom(l1Docs),
        ...namesFrom(l2Docs),
        ...namesFrom(l3Docs),
      };

      final invitedBy = <String, String>{
        ...invitedByFrom(l1Docs),
        ...invitedByFrom(l2Docs),
        ...invitedByFrom(l3Docs),
      };

      stats.value = ReferralStatsModel(
        totalPoints: current.totalPoints,
        totalReferrals: current.totalReferrals,
        inviteCode: current.inviteCode,
        inviteLink: current.inviteLink,
        referralLevel: current.referralLevel,
        hasReceivedTeamDraftingPoints: current.hasReceivedTeamDraftingPoints,
        network: ReferralNetworkModel(
          level1: level1,
          level2: level2,
          level3: level3,
          userNames: userNames,
          invitedBy: invitedBy,
          total: current.network.total,
          level1Count: current.network.level1Count,
          level2Count: current.network.level2Count,
          level3Count: current.network.level3Count,
        ),
        recentReferrals: current.recentReferrals,
        recentTransactions: current.recentTransactions,
      );

      // We may still want photos; fetch missing user docs for those UIDs.
      fetchNetworkUsers();
    } catch (e) {
      print('[ERROR] ReferralController: refreshScalableNetwork failed: $e');
    } finally {
      isLoadingNetwork.value = false;
    }
  }

  // Load user's referral statistics (Legacy method kept as placeholder/noop if called externally, or repurposed to ensure listeners are active)
  Future<void> loadReferralStats() async {
    if (_subscriptions.isEmpty) {
      _setupReferralListeners();
    }
  }

  // Load user's referral network (Replaced by direct listeners)
  Future<void> loadReferralHierarchy() async {
    // No-op, handled by streams
  }

  // Load points transaction history (Replaced by Unified Points streams)
  Future<void> loadPointsTransactions({bool refresh = false}) async {
    // No-op, handled by streams
  }

  // Validate invite code (for signup - no authentication required)
  Future<bool> validateInviteCodeForSignup(String code) async {
    if (code.isEmpty || code.length != 8) {
      ToastService.showError('Invite code must be 8 characters long.');
      return false;
    }

    try {
      isValidatingCode.value = true;
      lastValidatedCode.value = code.toUpperCase();

      final result = await _referralService.validateInviteCodePublic(
        code.toUpperCase(),
      );
      codeValidationResult.value = result;

      if (result['valid'] == true) {
        return true;
      } else {
        return false;
      }
    } finally {
      isValidatingCode.value = false;
    }
  }

  // Validate invite code (authenticated - for additional security)
  Future<bool> validateInviteCode(String code) async {
    if (code.isEmpty || code.length != 8) {
      ToastService.showError('Invite code must be 8 characters long.');
      return false;
    }

    try {
      isValidatingCode.value = true;
      lastValidatedCode.value = code.toUpperCase();

      final result = await _referralService.validateInviteCode(
        code.toUpperCase(),
      );
      codeValidationResult.value = result;

      if (result['valid'] == true) {
        return true;
      } else {
        return false;
      }
    } finally {
      isValidatingCode.value = false;
    }
  }

  // Register user with referral code
  Future<bool> registerWithReferral({
    required String displayName,
    String? referralCode,
  }) async {
    try {
      isLoading.value = true;

      final result = await _referralService.registerWithReferral(
        displayName: displayName,
        referralCode: referralCode?.toUpperCase(),
      );

      if (result != null) {
        // Refresh auth service to get updated user data
        await _authService.refreshCurrentUser();

        // Wait a moment for backend to fully process the registration
        await Future.delayed(const Duration(milliseconds: 1000));

        // Load referral stats for the newly registered user
        await loadReferralStats();

        return true;
      }
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  // Share invite link
  void shareInviteLink() {
    final currentStats = stats.value;
    if (currentStats?.inviteCode != null) {
      try {
        // Use the smart invite service for intelligent sharing
        final smartInviteService = Get.find<SmartInviteService>();
        final currentUser = _authService.currentUser;

        if (currentUser != null) {
          smartInviteService.shareSmartInviteLink(
            referrerId: currentUser.uid,
            inviteCode: currentStats!.inviteCode,
            customMessage: 'Join me on GoSpeed Hub!',
          );
        } else {
          // User not available, show error
          ToastService.showError('User not available for sharing.');
          print('Error: User not available for sharing invite link');
        }
      } catch (e) {
        print('Error using smart invite service: $e');
        ToastService.showError(
          'Couldn\'t share the invite. Try again.',
        );
      }
    } else {
      ToastService.showError('Invite link not available.');
    }
  }

  // This method is no longer used since we're using the smart invite service
  // Uncomment only if you need to fall back to the old sharing method
  /*
  void _shareFallbackInviteLink(ReferralStatsModel stats) {
    // App store URLs - Update these with your actual app store URLs
    const String androidPlayStoreUrl = 'https://play.google.com/store/apps/details?id=com.fantasy.league';
    const String iosAppStoreUrl = 'https://apps.apple.com/app/fantasy-league/id1234567890';
    
    final shareMessage = 'Join me on GoSpeed Hub!\n\n'
        'Invite Code: ${stats.inviteCode}\n\n'
        'Download the app:\n'
        'Android: $androidPlayStoreUrl\n'
        'iOS: $iosAppStoreUrl\n\n'
        'Enter this code when signing up to get bonus points!';

    Share.share(
      shareMessage,
      subject: 'Join GoSpeed Hub with my invite code!',
    );
  }
  */

  // Generate new invite code
  Future<void> generateNewInviteCode() async {
    try {
      isLoading.value = true;

      final result = await _referralService.generateNewInviteCode();
      if (result.isNotEmpty) {
        // Reload stats to get the new code
        await loadReferralStats();

        // Get.snackbar(
        //   'Success!',
        //   'New invite code generated: ${result['inviteCode']}',
        //   duration: const Duration(seconds: 3),
        // );
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Check if user is registered in referral system
  Future<bool> checkReferralSystemRegistration() async {
    if (_authService.currentUser == null) return false;
    return await _referralService.isUserRegisteredInReferralSystem(
      _authService.currentUser!.uid,
    );
  }

  // Get formatted points display
  String get formattedTotalPoints {
    final points = stats.value?.totalPoints ?? 0;
    if (points >= 1000000) {
      return '${(points / 1000000).toStringAsFixed(1)}M';
    } else if (points >= 1000) {
      return '${(points / 1000).toStringAsFixed(1)}K';
    } else {
      return points.toString();
    }
  }

  // Get points for referral level
  int getPointsForLevel(int level) {
    switch (level) {
      case 1:
        return 5;
      case 2:
        return 3;
      case 3:
        return 1;
      default:
        return 0;
    }
  }

  // Clear validation result
  void clearValidationResult() {
    codeValidationResult.value = null;
    lastValidatedCode.value = '';
  }

  /// Refresh all referral and points data (with backend healing)
  Future<void> refreshAllData() async {
    try {
      isLoading.value = true;

      final userId = _authService.user.value?.uid;
      if (userId != null) {
        // Trigger a backend recalculation to heal any unified points discrepancies from source collections
        await _referralService.recalculatePoints(userId);
      }

      // Re-setup listeners to ensure fresh state from Firestore
      _setupReferralListeners();

      // Also refresh the primary points controller to sync the latest unified document
      if (_unifiedPointsController != null) {
        await _unifiedPointsController!.refreshData();
      }

    } catch (e) {
      print('[ERROR] ReferralController: Failed to refresh referral data: $e');
      ToastService.showError('Failed to refresh referral data.');
    } finally {
      isLoading.value = false;
    }
  }

  /// Clear all referral data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] ReferralController: Clearing all referral data...');

      // Clear all reactive variables
      stats.value = null;
      transactions.clear();
      hierarchy.clear();
      isLoading.value = false;
      isValidatingCode.value = false;
      lastValidatedCode.value = '';
      codeValidationResult.value = null;

      print('[SUCCESS] ReferralController: All referral data cleared');
    } catch (e) {
      print('[ERROR] ReferralController: Error clearing data: $e');
    }
  }

  List<String> _parseList(dynamic value) {
    if (value == null) return [];
    if (value is List) return List<String>.from(value);
    return [];
  }

  Map<String, String> _parseMap(dynamic value) {
    if (value == null) return {};
    if (value is Map) return Map<String, String>.from(value);
    return {};
  }

  /// Fetch detailed user data for the referral network with optional limits
  Future<void> fetchNetworkUsers() async {
    final currentStats = stats.value;
    if (currentStats == null) return;

    final network = currentStats.network;
    
    // Get only the UIDs within the current limits for each level
    final level1Uids = network.level1.take(limitLevel1.value).toList();
    final level2Uids = network.level2.take(limitLevel2.value).toList();
    final level3Uids = network.level3.take(limitLevel3.value).toList();

    final allUids = <String>{
      ...level1Uids,
      ...level2Uids,
      ...level3Uids,
    };

    if (allUids.isEmpty) return;


    // We still fetch user docs for optional metadata (e.g. photoURL, referredBy),
    // but names shown in the UI come from referralHierarchy.userNames.
    final uidsToFetch = allUids.where((uid) => !networkUsers.containsKey(uid)).toList();

    if (uidsToFetch.isEmpty) return;

    try {
    
      if (networkUsers.isEmpty) {
        isLoadingNetwork.value = true;
      }

      // Batch fetch users (max 30 per query for whereIn)
      const int batchSize =
          10; // Reduced batch size for smoother 1M-user scalability (less heavy queries)
      for (int i = 0; i < uidsToFetch.length; i += batchSize) {
        final end = (i + batchSize < uidsToFetch.length)
            ? i + batchSize
            : uidsToFetch.length;
        final batchUids = uidsToFetch.sublist(i, end);

        print(
          '[DEBUG] ReferralController: Fetching batch of ${batchUids.length} users...',
        );

        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .where(FieldPath.documentId, whereIn: batchUids)
            .get();

        // Map of users found in this batch
        final foundUids = <String>{};
        for (var doc in snapshot.docs) {
          final user = UserModel.fromFirestore(doc);
          networkUsers[user.uid] = user;
          foundUids.add(user.uid);
        }

        // Backfill hierarchy userNames opportunistically while the user docs still exist,
        // so names remain available after account deletion.
        final missingNames = <String, String>{};
        final missingInvitedBy = <String, String>{};
        for (final uid in foundUids) {
          if ((network.userNames[uid] ?? '').trim().isEmpty) {
            final name = networkUsers[uid]?.displayName;
            if (name != null && name.trim().isNotEmpty) {
              missingNames[uid] = name.trim();
            }
          }

          if ((network.invitedBy[uid] ?? '').trim().isEmpty) {
            final inviter = networkUsers[uid]?.referredBy;
            if (inviter != null && inviter.trim().isNotEmpty) {
              missingInvitedBy[uid] = inviter.trim();
            }
          }
        }

        if (missingNames.isNotEmpty || missingInvitedBy.isNotEmpty) {
          final me = _authService.currentUser?.uid;
          if (me != null) {
            await FirebaseFirestore.instance.collection('referralHierarchy').doc(me).set(
              {
                if (missingNames.isNotEmpty) 'userNames': missingNames,
                if (missingInvitedBy.isNotEmpty) 'invitedBy': missingInvitedBy,
              },
              SetOptions(merge: true),
            );
          }
        }
      }
    } catch (e) {
      print('[ERROR] ReferralController: Failed to fetch network users: $e');
    } finally {
      isLoadingNetwork.value = false;
    }
  }

  /// Get the display name of the person who invited this user
  String? getInviterName(String uid) {
    final statsData = stats.value;
    if (statsData == null) return null;

    // Primary source: mapping stored in current user's referralHierarchy doc.
    final referrerId = statsData.network.invitedBy[uid];
    if (referrerId == null || referrerId.trim().isEmpty) return null;

    // Resolve name from the same hierarchy doc.
    final cachedName = statsData.network.userNames[referrerId];
    if (cachedName != null && cachedName.trim().isNotEmpty) return cachedName;

    // Optional metadata lookup (non-authoritative for names).
    final referrer = networkUsers[referrerId];
    return referrer?.displayName;
  }

  /// Load more users for a specific level
  void loadMore(int level) {
    switch (level) {
      case 1:
        limitLevel1.value += 10;
        break;
      case 2:
        limitLevel2.value += 10;
        break;
      case 3:
        limitLevel3.value += 10;
        break;
    }
    if (useScalableNetwork.value) {
      refreshScalableNetwork();
    } else {
      fetchNetworkUsers();
    }
  }

  /// Reset limit for a specific level back to the initial 5
  void showLess(int level) {
    switch (level) {
      case 1:
        limitLevel1.value = 5;
        break;
      case 2:
        limitLevel2.value = 5;
        break;
      case 3:
        limitLevel3.value = 5;
        break;
    }
    // No need to re-fetch as the data is already in networkUsers map
  }
}


