import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import '../models/referral_stats_model.dart';
import '../models/points_transaction_model.dart';
import '../services/referral_service.dart';
import '../services/auth_service.dart';
import '../services/smart_invite_service.dart'; // Added import for SmartInviteService

class ReferralController extends GetxController {
  late final ReferralService _referralService;
  late final AuthService _authService;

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

  // Load user's referral statistics
  Future<void> loadReferralStats() async {
    if (_authService.currentUser == null) return;

    try {
      isLoading.value = true;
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
      if (result != null) {
        hierarchy.value = result;
      } else {
        // User not found in referral system, try to register them
        print('User not found in referral system, attempting to register...');
        final registrationSuccess = await ensureUserInReferralSystem();
        if (registrationSuccess) {
          // Try to load hierarchy again
          final retryResult = await _referralService.getReferralHierarchy(_authService.currentUser!.uid);
          if (retryResult != null) {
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
      Get.snackbar('Invalid Code', 'Invite code must be 8 characters long');
      return false;
    }

    try {
      isValidatingCode.value = true;
      lastValidatedCode.value = code.toUpperCase();
      
      final result = await _referralService.validateInviteCodePublic(code.toUpperCase());
      codeValidationResult.value = result;
      
      if (result != null && result['valid'] == true) {
        final referrer = result['referrer'];
        if (referrer != null) {
          Get.snackbar(
            'Valid Code!', 
            'Invite from ${referrer['displayName']}',
            duration: const Duration(seconds: 3),
          );
        }
        return true;
      } else {
        Get.snackbar('Invalid Code', result?['error'] ?? 'This invite code is not valid');
        return false;
      }
    } finally {
      isValidatingCode.value = false;
    }
  }

  // Validate invite code (authenticated - for additional security)
  Future<bool> validateInviteCode(String code) async {
    if (code.isEmpty || code.length != 8) {
      Get.snackbar('Invalid Code', 'Invite code must be 8 characters long');
      return false;
    }

    try {
      isValidatingCode.value = true;
      lastValidatedCode.value = code.toUpperCase();
      
      final result = await _referralService.validateInviteCode(code.toUpperCase());
      codeValidationResult.value = result;
      
      if (result != null && result['valid'] == true) {
        final referrer = result['referrer'];
        if (referrer != null) {
          Get.snackbar(
            'Valid Code!', 
            'Invite from ${referrer['displayName']}',
            duration: const Duration(seconds: 3),
          );
        }
        return true;
      } else {
        Get.snackbar('Invalid Code', result?['error'] ?? 'This invite code is not valid');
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
        
        Get.snackbar(
          'Welcome!', 
          referralCode != null 
            ? 'Registration successful! You\'ve been referred and points have been awarded.'
            : 'Registration successful! Your invite code: ${result['inviteCode']}',
          duration: const Duration(seconds: 5),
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
          Get.snackbar('Error', 'User not available for sharing');
          print('Error: User not available for sharing invite link');
        }
      } catch (e) {
        print('Error using smart invite service: $e');
        Get.snackbar('Error', 'Failed to share invite link: $e');
      }
    } else {
      Get.snackbar('Error', 'Invite link not available');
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
      if (result != null) {
        // Reload stats to get the new code
        await loadReferralStats();
        
        Get.snackbar(
          'Success!', 
          'New invite code generated: ${result['inviteCode']}',
          duration: const Duration(seconds: 3),
        );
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
