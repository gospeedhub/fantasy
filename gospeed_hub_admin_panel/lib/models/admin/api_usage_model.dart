class ApiUsageLog {
  final String logId;
  final String endpoint;
  final String method;
  final DateTime requestTime;
  final int responseTime; // Milliseconds
  final int statusCode;
  final bool success;
  final String? errorMessage;
  final int quotaUsed;
  final double cost;
  final Map<String, dynamic>? metadata;

  ApiUsageLog({
    required this.logId,
    required this.endpoint,
    required this.method,
    required this.requestTime,
    required this.responseTime,
    required this.statusCode,
    required this.success,
    this.errorMessage,
    required this.quotaUsed,
    required this.cost,
    this.metadata,
  });

  factory ApiUsageLog.fromJson(Map<String, dynamic> json) {
    // Handle both Firestore Timestamp and ISO string
    // Backend uses 'timestamp' field, but model uses 'requestTime'
    DateTime requestTime;
    final requestTimeValue = json['requestTime'] ?? json['timestamp'];
    if (requestTimeValue is String) {
      try {
        requestTime = DateTime.parse(requestTimeValue);
      } catch (e) {
        requestTime = DateTime.now();
      }
    } else if (requestTimeValue != null &&
        requestTimeValue.toString().contains('toDate')) {
      // Firestore Timestamp
      try {
        requestTime = (requestTimeValue as dynamic).toDate();
      } catch (e) {
        requestTime = DateTime.now();
      }
    } else if (requestTimeValue != null) {
      // Try to parse as DateTime if it's already a DateTime object
      try {
        requestTime = requestTimeValue is DateTime
            ? requestTimeValue
            : DateTime.now();
      } catch (e) {
        requestTime = DateTime.now();
      }
    } else {
      requestTime = DateTime.now();
    }

    // Helper function to safely convert to double
    double _toDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) {
        try {
          return double.parse(value);
        } catch (e) {
          return 0.0;
        }
      }
      return 0.0;
    }

    return ApiUsageLog(
      logId: json['logId'] as String? ?? json['id'] as String? ?? '',
      endpoint: json['endpoint'] as String? ?? 'unknown',
      method: json['method'] as String? ?? 'GET',
      requestTime: requestTime,
      responseTime: json['responseTime'] as int? ?? 0,
      statusCode: json['statusCode'] as int? ?? 200,
      success: json['success'] as bool? ?? true,
      errorMessage: json['errorMessage'] as String?,
      quotaUsed: json['quotaUsed'] as int? ?? 1,
      cost: _toDouble(json['cost']),
      metadata: json['metadata'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'logId': logId,
      'endpoint': endpoint,
      'method': method,
      'requestTime': requestTime,
      'responseTime': responseTime,
      'statusCode': statusCode,
      'success': success,
      'errorMessage': errorMessage,
      'quotaUsed': quotaUsed,
      'cost': cost,
      'metadata': metadata,
    };
  }
}

class ApiUsageStats {
  final int totalRequests;
  final int successfulRequests;
  final int failedRequests;
  final int quotaUsed; // Average daily usage for multi-day ranges
  final int quotaRemaining;
  final int quotaLimit;
  final double totalCost;
  final double averageResponseTime;
  final Map<String, int> requestsByEndpoint;
  final Map<String, int> requestsByMethod;
  final Map<int, int> requestsByStatusCode;
  final int daysInRange; // Number of days in the filtered range

  ApiUsageStats({
    required this.totalRequests,
    required this.successfulRequests,
    required this.failedRequests,
    required this.quotaUsed,
    required this.quotaRemaining,
    required this.quotaLimit,
    required this.totalCost,
    required this.averageResponseTime,
    required this.requestsByEndpoint,
    required this.requestsByMethod,
    required this.requestsByStatusCode,
    this.daysInRange = 1, // Default to 1 day for backwards compatibility
  });

  factory ApiUsageStats.fromJson(Map<String, dynamic> json) {
    // Helper function to safely convert to double
    double _toDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) {
        try {
          return double.parse(value);
        } catch (e) {
          return 0.0;
        }
      }
      return 0.0;
    }

    return ApiUsageStats(
      totalRequests: json['totalRequests'] as int? ?? 0,
      successfulRequests: json['successfulRequests'] as int? ?? 0,
      failedRequests: json['failedRequests'] as int? ?? 0,
      quotaUsed: json['quotaUsed'] as int? ?? 0,
      quotaRemaining: json['quotaRemaining'] as int? ?? 0,
      quotaLimit: json['quotaLimit'] as int? ?? 0,
      totalCost: _toDouble(json['totalCost']),
      averageResponseTime: _toDouble(json['averageResponseTime']),
      requestsByEndpoint: Map<String, int>.from(
        json['requestsByEndpoint'] ?? {},
      ),
      requestsByMethod: Map<String, int>.from(json['requestsByMethod'] ?? {}),
      requestsByStatusCode: Map<int, int>.from(
        (json['requestsByStatusCode'] ?? {}).map(
          (k, v) => MapEntry(int.parse(k.toString()), v as int),
        ),
      ),
      daysInRange: json['daysInRange'] as int? ?? 1,
    );
  }

  double get successRate {
    if (totalRequests == 0) return 0.0;
    return (successfulRequests / totalRequests) * 100;
  }

  double get quotaUsagePercentage {
    if (quotaLimit == 0) return 0.0;
    return (quotaUsed / quotaLimit) * 100;
  }
}

class ApiAccountStatus {
  final int requestsUsed;
  final int requestsRemaining;
  final int dailyLimit;
  final String lastResetDate;
  final bool canMakeRequest;
  final String plan;
  final bool isRealData;

  ApiAccountStatus({
    required this.requestsUsed,
    required this.requestsRemaining,
    required this.dailyLimit,
    required this.lastResetDate,
    required this.canMakeRequest,
    required this.plan,
    required this.isRealData,
  });

  factory ApiAccountStatus.fromJson(Map<String, dynamic> json) {
    return ApiAccountStatus(
      requestsUsed: json['requestsUsed'] as int? ?? 0,
      requestsRemaining: json['requestsRemaining'] as int? ?? 0,
      dailyLimit: json['dailyLimit'] as int? ?? 100,
      lastResetDate: json['lastResetDate'] as String? ?? '',
      canMakeRequest: json['canMakeRequest'] as bool? ?? true,
      plan: json['plan'] as String? ?? 'Unknown',
      isRealData: json['isRealData'] as bool? ?? false,
    );
  }

  double get usagePercentage {
    if (dailyLimit == 0) return 0.0;
    return (requestsUsed / dailyLimit) * 100;
  }
}
