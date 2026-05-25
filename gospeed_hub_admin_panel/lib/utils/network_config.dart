import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Selects the Functions backend URL for the admin panel.
///
/// Admin builds use `--dart-define` values instead of bundling `.env` as an
/// asset. Local emulator URLs should include the Firebase project and exported
/// function path, for example:
/// `http://127.0.0.1:5001/gospeed-hub/us-central1/api`.
class NetworkConfig {
  // Reads one of the compile-time values supported by the admin panel.
  static String? _getEnv(String key) {
    // Rely on compile-time overrides via --dart-define.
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

  // Local URL used by web and desktop when hosted mode is disabled.
  static String get _devLocalhost =>
      _getEnv('LOCALHOST_URL') ?? 'http://localhost:5001';

  // Local network URL used by mobile devices when hosted mode is disabled.
  static String get _devLocalIP =>
      _getEnv('LOCAL_IP_URL') ?? 'http://192.168.1.108:5001';

  // Deployed Functions API used when no hosted override is supplied.
  static const String _productionBackendUrl =
      'https://us-central1-gospeed-hub.cloudfunctions.net/api';

  // Hosted backend URL, usually production but overrideable for staging.
  static String get _hostedURL =>
      const String.fromEnvironment('BACKEND_URL', defaultValue: '') != ''
      ? const String.fromEnvironment('BACKEND_URL')
      : _getEnv('BACKEND_URL') ?? _productionBackendUrl;

  // Admin defaults to local mode unless USE_HOSTED_SERVER is set.
  static String get _serverPreference =>
      const bool.fromEnvironment('USE_HOSTED_SERVER')
      ? 'true'
      : _getEnv('USE_HOSTED_SERVER') ?? 'false';

  // Resolves the base backend URL for the current platform and server mode.
  static String get backendUrl {
    // Hosted mode is explicit and applies to every platform.
    if (_serverPreference.toLowerCase() == 'true') {
      print('[NETWORK] NetworkConfig: Using hosted server: $_hostedURL');
      return _hostedURL;
    }
    // Web uses the configured local Functions URL when hosted mode is off.
    if (kIsWeb) {
      // A false value means "use the local Functions API".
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
    // Native platforms use a local network address on mobile and localhost on desktop.
    if (Platform.isAndroid || Platform.isIOS) {
      // Mobile devices cannot reach the developer machine through localhost.
      print('[NETWORK] NetworkConfig: Using local IP for mobile: $_devLocalIP');
      print('[NETWORK] NetworkConfig: _devLocalIP value: "$_devLocalIP"');
      return _devLocalIP;
    } else {
      // Desktop runs on the same machine as the emulator.
      print(
        '[NETWORK] NetworkConfig: Using localhost for desktop: $_devLocalhost',
      );
      print('[NETWORK] NetworkConfig: _devLocalhost value: "$_devLocalhost"');
      return _devLocalhost;
    }
  }

  // Returns an explicit override when provided; otherwise uses the resolved backend URL.
  static String getBackendUrl({String? override}) {
    if (override != null) return override;
    return backendUrl;
  }

  // Existing admin callers treat this as a local-development hint.
  static bool get isDevelopment => true;

  // Used by local tooling that needs an origin value.
  static String get corsOrigin {
    // Admin local tooling expects a permissive origin value.
    return '*';
  }

  // Human-readable server mode for diagnostics and settings screens.
  static String get currentServerType {
    if (_serverPreference.toLowerCase() == 'true') {
      return 'hosted';
    }
    return 'local';
  }

  // Current resolved API base URL.
  static String get currentServerUrl {
    return backendUrl;
  }

  // Individual configured URLs for UI display or manual diagnostics.
  static String get localhostUrl => _devLocalhost;
  static String get localIpUrl => _devLocalIP;
  static String get hostedUrl => _hostedURL;

  // Base URL used for image endpoints served by the backend.
  static String get imageBaseUrl => backendUrl;

  // Mock image endpoint used by data-management screens.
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

  // Static asset endpoint exposed by the backend.
  static String get staticFilesUrl => '$backendUrl/static';
}
