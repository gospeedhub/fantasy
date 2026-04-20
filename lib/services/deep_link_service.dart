import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app_links/app_links.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:play_install_referrer/play_install_referrer.dart';
import '../config/app_config.dart';
import 'referral_service.dart';

class DeepLinkService extends GetxController {
  static const String _androidPlayStoreUrl = AppConfig.androidPlayStoreUrl;
  static String get _webBaseUrl => AppConfig.dynamicBaseUrl;
  static const String _customScheme = AppConfig.customScheme;
  static const bool _enableDebugLogging = true;
  static const String _storageKey = 'pending_invite_code';
  static const String _inviterDataKey = 'pending_inviter_data';
  static const String _referrerCheckedKey = 'install_referrer_checked';

  final GetStorage _storage;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  bool _hasHandledInitialLink = false;
  bool _isRedirectingExternally = false;

  DeepLinkService({GetStorage? storage}) : _storage = storage ?? GetStorage();

  /// Deep link code
  final RxnString pendingInviteCode = RxnString(null);

  /// Inviter data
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
    
    // Referrer check execution
    final alreadyChecked = _storage.read<bool>(_referrerCheckedKey) ?? false;
    if (!alreadyChecked) {
      // Deferred referrer capture
      Future.delayed(const Duration(seconds: 2), () => _captureInstallReferrer());
    } else {
      _log('Install referrer already checked, skipping');
    }
    
    _initAppLinks();

    // Auto-fetch inviter data if code exists but data doesn't
    if (pendingInviteCode.value != null && inviterData.value == null) {
      fetchInviterDataIfPending();
    }
  }

  void _initAppLinks() async {
    if (kIsWeb) return;
    try {
      final initialLink = await _appLinks.getInitialLink();
      if (initialLink != null && !_hasHandledInitialLink) {
        _hasHandledInitialLink = true;
        _log('Captured initial app link: $initialLink');
        handleIncomingLink(initialLink.toString());
      }

      _linkSubscription = _appLinks.uriLinkStream.listen(
        (uri) {
          _log('Received foreground app link: $uri');
          handleIncomingLink(uri.toString());
        },
        onError: (err) {
          _log('Error listening to app links: $err');
        },
      );
    } catch (e) {
      _log('Error initializing app links: $e');
    }
  }

  @override
  void onClose() {
    _linkSubscription?.cancel();
    super.onClose();
  }

  /// Inviter data retrieval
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
          _log(
            'Restored persisted inviter data: ${inviterData.value?['displayName']}',
          );
        } catch (e) {
          _log('Error restoring inviter data: $e');
        }
      }
    }
  }

  /// Web code capture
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

  /// Referrer extraction
  @visibleForTesting
  String? extractInviteCodeFromReferrer(String rawReferrer) {
    if (rawReferrer.isEmpty) return null;

    _log('Extracting code from: $rawReferrer');

    // Referrer normalization
    String normalized = rawReferrer;
    if (normalized.startsWith('?')) normalized = normalized.substring(1);
    try {
      if (normalized.contains('%')) {
        normalized = Uri.decodeComponent(normalized);
        _log('Decoded referrer to: $normalized');
      }
    } catch (e) {
      _log('Decoding failed: $e');
    }

    // 2. Structured parsing (Standard Query Params)
    try {
      final queryParams = Uri.splitQueryString(normalized);
      final structuredCode =
          queryParams[AppConfig.inviteCodeKey] ?? queryParams['code'];

      if (structuredCode != null && structuredCode.isNotEmpty) {
        return structuredCode;
      }
    } catch (e) {
      _log('Structured parsing failed: $e');
    }

    // Pattern based extraction
    try {
      // Look for invite_code=ABC or code=ABC
      final codeRegex = RegExp(r'(?:invite_code|code)=([^&]+)');
      final match = codeRegex.firstMatch(normalized);
      if (match != null && match.groupCount >= 1) {
        final code = match.group(1);
        if (code != null && code.isNotEmpty) {
          _log('Regex captured code: $code');
          return code;
        }
      }
    } catch (e) {
      _log('Regex parsing failed: $e');
    }

    // 4. Legacy fallback for "invite_code_XXXX" format
    if (normalized.contains(AppConfig.legacyAndroidReferrerParam)) {
      final parts = normalized.split(AppConfig.legacyAndroidReferrerParam);
      if (parts.length > 1) {
        final code = parts[1].split('&')[0];
        if (code.isNotEmpty) {
          _log('Legacy prefix captured code: $code');
          return code;
        }
      }
    }

    return null;
  }

  /// Referrer capture
  Future<void> _captureInstallReferrer() async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      _log('Checking Play Install Referrer...');
      final ReferrerDetails? details =
          await PlayInstallReferrer.installReferrer;

      if (details != null && details.installReferrer != null) {
        final String rawReferrer = details.installReferrer!;
        _log('Raw referrer string: $rawReferrer');
        _log('Referrer click timestamp: ${details.referrerClickTimestampSeconds}');
        _log('Install begin timestamp: ${details.installBeginTimestampSeconds}');

        final extractedCode = extractInviteCodeFromReferrer(rawReferrer);

        if (extractedCode != null && extractedCode.isNotEmpty) {
          _log('Captured invite code from Play Store: $extractedCode');
          _persistCode(extractedCode);
        } else {
          _log('No invite code found in referrer string: $rawReferrer');
        }
      }
      
      _log('Referrer check complete signal sent');
      
      // Update check status
      _storage.write(_referrerCheckedKey, true);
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

  /// Code consumption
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

  /// Code inspection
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
      final success = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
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
      final success = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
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

  /// URL validation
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

      // If this is a blog link captured by the manifest, we redirect it 
      // immediately to an in-app browser view. We use a guard and listener 
      // pause to prevent an endless loop of app-to-browser-to-app.
      if (uri.path.startsWith('/blogs')) {
        if (_isRedirectingExternally) return;

        _isRedirectingExternally = true;
        _log('Redirecting blog link to loop-safe in-app browser');

        // Temporarily pause the listener as an extra layer of protection
        _linkSubscription?.pause();

        Future.microtask(() async {
          await launchUrl(
            uri,
            mode: LaunchMode.inAppBrowserView,
          );

          // Resume listening and reset guard after a short delay
          Future.delayed(const Duration(seconds: 3), () {
            _isRedirectingExternally = false;
            _linkSubscription?.resume();
            _log('App link listener resumed and redirected guard reset');
          });
        });
        return;
      }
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
    _log(
      'Handling web link - Path: ${uri.path}, Query: ${uri.queryParameters}',
    );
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
