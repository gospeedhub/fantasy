import 'package:flutter/foundation.dart';

class AppConfig {
  // App Store URLs - Update these with your actual app store URLs
  static const String androidPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ifemwireless.gospeedhub';
  static const String iosAppStoreUrl =
      'https://apps.apple.com/app/fantasy-league/id6740682229';

  // Web landing page URL - Update this to point to your hosted landing page
  static const String webLandingPageUrl =
      'https://fantasy-league-b583f.web.app/invite.html';

  // Custom scheme for deep linking
  static const String customScheme = 'fantasyleague://';

  // App information
  static const String appName = 'GoSpeed Hub';
  static const String appDescription =
      'The Ultimate Fantasy Football Experience';

  // Package names and app IDs
  static const String androidPackageName = 'com.ifemwireless.gospeedhub';
  static const String iosAppId =
      '6740682229'; // Example ID, might be different in production

  // Firebase project configuration
  static const String firebaseProjectId = 'fantasy-league-b583f';
  static const String firebaseWebClientId =
      '513615214821-rqunla6dbvo1o11ucdmfc7et27pb1d7g.apps.googleusercontent.com';

  // Deep link domains
  static const List<String> deepLinkDomains = [
    'gospeedhub.com',
    'fantasy-league-b583f.web.app',
    'fantasyleague.page.link',
  ];

  // Social media and marketing URLs
  static const String websiteUrl = 'https://gospeedhub.com';
  static const String privacyPolicyUrl = 'https://gospeedhub.com/privacy';
  static const String termsOfServiceUrl = 'https://gospeedhub.com/terms';
  static const String supportUrl = 'https://gospeedhub.com/support';

  // Feature flags
  static const bool enableDeepLinking = true;
  static const bool enableSmartInviteLinks = true;
  static const bool enableReferralSystem = true;
  static const bool enablePushNotifications = true;

  // App store referral parameters
  static const String androidReferrerParam = 'referrer=invite_code_';
  static const String iosReferrerParam = 'referrer=invite_code_';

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
  static const bool enableDebugLogging = !isProduction;
  static const bool enableAnalytics = true;
  static const bool enableCrashReporting = true;

  // Get the appropriate app store URL based on platform
  static String getAppStoreUrl(String platform) {
    switch (platform.toLowerCase()) {
      case 'android':
        return androidPlayStoreUrl;
      case 'ios':
        return iosAppStoreUrl;
      default:
        return androidPlayStoreUrl; // Default fallback
    }
  }

  // Get the app store URL with referral parameters
  static String getAppStoreUrlWithReferral(String platform, String inviteCode) {
    final baseUrl = getAppStoreUrl(platform);
    final separator = baseUrl.contains('?') ? '&' : '?';

    switch (platform.toLowerCase()) {
      case 'android':
        return '$baseUrl$separator$androidReferrerParam$inviteCode';
      case 'ios':
        return '$baseUrl$separator$iosReferrerParam$inviteCode';
      default:
        return '$baseUrl$separator$androidReferrerParam$inviteCode';
    }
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
