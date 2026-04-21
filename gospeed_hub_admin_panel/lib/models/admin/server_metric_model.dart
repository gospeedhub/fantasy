import 'package:flutter/foundation.dart';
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

  factory ServerMetric.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return ServerMetric(
        metricId: 'empty',
        timestamp: DateTime.now(),
        cpuUsage: 0,
        memoryUsage: 0,
        memoryAvailable: 0,
        networkIn: 0,
        networkOut: 0,
        databaseQueries: 0,
        apiResponseTime: 0,
        p95Latency: 0,
        errorRate: 0,
        activeConnections: 0,
        totalInvocations: 0,
      );
    }
    
    try {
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
        metricId: json['metricId'] as String? ?? 'unknown',
        timestamp: timestamp,
        cpuUsage: _parseNum(json['cpuUsage']),
        memoryUsage: _parseNum(json['memoryUsage']),
        memoryAvailable: _parseInt(json['memoryAvailable']),
        networkIn: _parseInt(json['networkIn']),
        networkOut: _parseInt(json['networkOut']),
        databaseQueries: _parseInt(json['databaseQueries']),
        apiResponseTime: _parseNum(json['apiResponseTime']),
        p95Latency: _parseNum(json['p95Latency']),
        errorRate: _parseNum(json['errorRate']),
        activeConnections: _parseInt(json['activeConnections']),
        totalInvocations: _parseInt(json['totalInvocations']),
        metadata: json['metadata'] as Map<String, dynamic>?,
      );
    } catch (e, stack) {
      debugPrint('[ERROR] ServerMetric.fromJson: Failed to parse metric JSON: $e');
      debugPrint('[ERROR] JSON Payload: $json');
      // Return a safe fallback to prevent crashing the entire list
      return ServerMetric(
        metricId: 'error-${DateTime.now().millisecond}',
        timestamp: DateTime.now(),
        cpuUsage: 0,
        memoryUsage: 0,
        memoryAvailable: 0,
        networkIn: 0,
        networkOut: 0,
        databaseQueries: 0,
        apiResponseTime: 0,
        p95Latency: 0,
        errorRate: 0,
        activeConnections: 0,
        totalInvocations: 0,
      );
    }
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

  // --- Robust Parsers ---
  
  static double _parseNum(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) {
      // Handle scientific notation or monster strings
      final parsed = double.tryParse(value);
      if (parsed != null) {
        if (parsed.isInfinite) return 999999.9;
        return parsed;
      }
      final matches = RegExp(r"(\d+)$").firstMatch(value);
      if (matches != null) {
        return double.tryParse(matches.group(1)!) ?? 0.0;
      }
    }
    return 0.0;
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed != null) {
        if (parsed.isInfinite) return 2147483647;
        return parsed.toInt();
      }
      final matches = RegExp(r"(\d+)$").firstMatch(value);
      if (matches != null) {
        return int.tryParse(matches.group(1)!) ?? 0;
      }
    }
    return 0;
  }
}

class ServerHealth {
  final bool isHealthy;
  final String status;
  final String? statusMessage;
  final double uptime; // Percentage
  final DateTime lastCheck;
  final List<String> issues;
  final Map<String, dynamic>? details;

  ServerHealth({
    required this.isHealthy,
    required this.status,
    this.statusMessage,
    required this.uptime,
    required this.lastCheck,
    required this.issues,
    this.details,
  });

  factory ServerHealth.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return ServerHealth(
        isHealthy: true,
        status: 'healthy',
        statusMessage: 'All systems operational.',
        uptime: 100.0,
        lastCheck: DateTime.now(),
        issues: [],
      );
    }
    
    try {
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
        status: json['status'] as String? ?? 'healthy',
        statusMessage: json['statusMessage'] as String?,
        uptime: ServerMetric._parseNum(json['uptime']) == 0 ? 100.0 : ServerMetric._parseNum(json['uptime']),
        lastCheck: lastCheck,
        issues: List<String>.from(json['issues'] ?? []),
        details: json['details'] as Map<String, dynamic>?,
      );
    } catch (e) {
      debugPrint('[ERROR] ServerHealth.fromJson: $e');
      return ServerHealth(
        isHealthy: true,
        status: 'unknown',
        statusMessage: 'Error parsing health data.',
        uptime: 100.0,
        lastCheck: DateTime.now(),
        issues: [],
      );
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'isHealthy': isHealthy,
      'status': status,
      'statusMessage': statusMessage,
      'uptime': uptime,
      'lastCheck': lastCheck,
      'issues': issues,
      'details': details,
    };
  }
}
