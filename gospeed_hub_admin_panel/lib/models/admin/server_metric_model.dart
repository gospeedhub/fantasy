class ServerMetric {
  final String metricId;
  final DateTime timestamp;
  final double cpuUsage; // Percentage
  final double memoryUsage; // Percentage
  final int memoryAvailable; // Bytes
  final int networkIn; // Bytes
  final int networkOut; // Bytes
  final int databaseQueries;
  final double apiResponseTime; // p50 Latency (ms)
  final double p95Latency; // Peak Latency (ms)
  final double errorRate; // Percentage
  final int activeConnections; // Cold Starts Detected
  final int totalInvocations;
  final Map<String, dynamic>? metadata;

  ServerMetric({
    required this.metricId,
    required this.timestamp,
    required this.cpuUsage,
    required this.memoryUsage,
    required this.memoryAvailable,
    required this.networkIn,
    required this.networkOut,
    required this.databaseQueries,
    required this.apiResponseTime,
    required this.p95Latency,
    required this.errorRate,
    required this.activeConnections,
    required this.totalInvocations,
    this.metadata,
  });

  factory ServerMetric.fromJson(Map<String, dynamic> json) {
    // Handle both Firestore Timestamp and ISO string
    DateTime timestamp;
    final timestampValue = json['timestamp'];
    if (timestampValue is String) {
      timestamp = DateTime.parse(timestampValue);
    } else if (timestampValue != null &&
        timestampValue.toString().contains('toDate')) {
      // Firestore Timestamp
      timestamp = (timestampValue as dynamic).toDate();
    } else {
      timestamp = DateTime.now();
    }

    return ServerMetric(
      metricId: json['metricId'] as String,
      timestamp: timestamp,
      cpuUsage: (json['cpuUsage'] as num?)?.toDouble() ?? 0.0,
      memoryUsage: (json['memoryUsage'] as num?)?.toDouble() ?? 0.0,
      memoryAvailable: json['memoryAvailable'] as int? ?? 0,
      networkIn: json['networkIn'] as int? ?? 0,
      networkOut: json['networkOut'] as int? ?? 0,
      databaseQueries: json['databaseQueries'] as int? ?? 0,
      apiResponseTime: (json['apiResponseTime'] as num?)?.toDouble() ?? 0.0,
      p95Latency: (json['p95Latency'] as num?)?.toDouble() ?? 0.0,
      errorRate: (json['errorRate'] as num?)?.toDouble() ?? 0.0,
      activeConnections: json['activeConnections'] as int? ?? 0,
      totalInvocations: json['totalInvocations'] as int? ?? 0,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'metricId': metricId,
      'timestamp': timestamp,
      'cpuUsage': cpuUsage,
      'memoryUsage': memoryUsage,
      'memoryAvailable': memoryAvailable,
      'networkIn': networkIn,
      'networkOut': networkOut,
      'databaseQueries': databaseQueries,
      'apiResponseTime': apiResponseTime,
      'p95Latency': p95Latency,
      'errorRate': errorRate,
      'activeConnections': activeConnections,
      'totalInvocations': totalInvocations,
      'metadata': metadata,
    };
  }

  String get formattedMemoryAvailable {
    if (memoryAvailable < 1024) return '$memoryAvailable B';
    if (memoryAvailable < 1024 * 1024)
      return '${(memoryAvailable / 1024).toStringAsFixed(2)} KB';
    if (memoryAvailable < 1024 * 1024 * 1024) {
      return '${(memoryAvailable / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(memoryAvailable / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class ServerHealth {
  final bool isHealthy;
  final double uptime; // Percentage
  final DateTime lastCheck;
  final List<String> issues;
  final Map<String, dynamic>? details;

  ServerHealth({
    required this.isHealthy,
    required this.uptime,
    required this.lastCheck,
    required this.issues,
    this.details,
  });

  factory ServerHealth.fromJson(Map<String, dynamic> json) {
    // Handle both Firestore Timestamp and ISO string
    DateTime lastCheck;
    final lastCheckValue = json['lastCheck'];
    if (lastCheckValue is String) {
      lastCheck = DateTime.parse(lastCheckValue);
    } else if (lastCheckValue != null &&
        lastCheckValue.toString().contains('toDate')) {
      // Firestore Timestamp
      lastCheck = (lastCheckValue as dynamic).toDate();
    } else {
      lastCheck = DateTime.now();
    }

    return ServerHealth(
      isHealthy: json['isHealthy'] as bool? ?? true,
      uptime: (json['uptime'] as num?)?.toDouble() ?? 100.0,
      lastCheck: lastCheck,
      issues: List<String>.from(json['issues'] ?? []),
      details: json['details'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'isHealthy': isHealthy,
      'uptime': uptime,
      'lastCheck': lastCheck,
      'issues': issues,
      'details': details,
    };
  }
}
