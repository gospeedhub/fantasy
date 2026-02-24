import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:get/get.dart';
import '../models/referral_model.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';
import '../services/referral_service.dart';
import '../services/auth_service.dart';
import '../services/smart_invite_service.dart';
import '../services/toast_service.dart';
import '../controllers/unified_points_controller.dart';
import '../models/unified_points_model.dart';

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

      // Only use the direct referral points from breakdown
      // This is the most accurate source for referral points
      final referralPoints = (breakdown['referralPoints'] ?? 0) as int;

      print(
        '[INFO] ReferralController: Calculated referral points: $referralPoints',
      );
      print('[INFO] ReferralController: Breakdown data: $breakdown');

      return referralPoints;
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
        _checkAndRegisterIfNeeded(doc); // Auto-heal if invite code missing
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

  void _checkAndRegisterIfNeeded(DocumentSnapshot<Map<String, dynamic>> doc) {
    // If user exists but has no invite code, trigger legacy registration once
    if (doc.exists && doc.data()?['inviteCode'] == null) {
      ensureUserInReferralSystem();
    }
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
        recentTransactions = unifiedTrans
            .map((t) => PointsTransactionModel.fromMap(t))
            .toList();
      }

      // Update the reactive list for UI
      transactions.assignAll(recentTransactions);

      stats.value = ReferralStatsModel(
        totalPoints: totalPoints,
        totalReferrals: (userData['totalReferrals'] as int?) ?? 0,
        inviteCode: userData['inviteCode'] as String?,
        inviteLink: userData['inviteLink'] as String?,
        referralLevel: (userData['referralLevel'] as int?) ?? 0,
        hasReceivedTeamDraftingPoints:
            (userData['hasReceivedTeamDraftingPoints'] as bool?) ?? false,
        network: ReferralNetworkModel(
          level1: _parseCount(hierarchyData['level1']),
          level2: _parseCount(hierarchyData['level2']),
          level3: _parseCount(hierarchyData['level3']),
          total:
              _parseCount(hierarchyData['level1']) +
              _parseCount(hierarchyData['level2']) +
              _parseCount(hierarchyData['level3']),
        ),
        recentReferrals: _recentReferrals,
        recentTransactions: recentTransactions,
      );
    } catch (e) {
      print('Error updating referral stats: $e');
    }
  }

  // Load user's referral statistics (Legacy method kept as placeholder/noop if called externally, or repurposed to ensure listeners are active)
  Future<void> loadReferralStats() async {
    if (_subscriptions.isEmpty) {
      _setupReferralListeners();
    }
  }

  // Ensure user is registered in referral system
  Future<bool> ensureUserInReferralSystem() async {
    if (_authService.currentUser == null) {
      print('No current user available for referral system registration');
      return false;
    }

    try {
      print(
        'Attempting to register user ${_authService.currentUser!.uid} in referral system',
      );

      // Wait a bit for authentication to be fully ready
      await Future.delayed(const Duration(milliseconds: 500));

      // Refresh the user to ensure we have the latest token
      await _authService.refreshCurrentUser();

      final result = await _referralService.registerWithReferral(
        displayName: _authService.currentUser!.displayName ?? 'User',
        referralCode: null, // No referral code for existing users
      );

      if (result != null) {
        print('Successfully registered existing user in referral system');
        return true;
      } else {
        print('Referral service returned null result');
        return false;
      }
    } catch (e) {
      print('Failed to register existing user in referral system: $e');
      // Try to get more details about the error
      if (e.toString().contains('Unauthorized') ||
          e.toString().contains('Invalid token')) {
        print(
          'Authentication issue detected. User may need to re-authenticate.',
        );
      }
      return false;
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
        final referrer = result['referrer'];
        if (referrer != null) {
          ToastService.showSuccess(
            'Valid code! Invite from ${referrer['displayName']}.',
          );
        }
        return true;
      } else {
        ToastService.showError(
          result['error'] ?? 'This invite code is not valid.',
        );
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
        final referrer = result['referrer'];
        if (referrer != null) {
          ToastService.showSuccess(
            'Valid code! Invite from ${referrer['displayName']}.',
          );
        }
        return true;
      } else {
        ToastService.showError(
          result['error'] ?? 'This invite code is not valid.',
        );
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

        ToastService.showSuccess(
          referralCode != null
              ? 'Registration successful! You\'ve been referred and points have been awarded.'
              : 'Registration successful! Your invite code: ${result['inviteCode']}',
        );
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
    if (currentStats?.inviteLink != null) {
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
          'Failed to share invite link. Please try again.',
        );
      }
    } else {
      ToastService.showError('Invite link not available.');
    }
  }

  // TODO: Fallback invite sharing method - COMMENTED OUT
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

  // Refresh all data
  Future<void> refreshAllData() async {
    print('ReferralController: Forcing data refresh...');
    _setupReferralListeners();
    // Simulate a short delay for UX if data is already cached
    if (!isLoading.value) {
      isLoading.value = true;
      await Future.delayed(const Duration(milliseconds: 800));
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

  int _parseCount(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is List) return value.length;
    return 0;
  }
}
