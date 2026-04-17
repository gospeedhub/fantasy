class AppUsageLog {
  final String logId;
  final String userId;
  final String sessionId;
  final DateTime timestamp;
  final String activityType; // 'screen_view', 'action', 'error'
  final String? screen;
  final String? action;
  final bool success;
  final String? errorMessage;
  final String? platform;
  final Map<String, dynamic>? deviceInfo;
  final String? appVersion;
  final Map<String, dynamic>? metadata;

  AppUsageLog({
    required this.logId,
    required this.userId,
    required this.sessionId,
    required this.timestamp,
    required this.activityType,
    this.screen,
    this.action,
    required this.success,
    this.errorMessage,
    this.platform,
    this.deviceInfo,
    this.appVersion,
    this.metadata,
  });

  factory AppUsageLog.fromJson(Map<String, dynamic> json) {
    final timestamp = _parseUsageTimestamp(json['timestamp']);

    final deviceInfo = json['deviceInfo'] as Map<String, dynamic>?;
    final platformFromJson = json['platform'] as String?;
    final platformFromDeviceInfo = deviceInfo?['platform'] as String?;
    final platform = platformFromJson ?? platformFromDeviceInfo;
    
    return AppUsageLog(
      logId: json['logId'] as String? ?? json['id'] as String? ?? '',
      userId: json['userId'] as String,
      sessionId: json['sessionId'] as String,
      timestamp: timestamp,
      activityType: json['activityType'] as String,
      screen: json['screen'] as String?,
      action: json['action'] as String?,
      success: json['success'] as bool? ?? true,
      errorMessage: json['errorMessage'] as String?,
      platform: platform,
      deviceInfo: deviceInfo,
      appVersion: json['appVersion'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  static DateTime _parseUsageTimestamp(dynamic value) {
    // Keep safe fallback for production stability.
    final fallback = DateTime.now();

    if (value == null) return fallback;

    if (value is DateTime) return value;

    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }

    if (value is int) {
      final isMilliseconds = value.abs() > 100000000000;
      final ms = isMilliseconds ? value : value * 1000;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }

    if (value is double) {
      final intValue = value.toInt();
      final isMilliseconds = intValue.abs() > 100000000000;
      final ms = isMilliseconds ? intValue : intValue * 1000;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }

    if (value is Map) {
      final seconds = value['seconds'] ?? value['_seconds'];
      final nanos = value['nanoseconds'] ?? value['_nanoseconds'] ?? 0;

      if (seconds is int) {
        final nanoInt = nanos is int ? nanos : 0;
        final millis = (seconds * 1000) + (nanoInt ~/ 1000000);
        return DateTime.fromMillisecondsSinceEpoch(millis);
      }

      final dateRaw = value[r'$date'] ?? value['date'];
      if (dateRaw is String) {
        final parsed = DateTime.tryParse(dateRaw);
        if (parsed != null) return parsed;
      } else if (dateRaw is int) {
        final isMilliseconds = dateRaw.abs() > 100000000000;
        final ms = isMilliseconds ? dateRaw : dateRaw * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms);
      }
    }

    // Firestore Timestamp-like objects that expose toDate().
    try {
      final dynamic converted = (value as dynamic).toDate();
      if (converted is DateTime) return converted;
    } catch (_) {}

    return fallback;
  }

  Map<String, dynamic> toJson() {
    return {
      'logId': logId,
      'userId': userId,
      'sessionId': sessionId,
      'timestamp': timestamp,
      'activityType': activityType,
      'screen': screen,
      'action': action,
      'success': success,
      'errorMessage': errorMessage,
      'platform': platform,
      'deviceInfo': deviceInfo,
      'appVersion': appVersion,
      'metadata': metadata,
    };
  }
}

class UserActivity {
  final String userId;
  final String? displayName;
  final String? email;
  final DateTime lastActiveAt;
  final bool isOnline;
  final String? currentSessionId;
  final int totalActivities;
  final List<String> recentScreens;
  final Map<String, int> screenViewCounts;

  UserActivity({
    required this.userId,
    this.displayName,
    this.email,
    required this.lastActiveAt,
    required this.isOnline,
    this.currentSessionId,
    required this.totalActivities,
    required this.recentScreens,
    required this.screenViewCounts,
  });

  factory UserActivity.fromJson(Map<String, dynamic> json) {
    return UserActivity(
      userId: json['userId'] as String,
      displayName: json['displayName'] as String?,
      email: json['email'] as String?,
      lastActiveAt: (json['lastActiveAt'] as dynamic).toDate(),
      isOnline: json['isOnline'] as bool? ?? false,
      currentSessionId: json['currentSessionId'] as String?,
      totalActivities: json['totalActivities'] as int? ?? 0,
      recentScreens: List<String>.from(json['recentScreens'] ?? []),
      screenViewCounts: Map<String, int>.from(json['screenViewCounts'] ?? {}),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'displayName': displayName,
      'email': email,
      'lastActiveAt': lastActiveAt,
      'isOnline': isOnline,
      'currentSessionId': currentSessionId,
      'totalActivities': totalActivities,
      'recentScreens': recentScreens,
      'screenViewCounts': screenViewCounts,
    };
  }
}

