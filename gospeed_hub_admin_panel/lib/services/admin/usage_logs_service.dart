import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../models/admin/usage_log_model.dart';
import '../../constants/firestore_collections.dart';

/// Service for application usage logs
/// Uses Firestore directly - no backend dependency
class UsageLogsService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get usage logs directly from Firestore with pagination
  Future<Map<String, dynamic>> getUsageLogs({
    int limit = 50,
    String? userId,
    String? activityType,
    DateTime? startDate,
    DateTime? endDate,
    String? startAfter,
  }) async {
    try {
      Query query = _firestore.collection(FirestoreCollections.usageLogs);
      
      // Apply date range filter first (most selective)
      if (startDate != null && endDate != null) {
        query = query
            .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
            .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
      }
      
      // Apply other filters
      if (userId != null && activityType != null) {
        query = query
            .where('userId', isEqualTo: userId)
            .where('activityType', isEqualTo: activityType);
      } else if (userId != null) {
        query = query.where('userId', isEqualTo: userId);
      } else if (activityType != null) {
        query = query.where('activityType', isEqualTo: activityType);
      }
      
      // Always order by timestamp
      query = query.orderBy('timestamp', descending: true);
      
      // Cursor-based pagination
      if (startAfter != null) {
        try {
          final startAfterDoc = await _firestore
              .collection(FirestoreCollections.usageLogs)
              .doc(startAfter)
              .get();
          if (startAfterDoc.exists) {
            query = query.startAfterDocument(startAfterDoc);
          }
        } catch (e) {
          print('[USAGE LOGS] Invalid startAfter cursor: $e');
        }
      }
      
      final pageSize = limit.clamp(1, 100);
      query = query.limit(pageSize);
      
      final snapshot = await query.get();
      final logs = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return AppUsageLog.fromJson({
          'logId': doc.id,
          'id': doc.id,
          ...data,
        });
      }).toList();

      // Must use Firestore document id for startAfterDocument — client-written
      // `logId` field can differ from doc.id (see main app usage_logging_service).
      final lastDocId =
          snapshot.docs.isNotEmpty ? snapshot.docs.last.id : null;

      return {
        'logs': logs,
        'hasMore': logs.length == pageSize,
        'lastDocId': lastDocId,
        'count': logs.length,
      };
    } catch (e) {
      print('[USAGE LOGS] Error fetching usage logs: $e');
      rethrow;
    }
  }

  /// Get total usage logs count for current filters (for pagination UI)
  Future<int> getUsageLogsCount({
    String? userId,
    String? activityType,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      Query query = _firestore.collection(FirestoreCollections.usageLogs);

      if (startDate != null && endDate != null) {
        query = query
            .where(
              'timestamp',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startDate),
            )
            .where(
              'timestamp',
              isLessThanOrEqualTo: Timestamp.fromDate(endDate),
            );
      }

      if (userId != null && activityType != null) {
        query = query
            .where('userId', isEqualTo: userId)
            .where('activityType', isEqualTo: activityType);
      } else if (userId != null) {
        query = query.where('userId', isEqualTo: userId);
      } else if (activityType != null) {
        query = query.where('activityType', isEqualTo: activityType);
      }

      final aggregateSnapshot = await query.count().get();
      return aggregateSnapshot.count ?? 0;
    } catch (e) {
      print('[USAGE LOGS] Error counting usage logs: $e');
      return 0;
    }
  }

  /// Get usage logs for specific user
  Future<List<AppUsageLog>> getUserUsageLogs(String userId, {int limit = 100}) async {
    try {
      final snapshot = await _firestore
          .collection(FirestoreCollections.usageLogs)
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return AppUsageLog.fromJson({
          'logId': doc.id,
          'id': doc.id,
          ...data,
        });
      }).toList();
    } catch (e) {
      print('[USAGE LOGS] Error fetching user logs: $e');
      rethrow;
    }
  }

  /// Get usage logs analytics - matches backend /api/admin/logs/usage/analytics
  Future<Map<String, dynamic>> getUsageAnalytics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      Query query = _firestore.collection(FirestoreCollections.usageLogs);
      
      // Apply date range filter if provided
      if (startDate != null && endDate != null) {
        query = query
            .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
            .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
      }

      // Compute exact KPI totals from full filtered dataset.
      final totalLogsCount =
          (await query.count().get()).count ?? 0;
      final screenViewsCount =
          (await query.where('activityType', isEqualTo: 'screen_view').count().get())
                  .count ??
              0;
      final actionsCount =
          (await query.where('activityType', isEqualTo: 'action').count().get())
                  .count ??
              0;
      final errorsCount =
          (await query.where('activityType', isEqualTo: 'error').count().get())
                  .count ??
              0;

      // Limit analytics query to prevent overload
      final analyticsLimit = (startDate != null && endDate != null) ? 5000 : 1000;
      final snapshot = await query.limit(analyticsLimit).get();
      
      // Calculate analytics in a single pass (efficient)
      int successful = 0;
      int failed = 0;
      final Set<String> uniqueUsersInSample = {};
      
      final Map<String, int> screenCounts = {};
      final Map<String, int> actionCounts = {};
      final Map<int, int> hourlyActivity = {};
      
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        
        // Success/failure counts
        final success = data['success'];
        if (success == true) {
          successful++;
        } else if (success == false) {
          failed++;
        }

        final userId = data['userId'] as String?;
        if (userId != null && userId.isNotEmpty) {
          uniqueUsersInSample.add(userId);
        }
        
        // Screen counts
        final screen = data['screen'] as String?;
        if (screen != null && screen.isNotEmpty) {
          screenCounts[screen] = (screenCounts[screen] ?? 0) + 1;
        }
        
        // Action counts
        final action = data['action'] as String?;
        if (action != null && action.isNotEmpty) {
          actionCounts[action] = (actionCounts[action] ?? 0) + 1;
        }
        
        // Hourly activity
        final timestamp = data['timestamp'];
        DateTime? dateTime;
        if (timestamp is Timestamp) {
          dateTime = timestamp.toDate();
        } else if (timestamp is String) {
          dateTime = DateTime.tryParse(timestamp);
        }
        if (dateTime != null) {
          final hour = dateTime.hour;
          hourlyActivity[hour] = (hourlyActivity[hour] ?? 0) + 1;
        }
      }
      
      // Sort and get top 10 screens
      final sortedScreens = screenCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topScreens = sortedScreens
          .take(10)
          .map((e) => {'screen': e.key, 'count': e.value})
          .toList();
      
      // Sort and get top 10 actions
      final sortedActions = actionCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topActions = sortedActions
          .take(10)
          .map((e) => {'action': e.key, 'count': e.value})
          .toList();
      
      // Return format that matches what the screen expects
      return {
        'summary': {
          'totalLogs': totalLogsCount,
          'screenViews': screenViewsCount,
          'actions': actionsCount,
          'errors': errorsCount,
          'successful': successful,
          'failed': failed,
          // Approximate from sampled docs. Screen overrides this with exact
          // platform user count from UsersAdminService for KPI display.
          'uniqueUsers': uniqueUsersInSample.length,
        },
        'topScreens': topScreens,
        'topActions': topActions,
        'hourlyActivity': hourlyActivity,
      };
    } catch (e) {
      print('[USAGE LOGS] Error fetching analytics: $e');
      return {
        'summary': {
          'totalLogs': 0,
          'screenViews': 0,
          'actions': 0,
          'errors': 0,
          'successful': 0,
          'failed': 0,
          'uniqueUsers': 0,
        },
        'topScreens': [],
        'topActions': [],
        'hourlyActivity': {},
      };
    }
  }
}
