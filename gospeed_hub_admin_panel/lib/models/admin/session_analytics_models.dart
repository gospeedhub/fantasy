class SessionAnalyticsBucket {
  final DateTime periodStart;
  final int sessionCount;
  final int loginCount;
  final int uniqueUsers;
  final int avgDurationSeconds;
  final int totalDurationSeconds;

  SessionAnalyticsBucket({
    required this.periodStart,
    required this.sessionCount,
    required this.loginCount,
    required this.uniqueUsers,
    required this.avgDurationSeconds,
    required this.totalDurationSeconds,
  });

  factory SessionAnalyticsBucket.fromJson(Map<String, dynamic> json) {
    return SessionAnalyticsBucket(
      periodStart: DateTime.parse(json['periodStart'] as String),
      sessionCount: json['sessionCount'] as int? ?? 0,
      loginCount: json['loginCount'] as int? ?? 0,
      uniqueUsers: json['uniqueUsers'] as int? ?? 0,
      avgDurationSeconds: json['avgDurationSeconds'] as int? ?? 0,
      totalDurationSeconds: json['totalDurationSeconds'] as int? ?? 0,
    );
  }
}

class SessionAnalyticsSummary {
  final int totalSessions;
  final int uniqueUsers;
  final int totalDurationSeconds;
  final int avgSessionSeconds;
  final int longestSessionSeconds;
  final int multiLoginUsers;
  final int activeNow;

  SessionAnalyticsSummary({
    required this.totalSessions,
    required this.uniqueUsers,
    required this.totalDurationSeconds,
    required this.avgSessionSeconds,
    required this.longestSessionSeconds,
    required this.multiLoginUsers,
    required this.activeNow,
  });

  factory SessionAnalyticsSummary.fromJson(Map<String, dynamic> json) {
    return SessionAnalyticsSummary(
      totalSessions: json['totalSessions'] as int? ?? 0,
      uniqueUsers: json['uniqueUsers'] as int? ?? 0,
      totalDurationSeconds: json['totalDurationSeconds'] as int? ?? 0,
      avgSessionSeconds: json['avgSessionSeconds'] as int? ?? 0,
      longestSessionSeconds: json['longestSessionSeconds'] as int? ?? 0,
      multiLoginUsers: json['multiLoginUsers'] as int? ?? 0,
      activeNow: json['activeNow'] as int? ?? 0,
    );
  }
}

class HeavySessionUser {
  final String userId;
  final String displayName;
  final String email;
  final String? photoURL;
  final int sessionCount;
  final int totalDurationSeconds;
  final int longestSessionSeconds;
  final int avgSessionSeconds;
  final int totalActions;
  final DateTime lastActiveAt;

  HeavySessionUser({
    required this.userId,
    required this.displayName,
    required this.email,
    this.photoURL,
    required this.sessionCount,
    required this.totalDurationSeconds,
    required this.longestSessionSeconds,
    required this.avgSessionSeconds,
    required this.totalActions,
    required this.lastActiveAt,
  });

  factory HeavySessionUser.fromJson(Map<String, dynamic> json) {
    return HeavySessionUser(
      userId: json['userId'] as String,
      displayName: json['displayName'] as String? ?? 'Unknown User',
      email: json['email'] as String? ?? '',
      photoURL: json['photoURL'] as String?,
      sessionCount: json['sessionCount'] as int? ?? 0,
      totalDurationSeconds: json['totalDurationSeconds'] as int? ?? 0,
      longestSessionSeconds: json['longestSessionSeconds'] as int? ?? 0,
      avgSessionSeconds: json['avgSessionSeconds'] as int? ?? 0,
      totalActions: json['totalActions'] as int? ?? 0,
      lastActiveAt: DateTime.parse(json['lastActiveAt'] as String),
    );
  }
}

class SessionRecord {
  final String sessionId;
  final String userId;
  final String displayName;
  final String email;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final bool isActive;
  final int durationSeconds;
  final int totalActions;
  final String loginMethod;
  final String platform;
  final String appVersion;

  SessionRecord({
    required this.sessionId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.startedAt,
    required this.endedAt,
    required this.isActive,
    required this.durationSeconds,
    required this.totalActions,
    required this.loginMethod,
    required this.platform,
    required this.appVersion,
  });

  factory SessionRecord.fromJson(Map<String, dynamic> json) {
    return SessionRecord(
      sessionId: json['sessionId'] as String,
      userId: json['userId'] as String,
      displayName: json['displayName'] as String? ?? 'Unknown User',
      email: json['email'] as String? ?? '',
      startedAt: json['startedAt'] != null
          ? DateTime.parse(json['startedAt'] as String)
          : null,
      endedAt: json['endedAt'] != null
          ? DateTime.parse(json['endedAt'] as String)
          : null,
      isActive: json['isActive'] as bool? ?? false,
      durationSeconds: json['durationSeconds'] as int? ?? 0,
      totalActions: json['totalActions'] as int? ?? 0,
      loginMethod: json['loginMethod'] as String? ?? 'unknown',
      platform: json['platform'] as String? ?? 'unknown',
      appVersion: json['appVersion'] as String? ?? 'unknown',
    );
  }
}

class SessionAnalyticsOverview {
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final String groupBy;
  final SessionAnalyticsSummary summary;
  final List<SessionAnalyticsBucket> buckets;

  SessionAnalyticsOverview({
    required this.rangeStart,
    required this.rangeEnd,
    required this.groupBy,
    required this.summary,
    required this.buckets,
  });

  factory SessionAnalyticsOverview.fromJson(Map<String, dynamic> json) {
    final range = json['range'] as Map<String, dynamic>? ?? {};
    final summaryJson = json['summary'] as Map<String, dynamic>? ?? {};
    final bucketsJson = json['buckets'] as List<dynamic>? ?? [];

    return SessionAnalyticsOverview(
      rangeStart: DateTime.parse(
        range['start'] as String? ?? DateTime.now().toIso8601String(),
      ),
      rangeEnd: DateTime.parse(
        range['end'] as String? ?? DateTime.now().toIso8601String(),
      ),
      groupBy: range['groupBy'] as String? ?? 'day',
      summary: SessionAnalyticsSummary.fromJson(summaryJson),
      buckets: bucketsJson
          .map((bucket) =>
              SessionAnalyticsBucket.fromJson(bucket as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DeviceDetail {
  final String deviceName;
  final String deviceModel;
  final String osVersion;
  final int userCount;
  final int sessionCount;

  DeviceDetail({
    required this.deviceName,
    required this.deviceModel,
    required this.osVersion,
    required this.userCount,
    required this.sessionCount,
  });

  factory DeviceDetail.fromJson(Map<String, dynamic> json) {
    return DeviceDetail(
      deviceName: json['deviceName'] as String? ?? 'Unknown Device',
      deviceModel: json['deviceModel'] as String? ?? 'Unknown',
      osVersion: json['osVersion'] as String? ?? 'Unknown',
      userCount: json['userCount'] as int? ?? 0,
      sessionCount: json['sessionCount'] as int? ?? 0,
    );
  }
}

class PlatformStats {
  final String platform;
  final int userCount;
  final int sessionCount;
  final int deviceCount;
  final Map<String, int> osVersions;
  final Map<String, int> deviceModels;

  PlatformStats({
    required this.platform,
    required this.userCount,
    required this.sessionCount,
    required this.deviceCount,
    required this.osVersions,
    required this.deviceModels,
  });

  factory PlatformStats.fromJson(Map<String, dynamic> json) {
    final osVersionsJson = json['osVersions'] as Map<String, dynamic>? ?? {};
    final deviceModelsJson = json['deviceModels'] as Map<String, dynamic>? ?? {};

    return PlatformStats(
      platform: json['platform'] as String? ?? 'unknown',
      userCount: json['userCount'] as int? ?? 0,
      sessionCount: json['sessionCount'] as int? ?? 0,
      deviceCount: json['deviceCount'] as int? ?? 0,
      osVersions: Map<String, int>.from(
        osVersionsJson.map((key, value) => MapEntry(key, value as int)),
      ),
      deviceModels: Map<String, int>.from(
        deviceModelsJson.map((key, value) => MapEntry(key, value as int)),
      ),
    );
  }
}

class DeviceAnalytics {
  final List<PlatformStats> platforms;
  final Map<String, List<DeviceDetail>> deviceDetails;

  DeviceAnalytics({
    required this.platforms,
    required this.deviceDetails,
  });

  factory DeviceAnalytics.fromJson(Map<String, dynamic> json) {
    final platformsJson = json['platforms'] as List<dynamic>? ?? [];
    final deviceDetailsJson = json['deviceDetails'] as Map<String, dynamic>? ?? {};

    final platforms = platformsJson
        .map((p) => PlatformStats.fromJson(p as Map<String, dynamic>))
        .toList();

    final deviceDetails = <String, List<DeviceDetail>>{};
    deviceDetailsJson.forEach((platform, devicesJson) {
      final devices = (devicesJson as List<dynamic>)
          .map((d) => DeviceDetail.fromJson(d as Map<String, dynamic>))
          .toList();
      deviceDetails[platform] = devices;
    });

    return DeviceAnalytics(
      platforms: platforms,
      deviceDetails: deviceDetails,
    );
  }
}

