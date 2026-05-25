import 'package:flutter/foundation.dart';

class AppConfig {
  // App Store URLs
  static const String androidPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ifemwireless.gospeedhub';

  // Web landing page URL
  static const String webLandingPageUrl = 'https://gospeedhub.com/';

  // Redirection paths
  static const String androidVanityPath = '/get-app';

  // Custom scheme for deep linking
  static const String customScheme = 'fantasyleague://';

  // App information
  static const String appName = 'GoSpeed Hub';
  static const String appDescription =
      'The Ultimate Fantasy Football Experience';

  // Package names
  static const String androidPackageName = 'com.ifemwireless.gospeedhub';

  // Firebase project configuration
  static const String firebaseProjectId = 'gospeed-hub';
  static const String firebaseWebClientId =
      '282329571833-v5r1130mqe7ut83vsj6tu1muhi6c997q.apps.googleusercontent.com';

  // Deep link domains
  static const List<String> deepLinkDomains = ['gospeedhub.com'];

  // Social media and marketing URLs
  static const String websiteUrl = 'https://gospeedhub.com';
  static const String blogUrl = 'https://gospeedhub.com/blogs';
  static const String privacyPolicyUrl = 'https://gospeedhub.com/privacy/';
  static const String termsOfServiceUrl = 'https://gospeedhub.com/terms-of-service/';
  static const String supportUrl = 'https://gospeedhub.com/support/contact';

  // Social Media Profile Links (Editable for admin/backend future update)
  static const String facebookUrl = 'https://facebook.com/gospeedhub';
  static const String twitterUrl = 'https://x.com/gospeedhub';
  static const String instagramUrl = 'https://www.instagram.com/gospeedhub';
  static const String youtubeUrl = 'https://www.youtube.com/channel/UCNxgBP4ay5IzkZKQRlAc8aQ';
  static const String linkedinUrl = 'https://www.linkedin.com/company/GoSpeedhub';
  static const String tiktokUrl = 'https://www.tiktok.com/@gospeedhub';

  // Feature flags
  static const bool enableDeepLinking = true;
  static const bool enableSmartInviteLinks = true;
  static const bool enableReferralSystem = true;
  static const bool enablePushNotifications = true;

  // Referral parameters (Structured for Google Play Install Referrer API)
  static const String utmSourceInvite = 'invite';
  static const String utmMediumReferral = 'referral';
  static const String inviteCodeKey = 'invite_code';

  // Legacy fallback parameter
  static const String legacyAndroidReferrerParam = 'invite_code_';

  // QR code configuration
  static const int qrCodeVersion = 4;
  static const int qrCodeErrorCorrectionLevel = 1; // L, M, Q, H

  // Invite link configuration
  static const int inviteCodeLength = 8;
  static const String inviteCodeCharset =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  // Points configuration
  static const int directReferralPoints = 5;
  static const int secondLevelReferralPoints = 3;
  static const int thirdLevelReferralPoints = 1;

  // Rate limiting
  static const int maxInviteCodesPerUser = 1;
  static const int maxReferralsPerUser = 100;
  static const Duration inviteCodeCooldown = Duration(hours: 24);

  // Validation rules
  static const int minDisplayNameLength = 2;
  static const int maxDisplayNameLength = 50;
  static const int minPasswordLength = 8;

  // API configuration
  static const Duration apiTimeout = Duration(seconds: 30);
  static const int maxRetryAttempts = 3;
  static const Duration retryDelay = Duration(seconds: 2);

  // Cache configuration
  static const Duration userDataCacheDuration = Duration(minutes: 15);
  static const Duration referralStatsCacheDuration = Duration(minutes: 5);
  static const Duration teamDataCacheDuration = Duration(minutes: 10);

  // Environment-specific configuration
  static const String environment = String.fromEnvironment(
    'ENVIRONMENT',
    defaultValue: 'development',
  );
  static const bool isProduction = kReleaseMode || environment == 'production';
  static const bool isDevelopment = environment == 'development';
  static const bool isStaging = environment == 'staging';

  // Debug configuration
  static const bool enableDebugLogging =
      !isProduction ||
      bool.fromEnvironment('ENABLE_RELEASE_LOGGING', defaultValue: false);
  static const bool enableAnalytics = true;
  static const bool enableCrashReporting = true;

  // App store URL
  static String getAppStoreUrl() {
    return androidPlayStoreUrl;
  }

  /// Base URL for the current environment
  static String get dynamicBaseUrl {
    if (kIsWeb) {
      final uri = Uri.base;
      if (uri.scheme.isNotEmpty && uri.host.isNotEmpty) {
        final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
        return '${uri.scheme}://$host';
      }
    }
    return webLandingPageUrl;
  }

  // App store URL with structured referral
  static String getAppStoreUrlWithReferral(String inviteCode) {
    final baseUri = Uri.parse(androidPlayStoreUrl);

    // Construct the structured referrer payload
    final referrerPayload =
        'utm_source=$utmSourceInvite'
        '&utm_medium=$utmMediumReferral'
        '&$inviteCodeKey=${Uri.encodeComponent(inviteCode)}';

    // Add as query parameter to the base Play Store URL
    final fullUri = baseUri.replace(
      queryParameters: {
        ...baseUri.queryParameters,
        'referrer': referrerPayload,
      },
    );

    return fullUri.toString();
  }

  // Download URL
  static String getVanityDownloadUrl(String? inviteCode) {
    // Ensure the base has a trailing slash for intent-filter matching
    var url = dynamicBaseUrl;
    if (!url.endsWith('/')) url += '/';
    
    url += androidVanityPath.startsWith('/') 
        ? androidVanityPath.substring(1) 
        : androidVanityPath;

    if (inviteCode != null && inviteCode.isNotEmpty) {
      url += '?code=$inviteCode';
    }
    return url;
  }

  // Check if a feature is enabled
  static bool isFeatureEnabled(String feature) {
    switch (feature) {
      case 'deepLinking':
        return enableDeepLinking;
      case 'smartInviteLinks':
        return enableSmartInviteLinks;
      case 'referralSystem':
        return enableReferralSystem;
      case 'pushNotifications':
        return enablePushNotifications;
      default:
        return false;
    }
  }

  // Get configuration value with environment override
  static T getConfigValue<T>(
    String key,
    T defaultValue, {
    T? productionValue,
    T? stagingValue,
  }) {
    if (isProduction && productionValue != null) {
      return productionValue;
    }
    if (isStaging && stagingValue != null) {
      return stagingValue;
    }
    return defaultValue;
  }
}
