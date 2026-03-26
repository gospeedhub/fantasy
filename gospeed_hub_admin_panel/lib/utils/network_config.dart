import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

class NetworkConfig {
  // Helper to safely get env variable
  static String? _getEnv(String key) {
    // Rely on compile-time overrides via --dart-define
    if (key == 'USE_HOSTED_SERVER') {
      return const bool.fromEnvironment(
            'USE_HOSTED_SERVER',
            defaultValue: false,
          )
          ? 'true'
          : 'false';
    }

    if (key == 'BACKEND_URL') {
      final value = const String.fromEnvironment('BACKEND_URL');
      return value.isNotEmpty ? value : null;
    }

    if (key == 'LOCALHOST_URL') {
      final value = const String.fromEnvironment('LOCALHOST_URL');
      return value.isNotEmpty ? value : null;
    }

    if (key == 'LOCAL_IP_URL') {
      final value = const String.fromEnvironment('LOCAL_IP_URL');
      return value.isNotEmpty ? value : null;
    }

    return null;
  }

  // Development configuration - loaded from .env file
  static String get _devLocalhost =>
      _getEnv('LOCALHOST_URL') ?? 'http://localhost:5001';

  static String get _devLocalIP =>
      _getEnv('LOCAL_IP_URL') ?? 'http://192.168.1.108:5001';

  // Production backend URL for web platform
  static const String _productionBackendUrl =
      'https://us-central1-gospeed-hub.cloudfunctions.net/api';

  // Hosted backend URL - loaded from .env file (fallback)
  static String get _hostedURL =>
      const String.fromEnvironment('BACKEND_URL', defaultValue: '') != ''
      ? const String.fromEnvironment('BACKEND_URL')
      : _getEnv('BACKEND_URL') ?? _productionBackendUrl;

  // Server preference - loaded from .env file (default to local)
  static String get _serverPreference =>
      const bool.fromEnvironment('USE_HOSTED_SERVER')
      ? 'true'
      : _getEnv('USE_HOSTED_SERVER') ?? 'false';

  // Get the backend URL based on server preference
  static String get backendUrl {
    // Check if user wants to use hosted server (for mobile/desktop)
    if (_serverPreference.toLowerCase() == 'true') {
      print('[NETWORK] NetworkConfig: Using hosted server: $_hostedURL');
      return _hostedURL;
    }
    // For web platform, respect configuration
    if (kIsWeb) {
      // If we are here, _serverPreference was not 'true' (handled above)
      // So checking if it is explicitly 'false' allows us to use local
      if (_serverPreference.toLowerCase() == 'false') {
        print(
          '[NETWORK] NetworkConfig: Using localhost for web: $_devLocalhost',
        );
        return _devLocalhost;
      }

      print(
        '[NETWORK] NetworkConfig: Using production backend for web: $_productionBackendUrl',
      );
      return _productionBackendUrl;
    }
    // Default to local server based on platform
    if (Platform.isAndroid || Platform.isIOS) {
      // For mobile, use local IP address
      print('[NETWORK] NetworkConfig: Using local IP for mobile: $_devLocalIP');
      print('[NETWORK] NetworkConfig: _devLocalIP value: "$_devLocalIP"');
      return _devLocalIP;
    } else {
      // For desktop, use localhost
      print(
        '[NETWORK] NetworkConfig: Using localhost for desktop: $_devLocalhost',
      );
      print('[NETWORK] NetworkConfig: _devLocalhost value: "$_devLocalhost"');
      return _devLocalhost;
    }
  }

  // Get backend URL with environment override
  static String getBackendUrl({String? override}) {
    if (override != null) return override;
    return backendUrl;
  }

  // Check if we're in development mode - always true
  static bool get isDevelopment => true;

  // Get CORS-friendly origin for development
  static String get corsOrigin {
    // Always allow all origins in development mode
    return '*';
  }

  // Helper method to check which server is being used
  static String get currentServerType {
    if (_serverPreference.toLowerCase() == 'true') {
      return 'hosted';
    }
    return 'local';
  }

  // Helper method to get current server URL
  static String get currentServerUrl {
    return backendUrl;
  }

  // Helper methods to get individual URLs
  static String get localhostUrl => _devLocalhost;
  static String get localIpUrl => _devLocalIP;
  static String get hostedUrl => _hostedURL;

  // Get base URL for image endpoints
  static String get imageBaseUrl => backendUrl;

  // Get API endpoint for mock images
  static String get mockImagesApiUrl {
    final baseUrl = backendUrl;
    final url = '$baseUrl/api/mock/images';
    print('[DEBUG] NetworkConfig: Base URL: $baseUrl');
    print('[DEBUG] NetworkConfig: Mock images API URL: $url');
    print(
      '[DEBUG] NetworkConfig: URL starts with http: ${url.startsWith('http')}',
    );
    return url;
  }

  // Get static files endpoint
  static String get staticFilesUrl => '$backendUrl/static';
}
