import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:android_play_install_referrer/android_play_install_referrer.dart';
import '../config/app_config.dart';
import 'referral_service.dart';

class DeepLinkService extends GetxController {
  static const String _androidPlayStoreUrl = AppConfig.androidPlayStoreUrl;
  static String get _webBaseUrl => AppConfig.dynamicBaseUrl;
  static const String _customScheme = AppConfig.customScheme;
  static const bool _enableDebugLogging = true;
  static const String _storageKey = 'pending_invite_code';
  static const String _inviterDataKey = 'pending_inviter_data';

  final GetStorage _storage;
  
  DeepLinkService({GetStorage? storage}) : _storage = storage ?? GetStorage();

  /// Pending deep link code
  final RxnString pendingInviteCode = RxnString(null);

  /// Pending inviter data (name, photo, etc.)
  final Rxn<Map<String, dynamic>> inviterData = Rxn<Map<String, dynamic>>(null);

  /// Get inviter display name
  String get inviterName => inviterData.value?['displayName'] ?? 'Someone';

  void _log(String message) {
    if (_enableDebugLogging) {
      debugPrint('[INFO] [DeepLinkService] $message');
    }
  }

  @override
  void onInit() {
    super.onInit();
    _log('Service initialized');
    _restorePersistedCode();
    _captureWebUrlCode();
    _captureInstallReferrer();

    // Auto-fetch inviter data if code exists but data doesn't
    if (pendingInviteCode.value != null && inviterData.value == null) {
      fetchInviterDataIfPending();
    }
  }

  /// Fetch inviter data if there's a pending code
  Future<void> fetchInviterDataIfPending() async {
    final code = pendingInviteCode.value;
    if (code == null || code.isEmpty) return;

    try {
      _log('Fetching inviter data for code: $code');
      // Using ReferralService via Get.find
      final ReferralService referralService = Get.find<ReferralService>();
      final result = await referralService.validateInviteCodePublic(code);
      
      if (result['valid'] == true && result['referrer'] != null) {
        final data = Map<String, dynamic>.from(result['referrer']);
        inviterData.value = data;
        _storage.write(_inviterDataKey, data);
        _log('Inviter data fetched and persisted: ${data['displayName']}');
      } else {
        _log('Inviter validation failed or no referrer found');
      }
    } catch (e) {
      _log('Error fetching inviter data: $e');
    }
  }

  /// Persistence restoration
  void _restorePersistedCode() {
    final stored = _storage.read<String>(_storageKey);
    if (stored != null && stored.isNotEmpty) {
      pendingInviteCode.value = stored;
      _log('Restored persisted invite code: $stored');

      // Also restore inviter data
      final storedData = _storage.read<dynamic>(_inviterDataKey);
      if (storedData != null) {
        try {
          inviterData.value = Map<String, dynamic>.from(storedData);
          _log('Restored persisted inviter data: ${inviterData.value?['displayName']}');
        } catch (e) {
          _log('Error restoring inviter data: $e');
        }
      }
    }
  }

  /// Web URL code capture
  void _captureWebUrlCode() {
    if (!kIsWeb) return;
    try {
      final uri = Uri.base;
      final code = uri.queryParameters['code'];
      if (code != null && code.isNotEmpty) {
        _log('Captured invite code from web URL: $code');
        _persistCode(code);
      }
    } catch (e) {
      _log('Error capturing web URL code: $e');
    }
  }

  /// Play Referrer code capture
  Future<void> _captureInstallReferrer() async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      _log('Checking Play Install Referrer...');
      final ReferrerDetails? details = await AndroidPlayInstallReferrer.installReferrer;
      
      if (details != null && details.installReferrer != null) {
        _log('Raw referrer string: ${details.installReferrer}');
        
        // Expected format: ...&referrer=invite_code_ABC123...
        final String rawReferrer = details.installReferrer!;
        if (rawReferrer.contains('invite_code_')) {
          final parts = rawReferrer.split('invite_code_');
          if (parts.length > 1) {
            // Take the part after invite_code_ and stop at next parameter if any
            final potentialCode = parts[1].split('&')[0];
            if (potentialCode.isNotEmpty) {
              _log('Captured invite code from Play Store: $potentialCode');
              _persistCode(potentialCode);
            }
          }
        }
      }
    } catch (e) {
      _log('Error capturing install referrer: $e');
    }
  }

  /// Code persistence
  void _persistCode(String code) {
    if (pendingInviteCode.value == code) return;
    pendingInviteCode.value = code;
    _storage.write(_storageKey, code);
    _log('Invite code persisted: $code');
    
    // Trigger data fetch for the new code
    fetchInviterDataIfPending();
  }

  /// Consume pending code (removes from storage)
  String? consumePendingInviteCode() {
    final code = pendingInviteCode.value;
    if (code != null) {
      _log('Consuming pending invite code: $code');
      pendingInviteCode.value = null;
      inviterData.value = null;
      _storage.remove(_storageKey);
      _storage.remove(_inviterDataKey);
    }
    return code;
  }

  /// Peek pending code (does NOT remove from storage)
  String? peekPendingInviteCode() {
    return pendingInviteCode.value;
  }

  /// Store redirection
  Future<bool> launchAppStore() async {
    _log('Attempting to launch app store for platform: $currentPlatform');
    try {
      String url;
      if (!kIsWeb && Platform.isAndroid) {
        url = _androidPlayStoreUrl;
      } else {
        url = _androidPlayStoreUrl;
      }
      final success = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      _log('App store launch ${success ? 'successful' : 'failed'}');
      return success;
    } catch (e) {
      _log('Error launching app store: $e');
      return false;
    }
  }

  /// Safe URL launch
  Future<bool> launchUrlSafely(String url) async {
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

  /// Platform detection
  String get currentPlatform {
    if (kIsWeb) return 'web';
    try {
      if (Platform.isAndroid) return 'android';
      if (Platform.isIOS) return 'ios';
      if (Platform.isWindows) return 'windows';
      if (Platform.isMacOS) return 'macos';
      if (Platform.isLinux) return 'linux';
    } catch (_) {
      return 'unknown';
    }
    return 'unknown';
  }

  /// App store URL resolution
  String get appStoreUrl {
    return _androidPlayStoreUrl;
  }

  /// URL handling check
  Future<bool> canHandleUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      return await canLaunchUrl(uri);
    } catch (e) {
      _log('Error checking URL handling: $e');
      return false;
    }
  }

  /// Link processing
  void handleIncomingLink(String? link) {
    _log('Handling incoming link: $link');
    if (link == null) return;
    try {
      final uri = Uri.parse(link);
      if (uri.scheme == _customScheme.replaceAll('://', '')) {
        _handleCustomSchemeLink(uri);
      } else if (uri.scheme == 'http' || uri.scheme == 'https') {
        _handleWebLink(uri);
      }
    } catch (e) {
      _log('Error handling incoming link: $e');
    }
  }

  /// Custom scheme processing
  void _handleCustomSchemeLink(Uri uri) {
    final inviteCode = uri.queryParameters['code'];
    _log('Handling custom scheme link - Code: $inviteCode');
    if (inviteCode != null && inviteCode.isNotEmpty) {
      _persistCode(inviteCode);
    }
  }

  /// Web link processing
  void _handleWebLink(Uri uri) {
    _log('Handling web link - Path: ${uri.path}, Query: ${uri.queryParameters}');
    final inviteCode = uri.queryParameters['code'];
    if (inviteCode != null && inviteCode.isNotEmpty) {
      _log('Handling web invite link - Code: $inviteCode');
      _persistCode(inviteCode);
    }
  }

  /// Linking verification
  Future<void> testDeepLinking() async {
    _log('Testing secure deep linking functionality');
    final webUrl = '$_webBaseUrl/?code=TEST456';
    _log('Testing secure web link: $webUrl');
    final canHandleWeb = await canHandleUrl(webUrl);
    _log('Web link can be handled: $canHandleWeb');
  }
}
