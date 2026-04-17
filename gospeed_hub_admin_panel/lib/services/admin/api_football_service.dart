import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'admin_api_service.dart';
import '../../models/admin/api_usage_model.dart';
import '../../constants/firestore_collections.dart';

/// Service for Football API usage management
/// Reads directly from Firestore, matching backend logic
class ApiFootballService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AdminApiService _apiService = AdminApiService();

  /// Get real-time authoritative account status from the provider
  Future<ApiAccountStatus> getAccountStatus() async {
    try {
      final response = await _apiService.get('/api/admin/api-football/status');
      if (response['success'] == true && response['data'] != null) {
        return ApiAccountStatus.fromJson(response['data']);
      }
      throw Exception('Failed to load authoritative account status');
    } catch (e) {
      print('Error fetching real API status: $e');
      rethrow;
    }
  }

  // Default quota limit (same as backend ApiFootballService.dailyLimit)
  static const int _defaultQuotaLimit = 100;

  /// Get API usage statistics
  /// [startDate] and [endDate] are optional
  /// If not provided, defaults to last 30 days (same as backend)
  Future<ApiUsageStats> getUsageStats({
    DateTime? startDate,
    DateTime? endDate,
    int? dailyLimit,
  }) async {
    try {
      // Parse date range (same as backend)
      DateTime queryStartDate;
      DateTime queryEndDate;

      if (startDate != null && endDate != null) {
        queryStartDate = DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
          0,
          0,
          0,
        );
        queryEndDate = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          23,
          59,
          59,
          999,
        );
      } else {
        // Default to last 30 days (same as backend)
        queryEndDate = DateTime.now();
        queryEndDate = DateTime(
          queryEndDate.year,
          queryEndDate.month,
          queryEndDate.day,
          23,
          59,
          59,
          999,
        );
        queryStartDate = queryEndDate.subtract(const Duration(days: 30));
        queryStartDate = DateTime(
          queryStartDate.year,
          queryStartDate.month,
          queryStartDate.day,
          0,
          0,
          0,
        );
      }

      // Calculate days in range for accurate quota percentage
      final daysInRange = queryEndDate.difference(queryStartDate).inDays + 1;

      // Get usage logs from Firestore for the date range (same as backend)
      // Backend uses 'requestTime' field
      final snapshot = await _firestore
          .collection(FirestoreCollections.apiUsage)
          .where(
            'requestTime',
            isGreaterThanOrEqualTo: Timestamp.fromDate(queryStartDate),
          )
          .where(
            'requestTime',
            isLessThanOrEqualTo: Timestamp.fromDate(queryEndDate),
          )
          .get();

      final logs = snapshot.docs.map((doc) => doc.data()).toList();
      final successful = logs.where((log) => log['success'] == true).length;
      final failed = logs.where((log) => log['success'] == false).length;
      final totalRequests = logs.length;

      // Calculate quota usage based on total range quota
      // For multi-day ranges, total quota = daily limit × number of days
      final quotaLimit = dailyLimit ?? _defaultQuotaLimit; // Use authoritative limit if available
      final totalQuotaForRange =
          quotaLimit * daysInRange; // e.g., 7,500 × 30 = 225,000
      final quotaUsed =
          totalRequests; // Use actual request count for percentage
      final quotaRemaining = totalQuotaForRange - quotaUsed > 0
          ? totalQuotaForRange - quotaUsed
          : 0;

      // Calculate total cost from logs (sum of individual costs) (same as backend)
      double totalCost = 0.0;
      for (var log in logs) {
        final cost = log['cost'];
        if (cost != null) {
          if (cost is num) {
            totalCost += cost.toDouble();
          } else if (cost is String) {
            totalCost += double.tryParse(cost) ?? 0.0;
          }
        }
      }

      // Calculate average response time (if available) (same as backend)
      final responseTimes = logs
          .where((log) => log['responseTime'] != null)
          .map((log) {
            final rt = log['responseTime'];
            if (rt is int) return rt;
            if (rt is num) return rt.toInt();
            return 0;
          })
          .toList();

      final avgResponseTime = responseTimes.isNotEmpty
          ? (responseTimes.reduce((a, b) => a + b) / responseTimes.length)
                .round()
          : 0;

      // Group by endpoint (same as backend)
      final Map<String, int> requestsByEndpoint = {};
      for (var log in logs) {
        final endpoint = log['endpoint'] as String? ?? 'unknown';
        requestsByEndpoint[endpoint] = (requestsByEndpoint[endpoint] ?? 0) + 1;
      }

      // Group by method (same as backend)
      final Map<String, int> requestsByMethod = {};
      for (var log in logs) {
        final method = log['method'] as String? ?? 'GET';
        requestsByMethod[method] = (requestsByMethod[method] ?? 0) + 1;
      }

      // Group by status code (same as backend)
      final Map<int, int> requestsByStatusCode = {};
      for (var log in logs) {
        final statusCode = log['statusCode'];
        int code = 200;
        if (statusCode is int) {
          code = statusCode;
        } else if (statusCode is num) {
          code = statusCode.toInt();
        }
        requestsByStatusCode[code] = (requestsByStatusCode[code] ?? 0) + 1;
      }

      // Build response (same format as backend)
      return ApiUsageStats(
        totalRequests: totalRequests,
        successfulRequests: successful,
        failedRequests: failed,
        quotaUsed: quotaUsed, // Total requests in range
        quotaRemaining: quotaRemaining,
        quotaLimit: totalQuotaForRange, // Total quota for the range
        totalCost: double.parse(totalCost.toStringAsFixed(2)),
        averageResponseTime: avgResponseTime.toDouble(),
        requestsByEndpoint: requestsByEndpoint,
        requestsByMethod: requestsByMethod,
        requestsByStatusCode: requestsByStatusCode,
        daysInRange: daysInRange, // Pass context for display
      );
    } catch (e) {
      print('Error fetching API usage stats: $e');
      rethrow;
    }
  }

  /// Get API quota information
  /// Reads directly from Firestore for today's usage (same as backend)
  Future<Map<String, dynamic>> getQuota() async {
    try {
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day, 0, 0, 0);
      final tomorrow = todayStart.add(const Duration(days: 1));

      // API usage logs are written with 'requestTime' (see backend ApiFootballService.logApiUsage()).
      // Using requestTime here keeps quota consistent with usage stats + request logs.
      final snapshot = await _firestore
          .collection(FirestoreCollections.apiUsage)
          .where(
            'requestTime',
            isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart),
          )
          .where('requestTime', isLessThan: Timestamp.fromDate(tomorrow))
          .get();

      // Get actual quota limit (same as backend)
      final quotaLimit = _defaultQuotaLimit;
      final quotaUsed = snapshot.size;
      final quotaRemaining = quotaLimit - quotaUsed > 0
          ? quotaLimit - quotaUsed
          : 0;

      // Calculate reset date (next day at midnight) (same as backend)
      final resetDate = tomorrow;

      return {
        'quotaUsed': quotaUsed,
        'quotaLimit': quotaLimit,
        'quotaRemaining': quotaRemaining,
        'resetDate': resetDate.toIso8601String(),
      };
    } catch (e) {
      print('Error fetching quota: $e');
      rethrow;
    }
  }

  /// Get API request logs
  /// [startDate] and [endDate] are optional
  /// Reads directly from Firestore (same as backend)
  Future<List<ApiUsageLog>> getRequestLogs({
    int limit = 100,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      Query query = _firestore
          .collection(FirestoreCollections.apiUsage)
          .orderBy('requestTime', descending: true);

      // Apply date range filter if provided (same as backend)
      if (startDate != null && endDate != null) {
        final start = DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
          0,
          0,
          0,
        );
        final end = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          23,
          59,
          59,
          999,
        );

        // When filtering by requestTime, we need to orderBy the same field
        // Firestore requires where clauses before orderBy when using the same field
        query = _firestore
            .collection(FirestoreCollections.apiUsage)
            .where(
              'requestTime',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start),
            )
            .where('requestTime', isLessThanOrEqualTo: Timestamp.fromDate(end))
            .orderBy('requestTime', descending: true);
      }

      final snapshot = await query.limit(limit).get();

      final List<ApiUsageLog> logs = [];
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final requestTime = data['requestTime'];

        // Convert Firestore Timestamp to DateTime (same as backend)
        DateTime requestTimeDate;
        if (requestTime is Timestamp) {
          requestTimeDate = requestTime.toDate();
        } else if (requestTime is DateTime) {
          requestTimeDate = requestTime;
        } else {
          requestTimeDate = DateTime.now();
        }

        // Build log data (same format as backend)
        final logData = <String, dynamic>{
          'logId': doc.id,
          ...data,
          'requestTime': requestTimeDate,
          // Also include as 'timestamp' for model compatibility (same as backend)
          'timestamp': requestTimeDate,
        };

        logs.add(ApiUsageLog.fromJson(logData));
      }

      return logs;
    } catch (e) {
      print('Error fetching request logs: $e');
      rethrow;
    }
  }

  /// Trigger a live sync of all teams and standings
  Future<Map<String, dynamic>> syncTeams() async {
    return await _apiService.post('/api/admin/api-football/sync/teams', {});
  }

  /// Trigger a live sync of all fixtures
  Future<Map<String, dynamic>> syncFixtures({String? season}) async {
    return await _apiService.post('/api/admin/api-football/sync/fixtures', {
      if (season != null) 'season': season,
    });
  }

  /// Trigger a comprehensive system-wide sync
  Future<Map<String, dynamic>> syncFull({String? season}) async {
    return await _apiService.post('/api/admin/api-football/sync/full', {
      if (season != null) 'season': season,
    });
  }

  /// Trigger a live sync of player statistics (background task)
  Future<Map<String, dynamic>> syncStatistics({String? season}) async {
    return await _apiService.post('/api/admin/api-football/sync/statistics', {
      if (season != null) 'season': season,
    });
  }
}
