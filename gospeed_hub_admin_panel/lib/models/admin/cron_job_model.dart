import 'package:cloud_firestore/cloud_firestore.dart';

class CronJob {
  final String jobId;
  final String jobName;
  final String description;
  final String schedule;
  final String? scheduleDescription; // Human-readable schedule description
  final bool isActive;
  final DateTime? lastExecutionTime;
  final DateTime? nextExecutionTime;
  final String? lastStatus; // 'success', 'failed', 'running'
  final int? lastDuration; // Milliseconds
  final String? lastErrorMessage;
  final int successCount;
  final int failureCount;
  final bool? isRunning; // Current running state from Firestore
  final Map<String, dynamic>? metadata;

  CronJob({
    required this.jobId,
    required this.jobName,
    required this.description,
    required this.schedule,
    this.scheduleDescription,
    required this.isActive,
    this.lastExecutionTime,
    this.nextExecutionTime,
    this.lastStatus,
    this.lastDuration,
    this.lastErrorMessage,
    required this.successCount,
    required this.failureCount,
    this.isRunning,
    this.metadata,
  });

  factory CronJob.fromJson(Map<String, dynamic> json) {
    // Helper function to parse date from various formats
    DateTime? _parseDate(dynamic value) {
      if (value == null) return null;

      // If it's already a DateTime, return it
      if (value is DateTime) return value;

      // If it's a Firestore Timestamp (safe check that works in release mode)
      if (value is Timestamp) {
        return value.toDate();
      }

      // If it's a Firestore Timestamp with toDate method (dynamic fallback)
      if (value is Map && value.containsKey('toDate')) {
        return (value as dynamic).toDate();
      }

      // If it has a toDate method (fallback for other timestamp-like objects)
      try {
        final result = (value as dynamic).toDate();
        if (result is DateTime) return result;
      } catch (e) {
        // Fall through to string parsing
      }

      // If it's a numeric timestamp (seconds or milliseconds)
      if (value is int || value is double) {
        // Heuristic: if value looks like seconds (10 digits) or milliseconds (13 digits)
        final asInt = value is int ? value : value.toInt();
        if (asInt.abs() > 9999999999) {
          // milliseconds
          return DateTime.fromMillisecondsSinceEpoch(asInt);
        } else {
          // seconds
          return DateTime.fromMillisecondsSinceEpoch(asInt * 1000);
        }
      }

      // If it's a Firestore-like map with seconds/nanoseconds fields (web serialization)
      if (value is Map &&
          (value.containsKey('seconds') || value.containsKey('_seconds'))) {
        try {
          final seconds = (value['seconds'] ?? value['_seconds']) as int;
          final nanoseconds =
              (value['nanoseconds'] ?? value['_nanoseconds']) as int? ?? 0;
          final millis = (seconds * 1000) + (nanoseconds ~/ 1000000);
          return DateTime.fromMillisecondsSinceEpoch(millis);
        } catch (e) {
          // ignore and fall through
        }
      }

      // If it's a string (ISO format), parse it
      if (value is String) {
        try {
          return DateTime.parse(value);
        } catch (e) {
          return null;
        }
      }

      return null;
    }

    return CronJob(
      jobId: json['jobId'] as String,
      jobName: json['jobName'] as String? ?? json['jobId'] as String,
      description: json['description'] as String? ?? '',
      schedule: json['schedule'] as String? ?? '',
      scheduleDescription: json['scheduleDescription'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      lastExecutionTime: _parseDate(json['lastExecutionTime']),
      nextExecutionTime: _parseDate(json['nextExecutionTime']),
      lastStatus: json['lastStatus'] as String?,
      lastDuration: json['lastDuration'] as int?,
      lastErrorMessage: json['lastErrorMessage'] as String?,
      successCount: json['successCount'] as int? ?? 0,
      failureCount: json['failureCount'] as int? ?? 0,
      isRunning: json['isRunning'] as bool?,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'jobId': jobId,
      'jobName': jobName,
      'description': description,
      'schedule': schedule,
      'isActive': isActive,
      'lastExecutionTime': lastExecutionTime,
      'nextExecutionTime': nextExecutionTime,
      'lastStatus': lastStatus,
      'lastDuration': lastDuration,
      'lastErrorMessage': lastErrorMessage,
      'successCount': successCount,
      'failureCount': failureCount,
      'isRunning': isRunning,
      'metadata': metadata,
    };
  }

  double get successRate {
    final total = successCount + failureCount;
    if (total == 0) return 0.0;
    return (successCount / total) * 100;
  }

  // Check both Firestore isRunning field and lastStatus for running state
  bool get isCurrentlyRunning => isRunning == true || lastStatus == 'running';
  bool get hasError => lastStatus == 'failed';
}

class CronJobLog {
  final String logId;
  final String jobId;
  final String jobName;
  final DateTime executionTime;
  final String status; // 'success', 'failed', 'running'
  final int duration; // Milliseconds
  final String? errorMessage;
  final Map<String, dynamic>? metadata;

  CronJobLog({
    required this.logId,
    required this.jobId,
    required this.jobName,
    required this.executionTime,
    required this.status,
    required this.duration,
    this.errorMessage,
    this.metadata,
  });

  factory CronJobLog.fromJson(Map<String, dynamic> json) {
    // Helper function to parse date from various formats
    DateTime _parseDate(dynamic value) {
      if (value == null) return DateTime.now();

      // If it's already a DateTime, return it
      if (value is DateTime) return value;

      // If it's a Firestore Timestamp (safe check that works in release mode)
      if (value is Timestamp) {
        return value.toDate();
      }

      // If it's a Firestore Timestamp with toDate method (dynamic fallback)
      if (value is Map && value.containsKey('toDate')) {
        return (value as dynamic).toDate();
      }

      // If it has a toDate method (fallback)
      try {
        final result = (value as dynamic).toDate();
        if (result is DateTime) return result;
      } catch (e) {
        // Fall through to string parsing
      }

      // If it's a string (ISO format), parse it
      if (value is String) {
        try {
          return DateTime.parse(value);
        } catch (e) {
          return DateTime.now();
        }
      }

      return DateTime.now();
    }

    return CronJobLog(
      logId: json['logId'] as String,
      jobId: json['jobId'] as String,
      jobName: json['jobName'] as String,
      executionTime: _parseDate(json['executionTime']),
      status: json['status'] as String,
      duration: json['duration'] as int? ?? 0,
      errorMessage: json['errorMessage'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'logId': logId,
      'jobId': jobId,
      'jobName': jobName,
      'executionTime': executionTime,
      'status': status,
      'duration': duration,
      'errorMessage': errorMessage,
      'metadata': metadata,
    };
  }
}
