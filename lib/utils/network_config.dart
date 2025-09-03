import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class NetworkConfig {
  // Development configuration - loaded from .env file
  static String get _devLocalhost => dotenv.env['LOCALHOST_URL'] ?? 'http://localhost:5000';
  static String get _devLocalIP => dotenv.env['LOCAL_IP_URL'] ?? 'http://192.168.1.186:5000';
  
  // Hosted backend URL - loaded from .env file
  static String get _hostedURL => dotenv.env['BACKEND_URL'] ?? 'https://fallback-backend.com';
  
  // Server preference - loaded from .env file (default to local)
  static String get _serverPreference => dotenv.env['USE_HOSTED_SERVER'] ?? 'false';
  
  // Get the backend URL based on server preference
  static String get backendUrl {
    // TEMPORARILY FORCE LOCAL IP FOR DEBUGGING
    print('🔧 NetworkConfig: Forcing local IP for debugging');
    return 'http://192.168.1.186:5000';
    
    // Check if user wants to use hosted server
    // if (_serverPreference.toLowerCase() == 'true') {
    //   return _hostedURL;
    // }
    
    // Default to local server based on platform
    // if (Platform.isAndroid || Platform.isIOS) {
    //   // For mobile, use local IP address
    //   return _devLocalIP;
    // } else {
    //   // For web/desktop, use localhost
    //   return _devLocalhost;
    // }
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
}
