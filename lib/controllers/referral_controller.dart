import 'package:get/get.dart';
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
  final RxBool useUnifiedPoints = true.obs; // Flag to enable/disable unified points integration

  final Rx<ReferralStatsModel?> stats = Rx<ReferralStatsModel?>(null);
  final RxList<PointsTransactionModel> transactions = <PointsTransactionModel>[].obs;
  final RxMap<String, dynamic> hierarchy = <String, dynamic>{}.obs;
  final RxBool isLoading = false.obs;
  final RxBool isValidatingCode = false.obs;
  final RxString lastValidatedCode = ''.obs;
  final Rx<Map<String, dynamic>?> codeValidationResult = Rx<Map<String, dynamic>?>(null);

  @override
  void onInit() {
    super.onInit();
    // Initialize services properly
    try {
      _referralService = Get.find<ReferralService>();
      _authService = Get.find<AuthService>();
      
      // Initialize unified points controller
      _initializeUnifiedPointsController();
      
      // Load referral stats when controller initializes (only if user is signed in)
      // Use a small delay to ensure all services are fully initialized
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_authService.isSignedIn) {
          loadReferralStats();
        }
      });
    } catch (e) {
      // Log error but don't crash - services might not be ready yet
      print('ReferralController initialization warning: $e');
    }
  }

  /// Initialize unified points controller
  void _initializeUnifiedPointsController() {
    try {
      _unifiedPointsController = Get.find<UnifiedPointsController>();
      print('[SUCCESS] ReferralController: UnifiedPointsController found');
      print('[DEBUG] ReferralController: UnifiedPointsController hasUserPoints = ${_unifiedPointsController!.hasUserPoints}');
    } catch (e) {
      print('[INFO] ReferralController: UnifiedPointsController not available yet: $e');
    }
  }

  // ============================================================================
  // UNIFIED POINTS INTEGRATION METHODS
  // ============================================================================

  /// Calculate referral-specific points from unified data
  int _calculateReferralPointsFromUnifiedData(Map<String, dynamic> unifiedData) {
    try {
      // Get referral points from the breakdown
      final breakdown = unifiedData['breakdown'] as Map<String, dynamic>?;
      if (breakdown == null) return 0;
      
      // Only use the direct referral points from breakdown
      // This is the most accurate source for referral points
      final referralPoints = (breakdown['referralPoints'] ?? 0) as int;
      
      print('[INFO] ReferralController: Calculated referral points: $referralPoints');
      print('[INFO] ReferralController: Breakdown data: $breakdown');
      
      return referralPoints;
    } catch (e) {
      print('[ERROR] ReferralController: Failed to calculate referral points: $e');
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
        .where((transaction) => 
          transaction.source == 'referralPoints' ||
          (transaction.metadata['description']?.toString().toLowerCase().contains('referral') ?? false)
        )
        .map((transaction) => transaction.toMap())
        .toList();
    
    print('[INFO] ReferralController: Found ${referralTransactions.length} referral transactions');
    for (final transaction in referralTransactions) {
      print('[DEBUG] ReferralController: Referral transaction: ${transaction['source']} - ${transaction['points']} points');
    }
    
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

  bool _isLoadingReferralStats = false;
  DateTime? _lastReferralStatsLoad;
  
  // Load user's referral statistics (enhanced with unified points)
  Future<void> loadReferralStats() async {
    if (_authService.currentUser == null) return;
    
    // Prevent multiple simultaneous calls
    if (_isLoadingReferralStats) {
      print('[DEBUG] ReferralController: Already loading referral stats, skipping');
      return;
    }
    
    // Debounce: Don't load more than once every 30 seconds
    final now = DateTime.now();
    if (_lastReferralStatsLoad != null) {
      final timeSinceLastLoad = now.difference(_lastReferralStatsLoad!);
      if (timeSinceLastLoad.inSeconds < 30) {
        print('[DEBUG] ReferralController: Referral stats load debounced (last load ${timeSinceLastLoad.inSeconds}s ago)');
        return;
      }
    }

    try {
      _isLoadingReferralStats = true;
      _lastReferralStatsLoad = now;
      isLoading.value = true;
      
      // Try to reinitialize unified points controller if not available
      if (_unifiedPointsController == null) {
        print('[DEBUG] ReferralController: Reinitializing UnifiedPointsController...');
        _initializeUnifiedPointsController();
      }
      
      // Try to get unified points data first
      print('[DEBUG] ReferralController: Checking unified points availability...');
      print('[DEBUG] ReferralController: useUnifiedPoints.value = ${useUnifiedPoints.value}');
      print('[DEBUG] ReferralController: _unifiedPointsController != null = ${_unifiedPointsController != null}');
      if (_unifiedPointsController != null) {
        print('[DEBUG] ReferralController: _unifiedPointsController!.hasUserPoints = ${_unifiedPointsController!.hasUserPoints}');
        print('[DEBUG] ReferralController: currentUserPoints = ${_unifiedPointsController!.currentUserPoints}');
      }
      print('[DEBUG] ReferralController: hasUnifiedPointsData = ${hasUnifiedPointsData}');
      
      if (hasUnifiedPointsData) {
        print('[INFO] ReferralController: Using unified points data for referral stats');
        final unifiedData = getUnifiedPointsData();
        if (unifiedData != null) {
          // Create enhanced referral stats with unified points data
          final enhancedStats = await _createEnhancedReferralStats(unifiedData);
          stats.value = enhancedStats;
          return;
        }
      }
      
      // Fallback to legacy referral system
      print('[INFO] ReferralController: Using legacy referral system');
      final result = await _referralService.getReferralStats(_authService.currentUser!.uid);
      if (result != null) {
        stats.value = result;
      } else {
        // User not found in referral system, try to register them
        print('User not found in referral system, attempting to register...');
        final registrationSuccess = await ensureUserInReferralSystem();
        if (registrationSuccess) {
          // Try to load stats again
          final retryResult = await _referralService.getReferralStats(_authService.currentUser!.uid);
          if (retryResult != null) {
            stats.value = retryResult;
          }
        }
      }
    } finally {
      isLoading.value = false;
      _isLoadingReferralStats = false;
    }
  }

  /// Create enhanced referral stats using unified points data
  Future<ReferralStatsModel> _createEnhancedReferralStats(Map<String, dynamic> unifiedData) async {
    try {
      // Get legacy referral data for hierarchy and invite codes
      final legacyResult = await _referralService.getReferralStats(_authService.currentUser!.uid);
      
      // Get unified referral transactions (filtered to only referral-related)
      final unifiedTransactions = getUnifiedReferralTransactions();
      
      // Convert unified transactions to legacy format
      final convertedTransactions = unifiedTransactions.map((transaction) => 
        PointsTransactionModel.fromMap(transaction)
      ).toList();

      // Calculate referral-specific points from unified data
      final referralPoints = _calculateReferralPointsFromUnifiedData(unifiedData);

      // Create enhanced stats combining unified points with legacy referral data
      return ReferralStatsModel(
        totalPoints: referralPoints, // Only referral points, not total points
        totalReferrals: legacyResult?.totalReferrals ?? 0,
        inviteCode: legacyResult?.inviteCode,
        inviteLink: legacyResult?.inviteLink,
        referralLevel: legacyResult?.referralLevel ?? 0,
        hasReceivedTeamDraftingPoints: legacyResult?.hasReceivedTeamDraftingPoints ?? false,
        network: legacyResult?.network ?? ReferralNetworkModel(level1: 0, level2: 0, level3: 0, total: 0),
        recentReferrals: legacyResult?.recentReferrals ?? [],
        recentTransactions: convertedTransactions,
      );
    } catch (e) {
      print('[ERROR] ReferralController: Failed to create enhanced referral stats: $e');
      // Return basic stats with referral points only
      return ReferralStatsModel(
        totalPoints: 0, // Default to 0 if we can't calculate referral points
        totalReferrals: 0,
        referralLevel: 0,
        network: ReferralNetworkModel(level1: 0, level2: 0, level3: 0, total: 0),
        recentReferrals: [],
        recentTransactions: [],
      );
    }
  }

  // Ensure user is registered in referral system
  Future<bool> ensureUserInReferralSystem() async {
    if (_authService.currentUser == null) {
      print('No current user available for referral system registration');
      return false;
    }

    try {
      print('Attempting to register user ${_authService.currentUser!.uid} in referral system');
      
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
      if (e.toString().contains('Unauthorized') || e.toString().contains('Invalid token')) {
        print('Authentication issue detected. User may need to re-authenticate.');
      }
      return false;
    }
  }

  // Load user's referral network
  Future<void> loadReferralHierarchy() async {
    if (_authService.currentUser == null) return;

    try {
      isLoading.value = true;
      final result = await _referralService.getReferralHierarchy(_authService.currentUser!.uid);
      if (result.isNotEmpty) {
        hierarchy.value = result;
      } else {
        // User not found in referral system, try to register them
        print('User not found in referral system, attempting to register...');
        final registrationSuccess = await ensureUserInReferralSystem();
        if (registrationSuccess) {
          // Try to load hierarchy again
          final retryResult = await _referralService.getReferralHierarchy(_authService.currentUser!.uid);
          if (retryResult.isNotEmpty) {
            hierarchy.value = retryResult;
          }
        }
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Load points transaction history
  Future<void> loadPointsTransactions({bool refresh = false}) async {
    if (_authService.currentUser == null) return;

    try {
      if (refresh) {
        isLoading.value = true;
      }

      final result = await _referralService.getPointsTransactions(
        _authService.currentUser!.uid,
        limit: 50,
      );
      
      if (result.isNotEmpty) {
        transactions.assignAll(result);
      } else {
        // User not found in referral system, try to register them
        print('User not found in referral system, attempting to register...');
        final registrationSuccess = await ensureUserInReferralSystem();
        if (registrationSuccess) {
          // Try to load transactions again
          final retryResult = await _referralService.getPointsTransactions(
            _authService.currentUser!.uid,
            limit: 50,
          );
          if (retryResult.isNotEmpty) {
            transactions.assignAll(retryResult);
          }
        }
      }
    } finally {
      if (refresh) {
        isLoading.value = false;
      }
    }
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
      
      final result = await _referralService.validateInviteCodePublic(code.toUpperCase());
      codeValidationResult.value = result;
      
      if (result['valid'] == true) {
        final referrer = result['referrer'];
        if (referrer != null) {
          ToastService.showSuccess('Valid code! Invite from ${referrer['displayName']}.');
        }
        return true;
      } else {
        ToastService.showError(result['error'] ?? 'This invite code is not valid.');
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
      
      final result = await _referralService.validateInviteCode(code.toUpperCase());
      codeValidationResult.value = result;
      
      if (result['valid'] == true) {
        final referrer = result['referrer'];
        if (referrer != null) {
          ToastService.showSuccess('Valid code! Invite from ${referrer['displayName']}.');
        }
        return true;
      } else {
        ToastService.showError(result['error'] ?? 'This invite code is not valid.');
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
            customMessage: 'Join me on Fantasy League!',
          );
        } else {
          // User not available, show error
          ToastService.showError('User not available for sharing.');
          print('Error: User not available for sharing invite link');
        }
      } catch (e) {
        print('Error using smart invite service: $e');
        ToastService.showError('Failed to share invite link. Please try again.');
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
    
    final shareMessage = 'Join me on Fantasy League!\n\n'
        'Invite Code: ${stats.inviteCode}\n\n'
        'Download the app:\n'
        'Android: $androidPlayStoreUrl\n'
        'iOS: $iosAppStoreUrl\n\n'
        'Enter this code when signing up to get bonus points!';

    Share.share(
      shareMessage,
      subject: 'Join Fantasy League with my invite code!',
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
    return await _referralService.isUserRegisteredInReferralSystem(_authService.currentUser!.uid);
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
    await Future.wait([
      loadReferralStats(),
      loadPointsTransactions(refresh: true),
      loadReferralHierarchy(),
    ]);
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
}
