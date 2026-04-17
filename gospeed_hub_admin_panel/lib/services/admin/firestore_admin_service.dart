import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../constants/firestore_collections.dart';

/// Service for direct Firestore queries in admin panel
/// Replaces backend API calls for read operations to reduce App Engine costs
/// Uses Firestore free tier (50K reads/day) instead of paid App Engine
class FirestoreAdminService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Cache for frequently accessed data
  final Map<String, _CacheEntry> _cache = {};
  static const Duration _cacheExpiration = Duration(minutes: 15);

  /// Get cached data or fetch fresh
  Future<T> _getCachedOrFetch<T>({
    required String cacheKey,
    required Future<T> Function() fetchFunction,
    Duration? expiration,
  }) async {
    final entry = _cache[cacheKey];
    final now = DateTime.now();

    if (entry != null &&
        now.difference(entry.timestamp) < (expiration ?? _cacheExpiration)) {
      return entry.data as T;
    }

    final data = await fetchFunction();
    _cache[cacheKey] = _CacheEntry(data: data, timestamp: now);
    return data;
  }

  /// Clear cache for a specific key or all cache
  void clearCache([String? key]) {
    if (key != null) {
      _cache.remove(key);
    } else {
      _cache.clear();
    }
  }

  /// Get user count (cached)
  Future<int> getUserCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('userCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'userCount',
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection(FirestoreCollections.users)
            .count()
            .get();
        return snapshot.count ?? 0;
      },
    );
  }

  /// Get admin user count (cached)
  Future<int> getAdminUserCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('adminUserCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'adminUserCount',
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection(FirestoreCollections.adminUsers)
            .where('isActive', isEqualTo: true)
            .count()
            .get();
        return snapshot.count ?? 0;
      },
    );
  }

  /// Get online users count (optimized)
  /// Uses count() aggregation from both collections instead of downloading docs
  Future<int> getOnlineUserCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('onlineUserCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'onlineUserCount',
      fetchFunction: () async {
        final usersSnapshot = await _firestore
            .collection(FirestoreCollections.users)
            .where('isOnline', isEqualTo: true)
            .count()
            .get();

        final adminSnapshot = await _firestore
            .collection(FirestoreCollections.adminUsers)
            .where('isOnline', isEqualTo: true)
            .count()
            .get();

        return (usersSnapshot.count ?? 0) + (adminSnapshot.count ?? 0);
      },
      expiration: const Duration(minutes: 1), // Short cache for real-time data
    );
  }

  /// Get total teams count (cached)
  Future<int> getTotalTeamsCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('totalTeamsCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'totalTeamsCount',
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection(FirestoreCollections.userTeams)
            .count()
            .get();
        return snapshot.count ?? 0;
      },
    );
  }

  /// Get active cron jobs count (cached)
  /// Note: Reads from 'cronJobs' collection (not 'cronJobLogs')
  Future<int> getActiveCronJobsCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('activeCronJobsCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'activeCronJobsCount',
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection('cronJobs')
            .where('isActive', isEqualTo: true)
            .count()
            .get();
        return snapshot.count ?? 0;
      },
    );
  }

  /// Get total cron jobs count (cached)
  /// Note: Reads from 'cronJobs' collection (not 'cronJobLogs')
  Future<int> getTotalCronJobsCount({bool forceRefresh = false}) async {
    if (forceRefresh) clearCache('totalCronJobsCount');

    return _getCachedOrFetch<int>(
      cacheKey: 'totalCronJobsCount',
      fetchFunction: () async {
        final snapshot = await _firestore.collection('cronJobs').count().get();
        return snapshot.count ?? 0;
      },
    );
  }

  /// Get server health from latest server metrics (cached)
  Future<Map<String, dynamic>> getServerHealth({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) clearCache('serverHealth');

    return _getCachedOrFetch<Map<String, dynamic>>(
      cacheKey: 'serverHealth',
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection(FirestoreCollections.serverMetrics)
            .orderBy('timestamp', descending: true)
            .limit(1)
            .get();

        if (snapshot.docs.isEmpty) {
          return {'healthy': true, 'status': 'unknown', 'lastCheck': null};
        }

        final data = snapshot.docs.first.data();
        return {
          'healthy': data['healthy'] ?? true,
          'status': data['status'] ?? 'unknown',
          'lastCheck': data['timestamp'],
        };
      },
      expiration: const Duration(
        seconds: 30,
      ), // Shorter cache for health checks
    );
  }

  /// Get latest server metrics
  Future<List<Map<String, dynamic>>> getServerMetricsHistory({
    int limit = 100,
    bool forceRefresh = false,
  }) async {
    final cacheKey = 'serverMetricsHistory_$limit';
    if (forceRefresh) clearCache(cacheKey);

    return _getCachedOrFetch<List<Map<String, dynamic>>>(
      cacheKey: cacheKey,
      fetchFunction: () async {
        final snapshot = await _firestore
            .collection(FirestoreCollections.serverMetrics)
            .orderBy('timestamp', descending: true)
            .limit(limit)
            .get();

        return snapshot.docs.map((doc) {
          final data = doc.data();
          return {'id': doc.id, ...data};
        }).toList();
      },
      expiration: const Duration(minutes: 2), // Shorter cache for metrics
    );
  }

  /// Get cron jobs with real-time updates (snapshot)
  /// Note: Backend stores jobs in 'cronJobs' collection (not 'cronJobLogs')
  Stream<List<Map<String, dynamic>>> getCronJobsStream() {
    return _firestore
        .collection('cronJobs')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            return {'id': doc.id, ...data};
          }).toList();
        });
  }

  /// Get running cron jobs stream (real-time)
  /// Note: Backend stores jobs in 'cronJobs' collection, checks 'isRunning' field
  Stream<List<Map<String, dynamic>>> getRunningCronJobsStream() {
    return _firestore
        .collection('cronJobs')
        .where('isRunning', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            return {'id': doc.id, ...data};
          }).toList();
        });
  }

  /// Get server metrics stream (real-time)
  Stream<List<Map<String, dynamic>>> getServerMetricsStream({int limit = 100}) {
    return _firestore
        .collection(FirestoreCollections.serverMetrics)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            return {'id': doc.id, ...data};
          }).toList();
        });
  }

  /// Get active season teams stream
  Stream<List<Map<String, dynamic>>> getActiveTeamsStream() {
    return _firestore.collection('teams').orderBy('name').snapshots().map((
      snapshot,
    ) {
      return snapshot.docs.map((doc) {
        final Map<String, dynamic> data = doc.data();
        return <String, dynamic>{'id': doc.id, ...data};
      }).toList();
    });
  }

  /// Get active season players stream (filtered by teamId if provided)
  Stream<List<Map<String, dynamic>>> getActivePlayersStream({String? teamId}) {
    Query query = _firestore.collection('players');
    if (teamId != null) {
      query = query.where('teamId', isEqualTo: teamId);
    }

    return query.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        return <String, dynamic>{'id': doc.id, ...data};
      }).toList();
    });
  }

  /// Get league standings stream for the current season
  Stream<List<Map<String, dynamic>>> getStandingsStream({
    String seasonId = '2025_26',
  }) {
    return _firestore
        .collection('standings')
        .doc(seasonId)
        .collection('teams')
        .orderBy('position')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final Map<String, dynamic> data = doc.data();
            return <String, dynamic>{'id': doc.id, ...data};
          }).toList();
        });
  }

  /// Get season-long statistics for a specific player
  Stream<Map<String, dynamic>?> getPlayerStatisticsStream(
    String playerId, {
    String seasonId = '2025_26',
  }) {
    return _firestore
        .collection('players')
        .doc(playerId)
        .collection('statistics')
        .doc(seasonId)
        .snapshots()
        .map((doc) => doc.exists ? doc.data() : null);
  }

  @override
  void onClose() {
    _cache.clear();
    super.onClose();
  }
}

/// Cache entry for storing cached data with timestamp
class _CacheEntry {
  final dynamic data;
  final DateTime timestamp;

  _CacheEntry({required this.data, required this.timestamp});
}
