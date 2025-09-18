import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:get/get.dart';
import '../config/app_config.dart';

class DeepLinkService extends GetxController {
  // App store URLs - Update these with your actual app store URLs
  static const String _androidPlayStoreUrl = AppConfig.androidPlayStoreUrl;
  static const String _iosAppStoreUrl = AppConfig.iosAppStoreUrl;
  
  // Web landing page URL - Update this to point to your hosted landing page
  static const String _webLandingPageUrl = AppConfig.webLandingPageUrl;
  
  // Custom scheme for deep linking
  static const String _customScheme = AppConfig.customScheme;
  
  // Debug logging
  static const bool _enableDebugLogging = true;
  
  void _log(String message) {
    if (_enableDebugLogging) {
      print('[INFO] [DeepLinkService] $message');
    }
  }
  
  @override
  void onInit() {
    super.onInit();
    _log('Service initialized');
    _log('Current platform: $currentPlatform');
    _log('Custom scheme: $_customScheme');
    _log('Web landing page: $_webLandingPageUrl');
    _log('Android Play Store: $_androidPlayStoreUrl');
    _log('iOS App Store: $_iosAppStoreUrl');
  }
  
  /// Generate a smart invite link that works on all platforms
  /// 
  /// This method generates ONE universal web link that is the same for all devices.
  /// When the recipient opens this link, the web landing page will handle
  /// platform detection and redirect to the appropriate app store or open the app.
  /// 
  /// Security: Only includes invite code, not referrer ID
  String generateSmartInviteLink(String referrerId, {String? inviteCode}) {
    _log('Generating secure invite link - Referrer: $referrerId, Code: $inviteCode');
    
    // Generate a single universal web link for ALL platforms
    // Only include invite code for security (no referrer ID in URL)
    // The web landing page (invite.html) will handle client-side platform detection
    // and redirect to the appropriate app store or open the app via custom scheme
    if (inviteCode != null && inviteCode.isNotEmpty) {
      final link = '$_webLandingPageUrl?code=${Uri.encodeComponent(inviteCode)}';
      _log('Generated secure web invite link: $link');
      return link;
    } else {
      // Fallback to basic landing page if no invite code
      _log('No invite code provided, using basic landing page');
      return _webLandingPageUrl;
    }
  }
  
  /// Generate a universal invite link that works on all platforms
  /// 
  /// Security: Only includes invite code, referrer ID is stored securely in database
  String generateUniversalInviteLink(String referrerId, {String? inviteCode}) {
    if (inviteCode != null && inviteCode.isNotEmpty) {
      final link = '$_webLandingPageUrl?code=${Uri.encodeComponent(inviteCode)}';
      _log('Generated secure universal link: $link');
      return link;
    } else {
      _log('No invite code provided, using basic landing page');
      return _webLandingPageUrl;
    }
  }
  
  /// Launch the appropriate app store based on detected OS
  Future<bool> launchAppStore() async {
    _log('Attempting to launch app store for platform: $currentPlatform');
    
    try {
      String url;
      
      if (Platform.isAndroid) {
        url = _androidPlayStoreUrl;
        _log('Launching Android Play Store: $url');
      } else if (Platform.isIOS) {
        url = _iosAppStoreUrl;
        _log('Launching iOS App Store: $url');
      } else {
        // For web or other platforms, show both options
        _log('Platform not mobile, showing app store options');
        return await _showAppStoreOptions();
      }
      
      final success = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      _log('App store launch ${success ? 'successful' : 'failed'}');
      return success;
    } catch (e) {
      _log('Error launching app store: $e');
      return false;
    }
  }
  
  /// Show app store options for web users
  Future<bool> _showAppStoreOptions() async {
    _log('Showing app store options for web users');
    
    try {
      // For web, we'll show both options
      final androidResult = await launchUrl(
        Uri.parse(_androidPlayStoreUrl), 
        mode: LaunchMode.externalApplication
      );
      
      // Also show iOS option
      await launchUrl(
        Uri.parse(_iosAppStoreUrl), 
        mode: LaunchMode.externalApplication
      );
      
      _log('App store options shown - Android: ${androidResult ? 'success' : 'failed'}');
      return androidResult;
    } catch (e) {
      _log('Error showing app store options: $e');
      return false;
    }
  }
  
  /// Launch a URL with proper error handling
  Future<bool> launchUrlSafely(String url) async {
    _log('Attempting to launch URL safely: $url');
    
    try {
      final uri = Uri.parse(url);
      final canLaunch = await canLaunchUrl(uri);
      
      if (!canLaunch) {
        _log('URL cannot be launched: $url');
        return false;
      }
      
      final success = await launchUrl(uri, mode: LaunchMode.externalApplication);
      _log('URL launch ${success ? 'successful' : 'failed'}: $url');
      return success;
    } catch (e) {
      _log('Error launching URL: $e');
      return false;
    }
  }
  
  /// Detect the current platform
  String get currentPlatform {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isWindows) return 'windows';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isLinux) return 'linux';
    return 'unknown';
  }
  
  /// Get the appropriate app store URL for the current platform
  String get appStoreUrl {
    switch (currentPlatform) {
      case 'android':
        return _androidPlayStoreUrl;
      case 'ios':
        return _iosAppStoreUrl;
      default:
        return _androidPlayStoreUrl; // Default fallback
    }
  }
  
  /// Check if the app can handle a specific URL scheme
  Future<bool> canHandleUrl(String url) async {
    _log('Checking if app can handle URL: $url');
    
    try {
      final uri = Uri.parse(url);
      final canHandle = await canLaunchUrl(uri);
      _log('App ${canHandle ? 'can' : 'cannot'} handle URL: $url');
      return canHandle;
    } catch (e) {
      _log('Error checking URL handling: $e');
      return false;
    }
  }
  
  /// Handle incoming deep links (to be called from main.dart)
  void handleIncomingLink(String? link) {
    _log('Handling incoming link: $link');
    
    if (link == null) {
      _log('No link provided');
      return;
    }
    
    try {
      final uri = Uri.parse(link);
      _log('Parsed URI - Scheme: ${uri.scheme}, Host: ${uri.host}, Path: ${uri.path}');
      
      // Handle custom scheme links
      if (uri.scheme == 'fantasyleague') {
        _log('Handling custom scheme link');
        _handleCustomSchemeLink(uri);
      }
      
      // Handle web links
      if (uri.scheme == 'http' || uri.scheme == 'https') {
        _log('Handling web link');
        _handleWebLink(uri);
      }
      
      // Handle other schemes
      if (uri.scheme != 'fantasyleague' && uri.scheme != 'http' && uri.scheme != 'https') {
        _log('Unknown scheme: ${uri.scheme}');
      }
    } catch (e) {
      _log('Error handling incoming link: $e');
    }
  }
  
  /// Handle custom scheme links
  void _handleCustomSchemeLink(Uri uri) {
    final referrerId = uri.host;
    final inviteCode = uri.queryParameters['code'];
    
    _log('Handling custom scheme link - Referrer: $referrerId, Code: $inviteCode');
    
    // TODO: Store the invite data for later use
    // This would typically be stored in a service or controller
    // that handles the registration flow
    
    // For now, just log the data
    Get.snackbar(
      'Deep Link Received',
      'Referrer: $referrerId, Code: $inviteCode',
      duration: const Duration(seconds: 5),
    );
  }
  
  /// Handle web links
  void _handleWebLink(Uri uri) {
    _log('Handling web link - Path: ${uri.path}, Query: ${uri.queryParameters}');
    
    if (uri.path.contains('invite')) {
      final inviteCode = uri.queryParameters['code'];
      
      _log('Handling web invite link - Code: $inviteCode');
      
      // TODO: Store the invite code for later use
      // This would typically be stored in a service or controller
      // that handles the registration flow
      // Note: Referrer ID is no longer in URL, should be looked up from database
      
      // For now, just log the data
      Get.snackbar(
        'Invite Link Received',
        'Invite Code: $inviteCode',
        duration: const Duration(seconds: 5),
      );
    }
  }
  
  /// Test deep linking functionality
  Future<void> testDeepLinking() async {
    _log('Testing secure deep linking functionality');
    
    // Test custom scheme
    final customSchemeUrl = '${_customScheme}test123?code=TEST456';
    _log('Testing custom scheme: $customSchemeUrl');
    
    final canHandleCustom = await canHandleUrl(customSchemeUrl);
    _log('Custom scheme can be handled: $canHandleCustom');
    
    // Test web link (now only with code parameter)
    final webUrl = '$_webLandingPageUrl?code=TEST456';
    _log('Testing secure web link: $webUrl');
    
    final canHandleWeb = await canHandleUrl(webUrl);
    _log('Web link can be handled: $canHandleWeb');
    
    // Test app store URLs
    _log('Testing app store URLs');
    final androidCanHandle = await canHandleUrl(_androidPlayStoreUrl);
    final iosCanHandle = await canHandleUrl(_iosAppStoreUrl);
    
    _log('Android Play Store can be handled: $androidCanHandle');
    _log('iOS App Store can be handled: $iosCanHandle');
  }
}
