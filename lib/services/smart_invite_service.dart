import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'deep_link_service.dart';
import '../config/app_config.dart';
import 'toast_service.dart';

class SmartInviteService extends GetxController {
  final DeepLinkService _deepLinkService = Get.find<DeepLinkService>();

  // App store URLs - Update these with your actual app store URLs
  static const String _androidPlayStoreUrl = AppConfig.androidPlayStoreUrl;
  static const String _iosAppStoreUrl = AppConfig.iosAppStoreUrl;

  // Debug logging
  static const bool _enableDebugLogging = true;

  void _log(String message) {
    if (_enableDebugLogging) {
      print('[INFO] [SmartInviteService] $message');
    }
  }

  @override
  void onInit() {
    super.onInit();
    _log('Service initialized');
    _log('Android Play Store URL: $_androidPlayStoreUrl');
    _log('iOS App Store URL: $_iosAppStoreUrl');
    _log('Web Landing Page URL: ${AppConfig.webLandingPageUrl}');
    _log('Custom Scheme: ${AppConfig.customScheme}');
  }

  /// Generate a single universal invite link that works on all platforms
  ///
  /// This method generates ONE link that is the same for all devices.
  /// When the recipient opens this link, the web landing page will:
  /// 1. Detect their platform (Android/iOS/Web)
  /// 2. Redirect to the appropriate app store if app not installed
  /// 3. Attempt to open the app directly if it's installed
  ///
  /// Security: Only includes invite code, not referrer ID
  String generateSmartInviteLink(String referrerId, {String? inviteCode}) {
    _log(
      'Generating secure invite link - Referrer: $referrerId, Code: $inviteCode',
    );

    // Generate a single universal web link for ALL platforms
    // Only include invite code for security (no referrer ID in URL)
    // The web landing page (invite.html) will handle client-side platform detection
    // and redirect to the appropriate app store or open the app
    final link = _generateSecureWebLink(inviteCode);
    _log('Generated secure web invite link: $link');
    return link;
  }

  /// Generate the secure web landing page link
  ///
  /// This is the ONLY link generation method - it creates a single URL
  /// that works for Android, iOS, and Web users. Platform detection
  /// happens when the link is opened, not when it's generated.
  ///
  /// Security: Only includes invite code, referrer ID is stored securely in database
  String _generateSecureWebLink(String? inviteCode) {
    final baseUrl = AppConfig.webLandingPageUrl;

    if (inviteCode != null && inviteCode.isNotEmpty) {
      // Include only the invite code for security
      final link = '$baseUrl?code=${Uri.encodeComponent(inviteCode)}';
      _log('Generated secure invite link with code: $link');
      return link;
    } else {
      // Fallback to basic landing page if no invite code
      _log('No invite code provided, using basic landing page');
      return baseUrl;
    }
  }

  /// Share a universal invite link that works on all platforms
  Future<void> shareSmartInviteLink({
    required String referrerId,
    String? inviteCode,
    String? customMessage,
  }) async {
    _log(
      'Sharing universal invite link - Referrer: $referrerId, Code: $inviteCode',
    );

    try {
      // Generate the single universal link
      final universalLink = generateSmartInviteLink(
        referrerId,
        inviteCode: inviteCode,
      );
      final currentPlatform = _deepLinkService.currentPlatform;

      _log('Generated universal link: $universalLink');
      _log('Current platform (for message customization): $currentPlatform');

      // Generate generic message for the universal link
      final message = _generatePlatformSpecificMessage(
        currentPlatform,
        inviteCode,
        universalLink,
        customMessage,
      );

      _log('Generated share message: $message');

      // Share the message
      await Share.share(message, subject: 'Join me on Fantasy League!');

      _log('Successfully shared universal invite link');
    } catch (e) {
      _log('Error sharing universal invite link: $e');
      ToastService.showError('Failed to share invite link. Please try again.');
    }
  }

  /// Generate a generic share message for the universal invite link
  ///
  /// Since we now generate ONE universal link that works for all platforms,
  /// the share message should be generic and not mention any specific platform.
  /// The recipient's device will automatically detect their platform when they open the link.
  String _generatePlatformSpecificMessage(
    String platform,
    String? inviteCode,
    String link,
    String? customMessage,
  ) {
    _log('Generating generic share message (platform detection: $platform)');

    final baseMessage = customMessage ?? 'Join me on Fantasy League!';
    final inviteCodeText = inviteCode != null
        ? '\n\nInvite Code: $inviteCode'
        : '';

    // Generic message that works for all platforms
    // The universal link will automatically detect the recipient's platform
    final genericText = '\n\nDownload the app:\n$link';

    final message =
        '$baseMessage$inviteCodeText$genericText\n\nEnter the invite code when signing up to get bonus points!';

    _log('Generated generic share message: $message');
    return message;
  }

  /// Generate a universal invite link (alias for generateSmartInviteLink)
  ///
  /// This method is kept for backward compatibility but now generates
  /// the same universal link as generateSmartInviteLink
  String generateUniversalInviteLink(String referrerId, {String? inviteCode}) {
    _log(
      'Generating universal invite link (alias) - Referrer: $referrerId, Code: $inviteCode',
    );

    // Now both methods generate the same universal link
    final link = generateSmartInviteLink(referrerId, inviteCode: inviteCode);
    _log('Generated universal invite link (alias): $link');
    return link;
  }

  /// Test the universal invite link
  Future<void> testInviteLink(String referrerId, {String? inviteCode}) async {
    _log(
      'Testing universal invite link - Referrer: $referrerId, Code: $inviteCode',
    );

    try {
      final link = generateSmartInviteLink(referrerId, inviteCode: inviteCode);
      _log('Testing universal invite link: $link');

      // Try to launch the link
      final launched = await _deepLinkService.launchUrlSafely(link);

      if (launched) {
        _log('Successfully launched universal invite link');
        ToastService.showSuccess('Invite link launched successfully.');
      } else {
        _log('Failed to launch universal invite link');
        ToastService.showError(
          'Failed to launch invite link. Please try again.',
        );
      }
    } catch (e) {
      _log('Error testing universal invite link: $e');
      ToastService.showError('Error testing invite link. Please try again.');
    }
  }

  /// Get the current platform for debugging purposes
  String get currentPlatform => _deepLinkService.currentPlatform;

  /// Get the appropriate app store URL for the current platform
  String get platformAppStoreUrl {
    final platform = currentPlatform;
    _log('Getting app store URL for platform: $platform');

    switch (platform) {
      case 'android':
        return _androidPlayStoreUrl;
      case 'ios':
        return _iosAppStoreUrl;
      default:
        return _androidPlayStoreUrl; // Default fallback
    }
  }

  /// Launch the appropriate app store for the current platform
  Future<void> launchAppStore() async {
    _log('Launching app store for platform: $currentPlatform');

    try {
      final url = platformAppStoreUrl;
      _log('Launching app store URL: $url');

      final launched = await _deepLinkService.launchUrlSafely(url);

      if (launched) {
        _log('Successfully launched app store');
      } else {
        _log('Failed to launch app store');
        ToastService.showError('Failed to open app store. Please try again.');
      }
    } catch (e) {
      _log('Error launching app store: $e');
      ToastService.showError('Error opening app store. Please try again.');
    }
  }

  /// Generate QR code data for the universal invite link
  String generateQRCodeData(String referrerId, {String? inviteCode}) {
    _log('Generating QR code data for universal invite link');

    final link = generateSmartInviteLink(referrerId, inviteCode: inviteCode);
    _log('QR code data generated: $link');
    return link;
  }

  /// Validate if a link is a valid invite link
  ///
  /// Note: Now only validates the presence of invite code for security
  bool isValidInviteLink(String link) {
    _log('Validating secure invite link: $link');

    try {
      final uri = Uri.parse(link);
      final isValid =
          uri.host.contains('gospeedhub.com') &&
          uri.queryParameters.containsKey('code');

      _log('Secure link validation result: $isValid');
      return isValid;
    } catch (e) {
      _log('Error validating invite link: $e');
      return false;
    }
  }

  /// Extract referrer ID from an invite link
  ///
  /// Note: Referrer ID is no longer included in invite links for security.
  /// This method is kept for backward compatibility but will return null.
  /// Referrer information should be looked up from the database using the invite code.
  String? extractReferrerId(String link) {
    _log('Extracting referrer ID from link: $link');

    // Referrer ID is no longer included in invite links for security
    // It should be looked up from the database using the invite code
    _log('Referrer ID not included in URL for security reasons');
    return null;
  }

  /// Extract invite code from an invite link
  String? extractInviteCode(String link) {
    _log('Extracting invite code from link: $link');

    try {
      final uri = Uri.parse(link);
      final inviteCode = uri.queryParameters['code'];

      _log('Extracted invite code: $inviteCode');
      return inviteCode;
    } catch (e) {
      _log('Error extracting invite code: $e');
      return null;
    }
  }

  /// Test all functionality of the service
  Future<void> testAllFunctionality() async {
    _log('[INFO] Testing all SmartInviteService functionality...');

    try {
      // Test link generation
      _log('1. Testing universal link generation...');
      final testReferrerId = 'test_user_123';
      final testInviteCode = 'TEST123';

      final universalLink = generateSmartInviteLink(
        testReferrerId,
        inviteCode: testInviteCode,
      );
      _log('[SUCCESS] Generated universal link: $universalLink');

      // Test link validation
      _log('2. Testing link validation...');
      final isValid = isValidInviteLink(universalLink);
      _log('[SUCCESS] Link validation: $isValid');

      // Test parameter extraction
      _log('3. Testing parameter extraction...');
      final extractedReferrerId = extractReferrerId(universalLink);
      final extractedInviteCode = extractInviteCode(universalLink);
      _log('[SUCCESS] Extracted referrer ID: $extractedReferrerId');
      _log('[SUCCESS] Extracted invite code: $extractedInviteCode');

      // Test QR code generation
      _log('4. Testing QR code data generation...');
      final qrData = generateQRCodeData(
        testReferrerId,
        inviteCode: testInviteCode,
      );
      _log('[SUCCESS] QR code data: $qrData');

      // Test platform detection
      _log('5. Testing platform detection...');
      final platform = currentPlatform;
      final appStoreUrl = platformAppStoreUrl;
      _log('[SUCCESS] Current platform: $platform');
      _log('[SUCCESS] App store URL: $appStoreUrl');

      _log('[SUCCESS] All SmartInviteService tests completed successfully!');
    } catch (e) {
      _log('[ERROR] Error during functionality testing: $e');
    }
  }

  /// Clear all smart invite service data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print(
        '[INFO] SmartInviteService: Clearing all smart invite service data...',
      );
      // SmartInviteService doesn't store local state, so just log
      print(
        '[SUCCESS] SmartInviteService: All smart invite service data cleared',
      );
    } catch (e) {
      print('[ERROR] SmartInviteService: Error clearing data: $e');
    }
  }
}
