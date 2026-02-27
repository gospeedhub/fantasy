import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../constants/firestore_collections.dart';
import '../../models/admin/analytics_model.dart';
import '../../models/admin/session_analytics_models.dart';
import '../../services/admin/date_range_filter_service.dart';

/// Service for fetching analytics data for admin dashboard
class AnalyticsService extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get user activity data for the specified range
  /// [range] - 'hourly', 'daily', 'weekly', 'monthly', or 'custom'
  /// [customStartDate] - required if range is 'custom'
  /// [customEndDate] - required if range is 'custom'
  ///
  /// Returns data at the finest granularity:
  /// - hourly: data points for each hour (24 hours)
  /// - daily/weekly/monthly: data points for each day (not aggregated)
  Future<List<UserActivityData>> getUserActivityData({
    String range = 'weekly',
    DateTime? customStartDate,
    DateTime? customEndDate,
  }) async {
    // Calculate date range using DateRangeFilterService
    final dateRange = DateRangeFilterService.calculateDateRange(
      range: range,
      customStartDate: customStartDate,
      customEndDate: customEndDate,
    );

    final startDate = dateRange['startDate']!;
    final endDate = dateRange['endDate']!;

    // For hourly, aggregate by hour; otherwise aggregate by day
    final isHourly = range == 'hourly';

    try {
      final DateTime queryStart;
      final DateTime queryEnd;
      final Map<String, UserActivityData> activityMap = {};

      if (isHourly) {
        // For hourly: create data points for each hour in the last 24 hours
        queryStart = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          endDate.hour,
        ).subtract(const Duration(hours: 24));
        queryEnd = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          endDate.hour,
        );

        // Initialize activity map for all hours
        for (int i = 0; i < 24; i++) {
          final hour = queryStart.add(Duration(hours: i));
          final hourKey =
              '${hour.year}-${hour.month.toString().padLeft(2, '0')}-${hour.day.toString().padLeft(2, '0')}-${hour.hour.toString().padLeft(2, '0')}';
          activityMap[hourKey] = UserActivityData(
            date: DateTime(hour.year, hour.month, hour.day, hour.hour),
            logins: 0,
            registrations: 0,
            activeUsers: 0,
          );
        }
      } else {
        // For daily/weekly/monthly: create data points for each day
        queryStart = DateTime(startDate.year, startDate.month, startDate.day);
        queryEnd = DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          23,
          59,
          59,
        );

        final daysDifference = queryEnd.difference(queryStart).inDays;
        final actualDays = daysDifference + 1;

        // Initialize activity map for all days in range
        for (int i = 0; i < actualDays; i++) {
          final date = queryStart.add(Duration(days: i));
          final dateKey =
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          activityMap[dateKey] = UserActivityData(
            date: DateTime(date.year, date.month, date.day),
            logins: 0,
            registrations: 0,
            activeUsers: 0,
          );
        }
      }

      // Track registrations from createdAt field
      try {
        final usersSnapshot = await _firestore
            .collection('users')
            .where(
              'createdAt',
              isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart),
            )
            .where(
              'createdAt',
              isLessThanOrEqualTo: Timestamp.fromDate(queryEnd),
            )
            .get();

        for (var doc in usersSnapshot.docs) {
          final data = doc.data();
          final createdAt = data['createdAt'];
          if (createdAt == null) continue;

          DateTime date;
          if (createdAt is Timestamp) {
            date = createdAt.toDate();
          } else if (createdAt is DateTime) {
            date = createdAt;
          } else {
            continue;
          }

          String key;
          if (isHourly) {
            // Group by hour for hourly view
            final hourDate = DateTime(
              date.year,
              date.month,
              date.day,
              date.hour,
            );
            key =
                '${hourDate.year}-${hourDate.month.toString().padLeft(2, '0')}-${hourDate.day.toString().padLeft(2, '0')}-${hourDate.hour.toString().padLeft(2, '0')}';
          } else {
            // Group by day for daily/weekly/monthly view
            key =
                '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          }

          if (activityMap.containsKey(key)) {
            final existing = activityMap[key]!;
            final newRegistrations = math.max(0, existing.registrations + 1);
            activityMap[key] = UserActivityData(
              date: existing.date,
              logins: existing.logins,
              registrations: newRegistrations,
              activeUsers: existing.activeUsers,
            );
          }
        }
      } catch (e) {
        print('Error fetching registration data: $e');
      }

      // Track logins from userSessions collection - proper login counting
      try {
        // Query sessions started in the date range
        final sessionsSnapshot = await _firestore
            .collection('userSessions')
            .where(
              'startedAt',
              isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart),
            )
            .where(
              'startedAt',
              isLessThanOrEqualTo: Timestamp.fromDate(queryEnd),
            )
            .get();

        // Count unique logins per time period
        final Map<String, Set<String>> periodLogins =
            {}; // key -> Set of userIds

        for (var doc in sessionsSnapshot.docs) {
          final data = doc.data();
          final startedAt = data['startedAt'];
          if (startedAt == null) continue;

          DateTime sessionDate;
          if (startedAt is Timestamp) {
            sessionDate = startedAt.toDate();
          } else if (startedAt is DateTime) {
            sessionDate = startedAt;
          } else {
            continue;
          }

          // Only count sessions within our date range
          if (sessionDate.isBefore(queryStart) ||
              sessionDate.isAfter(queryEnd)) {
            continue;
          }

          final userId = data['userId'] as String?;
          if (userId == null) continue;

          String key;
          if (isHourly) {
            // Group by hour for hourly view
            final hourDate = DateTime(
              sessionDate.year,
              sessionDate.month,
              sessionDate.day,
              sessionDate.hour,
            );
            key =
                '${hourDate.year}-${hourDate.month.toString().padLeft(2, '0')}-${hourDate.day.toString().padLeft(2, '0')}-${hourDate.hour.toString().padLeft(2, '0')}';
          } else {
            // Group by day for daily/weekly/monthly view
            key =
                '${sessionDate.year}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}';
          }

          // Count unique users per period (one login per user per period)
          if (!periodLogins.containsKey(key)) {
            periodLogins[key] = <String>{};
          }
          periodLogins[key]!.add(userId);
        }

        // Update activity map with login counts
        for (var entry in periodLogins.entries) {
          final key = entry.key;
          final uniqueLogins = entry.value.length;

          if (activityMap.containsKey(key)) {
            final existing = activityMap[key]!;
            activityMap[key] = UserActivityData(
              date: existing.date,
              logins: math.max(0, uniqueLogins),
              registrations: existing.registrations,
              activeUsers: existing.activeUsers,
            );
          }
        }
      } catch (e) {
        print('Error fetching login data from sessions: $e');
        // Do NOT fallback to reading all users - it's too expensive
      }

      // Always return data at the finest granularity (hourly or daily)
      // This allows the chart to draw smooth curves between all data points
      final List<UserActivityData> result = activityMap.values.toList();
      result.sort((a, b) => a.date.compareTo(b.date));

      // Ensure all values are non-negative
      final cleanedResult = result.map((data) {
        return UserActivityData(
          date: data.date,
          logins: math.max(0, data.logins),
          registrations: math.max(0, data.registrations),
          activeUsers: math.max(0, data.activeUsers),
        );
      }).toList();

      print(
        '[AnalyticsService] Range: $range, Granularity: ${isHourly ? "hourly" : "daily"}',
      );
      print('[AnalyticsService] Returning ${cleanedResult.length} data points');
      if (cleanedResult.isNotEmpty) {
        print(
          '[AnalyticsService] Date range: ${cleanedResult.first.date} to ${cleanedResult.last.date}',
        );
      }

      return cleanedResult;
    } catch (e) {
      print('Error fetching user activity data: $e');
      return [];
    }
  }

  /// Get top users by category
  Future<List<TopUser>> getTopUsers({
    String category = 'overall', // 'overall', 'gameweek', 'season'
    int limit = 10,
  }) async {
    try {
      switch (category) {
        case 'gameweek':
          return _getTopGameweekUsers(limit: limit);
        case 'season':
          return _getTopSeasonUsers(limit: limit);
        default:
          return _getTopOverallUsers(limit: limit);
      }
    } catch (e) {
      print('Error fetching top users: $e');
      return [];
    }
  }

  Future<List<TopUser>> _getTopOverallUsers({required int limit}) async {
    final snapshot = await _firestore
        .collection('userPoints')
        .orderBy('totalPoints', descending: true)
        .limit(limit)
        .get();

    final List<String> userIds = snapshot.docs.map((doc) => doc.id).toList();
    final userProfiles = await _getBatchUserProfiles(userIds);

    final List<TopUser> topUsers = [];
    int rank = 1;

    for (var doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>? ?? <String, dynamic>{};
      final userId = doc.id;
      final userProfile = userProfiles[userId] ?? {};

      final currentRank = rank;
      final previousRank = data['previousRank'] as int? ?? currentRank;

      topUsers.add(
        TopUser(
          userId: userId,
          displayName: userProfile['displayName'] ?? 'Unknown',
          email: userProfile['email'] ?? '',
          photoURL: userProfile['photoURL'],
          overallPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
          gameweekPoints: (data['gameweekPoints'] as num?)?.toInt() ?? 0,
          seasonPoints: (data['seasonPoints'] as num?)?.toInt() ?? 0,
          rank: currentRank,
          previousRank: previousRank,
          trend: _calculateTrend(currentRank, previousRank),
        ),
      );

      rank++;
    }

    return topUsers;
  }

  Future<List<TopUser>> _getTopGameweekUsers({required int limit}) async {
    final context = await _getSeasonContext();
    final safeSeason = context['safeSeason'] as String;
    final currentGameweek = context['gameweek'] as int;

    // First, try to get current gameweek rankings
    final docId = '${currentGameweek}_$safeSeason';
    var doc = await _firestore
        .collection(FirestoreCollections.gameweekRankings)
        .doc(docId)
        .get();

    // If current gameweek doesn't exist or has no data, find the latest available gameweek
    final currentRankings = doc.data()?['rankings'] as List<dynamic>? ?? [];
    if (!doc.exists || currentRankings.isEmpty) {
      print(
        '[INFO] Current gameweek $currentGameweek not found, searching for latest available gameweek...',
      );

      // Query all gameweekRankings documents for this season
      final allRankingsSnapshot = await _firestore
          .collection(FirestoreCollections.gameweekRankings)
          .get();

      int latestGameweek = 0;
      Map<String, dynamic>? latestRankingsData;

      // Find the latest gameweek with data
      for (var rankingDoc in allRankingsSnapshot.docs) {
        final docIdParts = rankingDoc.id.split('_');
        if (docIdParts.length < 2) continue;

        // Check if this document is for the current season
        final seasonPart = docIdParts.sublist(1).join('_');
        if (seasonPart != safeSeason) continue;

        // Extract gameweek number
        final gameweekStr = docIdParts[0];
        final gameweek = int.tryParse(gameweekStr);
        if (gameweek == null) continue;

        // Check if this document has rankings data
        final data = rankingDoc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        final rankings = (data['rankings'] as List<dynamic>? ?? []);
        if (rankings.isEmpty) continue;

        // Update latest if this is a higher gameweek
        if (gameweek > latestGameweek) {
          latestGameweek = gameweek;
          latestRankingsData = data;
        }
      }

      // If we found a latest gameweek with data, use it
      if (latestRankingsData != null && latestGameweek > 0) {
        print('[INFO] Using latest available gameweek: $latestGameweek');
        // Use the latest rankings data directly
        final rankings =
            (latestRankingsData['rankings'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>();

        return _buildTopUsersFromRankings(rankings, limit);
      } else {
        // No gameweek rankings found at all
        print('[WARNING] No gameweek rankings found for season $safeSeason');
        return [];
      }
    }

    final rankings = (doc.data()?['rankings'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    if (rankings.isEmpty) {
      return [];
    }

    return _buildTopUsersFromRankings(rankings, limit);
  }

  /// Helper method to build TopUser list from rankings data
  Future<List<TopUser>> _buildTopUsersFromRankings(
    List<Map<String, dynamic>> rankings,
    int limit,
  ) async {
    final List<TopUser> topUsers = [];
    final List<String> userIds = rankings
        .take(limit)
        .map((r) => r['userId'] as String? ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    final userProfiles = await _getBatchUserProfiles(userIds);

    for (final ranking in rankings.take(limit)) {
      final userId = ranking['userId'] as String? ?? '';
      if (userId.isEmpty) continue;

      final userProfile = userProfiles[userId] ?? {};
      final displayName =
          userProfile['displayName'] ??
          ranking['displayName'] as String? ??
          'Unknown';

      final currentRank =
          (ranking['rank'] as num?)?.toInt() ?? topUsers.length + 1;
      final previousRank =
          (ranking['previousRank'] as num?)?.toInt() ?? currentRank;

      topUsers.add(
        TopUser(
          userId: userId,
          displayName: displayName,
          email: userProfile['email'] ?? '',
          photoURL: userProfile['photoURL'],
          overallPoints: 0,
          gameweekPoints: (ranking['gameweekPoints'] as num?)?.toInt() ?? 0,
          seasonPoints: 0,
          rank: currentRank,
          previousRank: previousRank,
          trend: _calculateTrend(currentRank, previousRank),
        ),
      );
    }

    return topUsers;
  }

  Future<List<TopUser>> _getTopSeasonUsers({required int limit}) async {
    final context = await _getSeasonContext();
    final doc = await _firestore
        .collection(FirestoreCollections.seasonalRankings)
        .doc(context['safeSeason'] as String)
        .get();

    if (!doc.exists) return [];
    final rankings = (doc.data()?['rankings'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    final List<TopUser> topUsers = [];
    final List<String> userIds = rankings
        .take(limit)
        .map((r) => r['userId'] as String? ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    final userProfiles = await _getBatchUserProfiles(userIds);

    for (final ranking in rankings.take(limit)) {
      final userId = ranking['userId'] as String? ?? '';
      if (userId.isEmpty) continue;

      final userProfile = userProfiles[userId] ?? {};
      final displayName =
          userProfile['displayName'] ??
          ranking['displayName'] as String? ??
          'Unknown';

      final currentRank =
          (ranking['rank'] as num?)?.toInt() ?? topUsers.length + 1;
      final previousRank =
          (ranking['previousRank'] as num?)?.toInt() ?? currentRank;

      topUsers.add(
        TopUser(
          userId: userId,
          displayName: displayName,
          email: userProfile['email'] ?? '',
          photoURL: userProfile['photoURL'],
          overallPoints: 0,
          gameweekPoints: 0,
          seasonPoints:
              (ranking['totalSeasonPoints'] as num?)?.toInt() ??
              (ranking['seasonPoints'] as num?)?.toInt() ??
              0,
          rank: currentRank,
          previousRank: previousRank,
          trend: _calculateTrend(currentRank, previousRank),
        ),
      );
    }

    return topUsers;
  }

  Future<Map<String, dynamic>> _getSeasonContext() async {
    final configDoc = await _firestore
        .collection('systemConfig')
        .doc('gameweekConfig')
        .get();

    final data = configDoc.data() ?? {};
    final season = data['season'] as String? ?? '2025/26';
    final safeSeason = season.replaceAll('/', '-');
    final gameweek = data['currentGameweek'] as int? ?? 1;

    return {'season': season, 'safeSeason': safeSeason, 'gameweek': gameweek};
  }

  /// Get session overview analytics directly from Firestore (no backend API)
  Future<SessionAnalyticsOverview?> getSessionOverviewAnalytics({
    String range = '7d',
    String groupBy = 'day',
    String? startDate,
    String? endDate,
  }) async {
    try {
      // Calculate date range
      final dateRange = DateRangeFilterService.calculateDateRange(
        range: range,
        customStartDate: startDate != null ? DateTime.parse(startDate) : null,
        customEndDate: endDate != null ? DateTime.parse(endDate) : null,
      );

      final queryStart = dateRange['startDate']!;
      final queryEnd = dateRange['endDate']!;

      // Query sessions from Firestore
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .where(
            'startedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart),
          )
          .where('startedAt', isLessThanOrEqualTo: Timestamp.fromDate(queryEnd))
          .get();

      // Process sessions locally
      final sessions = sessionsSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'sessionId': doc.id,
          'userId': data['userId'],
          'startedAt': data['startedAt'],
          'endedAt': data['endedAt'],
          'durationSeconds': data['durationSeconds'] ?? 0,
          'isActive': data['isActive'] ?? false,
        };
      }).toList();

      // Calculate summary
      final uniqueUsers = sessions
          .map((s) => s['userId'] as String)
          .toSet()
          .length;
      final totalSessions = sessions.length;
      final totalDuration = sessions.fold<int>(
        0,
        (sum, s) => sum + (s['durationSeconds'] as int? ?? 0),
      );
      final avgDuration = totalSessions > 0
          ? totalDuration ~/ totalSessions
          : 0;
      final longestSession = sessions.isEmpty
          ? 0
          : sessions
                .map((s) => s['durationSeconds'] as int? ?? 0)
                .reduce((a, b) => a > b ? a : b);
      final activeNow = sessions.where((s) => s['isActive'] == true).length;

      // Count multi-login users (users with more than 1 session)
      final userSessionCounts = <String, int>{};
      for (var session in sessions) {
        final userId = session['userId'] as String?;
        if (userId != null) {
          userSessionCounts[userId] = (userSessionCounts[userId] ?? 0) + 1;
        }
      }
      final multiLoginUsers = userSessionCounts.values
          .where((count) => count > 1)
          .length;

      // Group into buckets based on groupBy
      final buckets = <SessionAnalyticsBucket>[];
      final bucketMap = <String, Map<String, dynamic>>{};

      for (var session in sessions) {
        final startedAt = session['startedAt'];
        DateTime sessionDate;
        if (startedAt is Timestamp) {
          sessionDate = startedAt.toDate();
        } else if (startedAt is DateTime) {
          sessionDate = startedAt;
        } else {
          continue;
        }

        String bucketKey;
        DateTime bucketStart;

        if (groupBy == 'hour') {
          bucketStart = DateTime(
            sessionDate.year,
            sessionDate.month,
            sessionDate.day,
            sessionDate.hour,
          );
          bucketKey =
              '${bucketStart.year}-${bucketStart.month.toString().padLeft(2, '0')}-${bucketStart.day.toString().padLeft(2, '0')}-${bucketStart.hour.toString().padLeft(2, '0')}';
        } else {
          bucketStart = DateTime(
            sessionDate.year,
            sessionDate.month,
            sessionDate.day,
          );
          bucketKey =
              '${bucketStart.year}-${bucketStart.month.toString().padLeft(2, '0')}-${bucketStart.day.toString().padLeft(2, '0')}';
        }

        if (!bucketMap.containsKey(bucketKey)) {
          bucketMap[bucketKey] = {
            'periodStart': bucketStart,
            'sessionCount': 0,
            'loginCount': 0,
            'uniqueUsers': <String>{},
            'totalDuration': 0,
          };
        }

        final bucket = bucketMap[bucketKey]!;
        bucket['sessionCount'] = (bucket['sessionCount'] as int) + 1;
        bucket['loginCount'] = (bucket['loginCount'] as int) + 1;
        (bucket['uniqueUsers'] as Set<String>).add(session['userId'] as String);
        bucket['totalDuration'] =
            (bucket['totalDuration'] as int) +
            (session['durationSeconds'] as int? ?? 0);
      }

      // Convert bucket map to list
      for (var entry in bucketMap.entries) {
        final bucket = entry.value;
        final uniqueUsersInBucket =
            (bucket['uniqueUsers'] as Set<String>).length;
        final totalDurationInBucket = bucket['totalDuration'] as int;
        final sessionCount = bucket['sessionCount'] as int;

        buckets.add(
          SessionAnalyticsBucket(
            periodStart: bucket['periodStart'] as DateTime,
            sessionCount: sessionCount,
            loginCount: bucket['loginCount'] as int,
            uniqueUsers: uniqueUsersInBucket,
            avgDurationSeconds: sessionCount > 0
                ? totalDurationInBucket ~/ sessionCount
                : 0,
            totalDurationSeconds: totalDurationInBucket,
          ),
        );
      }

      // Sort buckets by periodStart
      buckets.sort((a, b) => a.periodStart.compareTo(b.periodStart));

      // Build response
      return SessionAnalyticsOverview(
        rangeStart: queryStart,
        rangeEnd: queryEnd,
        groupBy: groupBy,
        summary: SessionAnalyticsSummary(
          totalSessions: totalSessions,
          uniqueUsers: uniqueUsers,
          totalDurationSeconds: totalDuration,
          avgSessionSeconds: avgDuration,
          longestSessionSeconds: longestSession,
          multiLoginUsers: multiLoginUsers,
          activeNow: activeNow,
        ),
        buckets: buckets,
      );
    } catch (e) {
      print('Error fetching session overview analytics from Firestore: $e');
      rethrow;
    }
  }

  /// Get heavy session users directly from Firestore (no backend API)
  Future<List<HeavySessionUser>> getHeavySessionUsers({
    String range = '30d',
    String metric = 'duration',
    int limit = 10,
    String? startDate,
    String? endDate,
  }) async {
    try {
      // Calculate date range
      final dateRange = DateRangeFilterService.calculateDateRange(
        range: range,
        customStartDate: startDate != null ? DateTime.parse(startDate) : null,
        customEndDate: endDate != null ? DateTime.parse(endDate) : null,
      );

      final queryStart = dateRange['startDate']!;
      final queryEnd = dateRange['endDate']!;

      // Query sessions from Firestore
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .where(
            'startedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart),
          )
          .where('startedAt', isLessThanOrEqualTo: Timestamp.fromDate(queryEnd))
          .get();

      // Aggregate by user
      final userStats = <String, Map<String, dynamic>>{};

      for (var doc in sessionsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] as String?;
        if (userId == null) continue;

        if (!userStats.containsKey(userId)) {
          userStats[userId] = {
            'userId': userId,
            'sessionCount': 0, // All sessions (including auto-restore)
            'loginCount': 0, // Actual logins only (excluding auto-restore)
            'totalDuration': 0,
            'avgDuration': 0,
            'longestSession': 0,
          };
        }

        final stats = userStats[userId]!;
        stats['sessionCount'] = (stats['sessionCount'] as int) + 1;

        // Count as login only if not auto-restore
        final loginMethod = data['loginMethod'] as String?;
        final isActualLogin =
            loginMethod != null && loginMethod != 'google_silent';
        if (isActualLogin) {
          stats['loginCount'] = (stats['loginCount'] as int) + 1;
        }

        final duration = data['durationSeconds'] as int? ?? 0;
        stats['totalDuration'] = (stats['totalDuration'] as int) + duration;
        if (duration > (stats['longestSession'] as int)) {
          stats['longestSession'] = duration;
        }
      }

      // Calculate averages and get user profiles in batch
      final heavyUsers = <HeavySessionUser>[];
      final List<String> userIds = userStats.keys.toList();
      final userProfiles = await _getBatchUserProfiles(userIds);

      for (var entry in userStats.entries) {
        final userId = entry.key;
        final stats = entry.value;
        final sessionCount = stats['sessionCount'] as int;
        final loginCount = stats['loginCount'] as int;
        final totalDuration = stats['totalDuration'] as int;

        stats['avgDuration'] = sessionCount > 0
            ? totalDuration ~/ sessionCount
            : 0;

        // Get user profile from batch
        final profile = userProfiles[userId] ?? {};

        // Get last active time from sessions
        DateTime? lastActiveAt;
        final userSessions = sessionsSnapshot.docs
            .where((doc) => doc.data()['userId'] == userId)
            .toList();
        if (userSessions.isNotEmpty) {
          final lastSession = userSessions.first;
          final lastActivity = lastSession.data()['lastActivityAt'];
          if (lastActivity != null) {
            if (lastActivity is Timestamp) {
              lastActiveAt = lastActivity.toDate();
            } else if (lastActivity is DateTime) {
              lastActiveAt = lastActivity;
            }
          }
        }

        // For 'sessions' metric (which is really "logins"), use loginCount
        // For other metrics, keep sessionCount (includes auto-restore)
        final displayCount = metric == 'sessions' ? loginCount : sessionCount;

        heavyUsers.add(
          HeavySessionUser(
            userId: userId,
            displayName: profile['displayName'] ?? 'Unknown',
            email: profile['email'] ?? '',
            photoURL: profile['photoURL'],
            sessionCount: displayCount, // Use loginCount for 'sessions' metric
            totalDurationSeconds: totalDuration,
            avgSessionSeconds: stats['avgDuration'] as int,
            longestSessionSeconds: stats['longestSession'] as int,
            totalActions: 0, // Not available from sessions alone
            lastActiveAt: lastActiveAt ?? DateTime.now(),
          ),
        );
      }

      // Sort by metric
      if (metric == 'duration') {
        heavyUsers.sort(
          (a, b) => b.totalDurationSeconds.compareTo(a.totalDurationSeconds),
        );
      } else if (metric == 'sessions') {
        heavyUsers.sort((a, b) => b.sessionCount.compareTo(a.sessionCount));
      } else if (metric == 'avgDuration') {
        heavyUsers.sort(
          (a, b) => b.avgSessionSeconds.compareTo(a.avgSessionSeconds),
        );
      }

      return heavyUsers.take(limit).toList();
    } catch (e) {
      print('Error fetching heavy session users from Firestore: $e');
      return [];
    }
  }

  /// Get recent sessions directly from Firestore (no backend API)
  Future<List<SessionRecord>> getRecentSessions({
    String range = '7d',
    int limit = 25,
    String? startDate,
    String? endDate,
  }) async {
    try {
      // Calculate date range
      final dateRange = DateRangeFilterService.calculateDateRange(
        range: range,
        customStartDate: startDate != null ? DateTime.parse(startDate) : null,
        customEndDate: endDate != null ? DateTime.parse(endDate) : null,
      );

      final queryStart = dateRange['startDate']!;
      final queryEnd = dateRange['endDate']!;

      // Query recent sessions from Firestore
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .where(
            'startedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart),
          )
          .where('startedAt', isLessThanOrEqualTo: Timestamp.fromDate(queryEnd))
          .orderBy('startedAt', descending: true)
          .limit(limit)
          .get();

      // Convert to SessionRecord objects
      final sessions = <SessionRecord>[];

      // Batch fetch user profiles
      final List<String> userIds = sessionsSnapshot.docs
          .map((doc) => doc.data()['userId'] as String?)
          .where((id) => id != null)
          .cast<String>()
          .toSet()
          .toList();
      final userProfiles = await _getBatchUserProfiles(userIds);

      for (var doc in sessionsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] as String?;
        if (userId == null) continue;

        // Get user profile from batch
        final profile = userProfiles[userId] ?? {};

        final startedAt = data['startedAt'];
        DateTime? startedAtDate;
        if (startedAt is Timestamp) {
          startedAtDate = startedAt.toDate();
        } else if (startedAt is DateTime) {
          startedAtDate = startedAt;
        }

        final endedAt = data['endedAt'];
        DateTime? endedAtDate;
        if (endedAt is Timestamp) {
          endedAtDate = endedAt.toDate();
        } else if (endedAt is DateTime) {
          endedAtDate = endedAt;
        }

        sessions.add(
          SessionRecord(
            sessionId: doc.id,
            userId: userId,
            displayName: profile['displayName'] ?? 'Unknown',
            email: profile['email'] ?? '',
            startedAt: startedAtDate,
            endedAt: endedAtDate,
            durationSeconds: data['durationSeconds'] as int? ?? 0,
            isActive: data['isActive'] as bool? ?? false,
            platform: data['platform'] as String? ?? 'unknown',
            loginMethod: data['loginMethod'] as String? ?? 'unknown',
            appVersion: data['appVersion'] as String? ?? 'unknown',
            totalActions: data['totalActions'] as int? ?? 0,
          ),
        );
      }

      return sessions;
    } catch (e) {
      print('Error fetching recent sessions from Firestore: $e');
      return [];
    }
  }

  /// Batch fetch user profiles to avoid N+1 reads
  Future<Map<String, Map<String, String?>>> _getBatchUserProfiles(
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return {};

    // Remove duplicates
    final uniqueIds = userIds.toSet().toList();
    final Map<String, Map<String, String?>> results = {};

    try {
      // Firestore document paths can't be empty, and we should split into batches of 10 for getAll if needed
      // or just use Future.wait with individual gets which is still better than serial gets.
      // Actually, Future.wait is parallel and often preferred for small batches in Flutter/Firestore.

      final docRefs = uniqueIds
          .map((id) => _firestore.collection('users').doc(id))
          .toList();

      // Use Future.wait for parallel execution
      final snapshots = await Future.wait(docRefs.map((ref) => ref.get()));

      for (var doc in snapshots) {
        if (doc.exists) {
          final data = doc.data() ?? {};
          results[doc.id] = {
            'displayName': data['displayName'] as String? ?? 'Unknown',
            'email': data['email'] as String? ?? '',
            'photoURL': data['photoURL'] as String?,
          };
        }
      }
    } catch (e) {
      print('Error batch fetching user profiles: $e');
    }

    return results;
  }

  String _calculateTrend(int currentRank, int? previousRank) {
    if (previousRank == null || previousRank == 0) return 'stable';
    if (currentRank < previousRank) return 'up';
    if (currentRank > previousRank) return 'down';
    return 'stable';
  }

  /// Get current gameweek information
  Future<GameweekInfo> getCurrentGameweekInfo() async {
    try {
      final gameweekDoc = await _firestore
          .collection('systemConfig')
          .doc('gameweekConfig')
          .get();

      if (gameweekDoc.exists) {
        final data = gameweekDoc.data()!;
        final gameweek = data['currentGameweek'] as int? ?? 1;
        final season = data['season'] as String? ?? '2025/26';

        // Get gameweek participation stats
        final gameweekRankings = await _firestore
            .collection('gameweekRankings')
            .where('gameweek', isEqualTo: gameweek)
            .limit(1)
            .get();

        int totalTeams = 0;
        double totalPoints = 0.0;

        if (gameweekRankings.docs.isNotEmpty) {
          final rankingData = gameweekRankings.docs.first.data();
          final standings = rankingData['standings'] as List? ?? [];
          totalTeams = standings.length;

          if (totalTeams > 0) {
            for (var standing in standings) {
              if (standing is Map) {
                final points = standing['points'] as num?;
                if (points != null) {
                  totalPoints += points.toDouble();
                }
              }
            }
          }
        }

        final averagePoints = totalTeams > 0 ? totalPoints / totalTeams : 0.0;

        // Get total users for participation rate
        final totalUsersSnapshot = await _firestore
            .collection('users')
            .count()
            .get();
        final totalUsers = totalUsersSnapshot.count ?? 0;
        final participationRate = totalUsers > 0
            ? ((totalTeams / totalUsers) * 100).round()
            : 0;

        return GameweekInfo(
          gameweek: gameweek,
          season: season,
          status: 'active', // This would be determined by deadline
          totalTeams: totalTeams,
          averagePoints: averagePoints,
          participationRate: participationRate,
        );
      }

      // Default fallback
      return GameweekInfo(
        gameweek: 1,
        season: '2025/26',
        status: 'active',
        totalTeams: 0,
        averagePoints: 0.0,
        participationRate: 0,
      );
    } catch (e) {
      print('Error fetching gameweek info: $e');
      return GameweekInfo(
        gameweek: 1,
        season: '2025/26',
        status: 'active',
        totalTeams: 0,
        averagePoints: 0.0,
        participationRate: 0,
      );
    }
  }

  /// Get device type counts (unique users per platform)
  /// Returns a map with platform names as keys and user counts as values
  /// Counts unique users for EACH platform independently
  Future<Map<String, int>> getDeviceTypeCounts() async {
    try {
      // Get recent sessions ordered by startedAt descending
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .orderBy('startedAt', descending: true)
          .limit(5000) // Get recent 5000 sessions
          .get();

      // Maps to track unique userIds for each platform
      final Map<String, Set<String>> platformUsers = {
        'Android': <String>{},
        'iOS': <String>{},
        'Web': <String>{},
        'Other': <String>{},
      };

      // Process sessions to add users to their respective platform buckets
      for (var doc in sessionsSnapshot.docs) {
        final data = doc.data();
        final userId = data['userId'] as String?;
        final platform = data['platform'] as String?;

        if (userId != null && platform != null) {
          final normalizedPlatform = platform.toLowerCase();

          if (normalizedPlatform == 'web') {
            platformUsers['Web']!.add(userId);
          } else if (normalizedPlatform == 'android') {
            platformUsers['Android']!.add(userId);
          } else if (normalizedPlatform == 'ios') {
            platformUsers['iOS']!.add(userId);
          } else {
            // Check if it's a known platform that might have different casing
            final lowerPlatform = platform.toLowerCase();
            if (lowerPlatform.contains('android')) {
              platformUsers['Android']!.add(userId);
            } else if (lowerPlatform.contains('ios') ||
                lowerPlatform.contains('iphone') ||
                lowerPlatform.contains('ipad')) {
              platformUsers['iOS']!.add(userId);
            } else if (lowerPlatform.contains('web')) {
              platformUsers['Web']!.add(userId);
            } else {
              platformUsers['Other']!.add(userId);
            }
          }
        }
      }

      // Calculate counts from sets
      final Map<String, int> platformCounts = {
        'Android': platformUsers['Android']!.length,
        'iOS': platformUsers['iOS']!.length,
        'Web': platformUsers['Web']!.length,
        'Other': platformUsers['Other']!.length,
      };

      // Remove 'Other' if it's 0
      if (platformCounts['Other'] == 0) {
        platformCounts.remove('Other');
      }

      return platformCounts;
    } catch (e) {
      print('Error fetching device type counts: $e');
      return {};
    }
  }

  /// Get detailed device analytics with platform stats and device details
  /// Reads directly from Firestore and performs aggregation in Dart (same as backend)
  Future<DeviceAnalytics> getDeviceAnalytics({
    String range = '30d',
    String? platform,
    DateTime? customStartDate,
    DateTime? customEndDate,
  }) async {
    try {
      // Calculate date range using DateRangeFilterService
      final dateRange = DateRangeFilterService.calculateDateRange(
        range: range,
        customStartDate: customStartDate,
        customEndDate: customEndDate,
      );

      final startDate = dateRange['startDate']!;
      final endDate = dateRange['endDate']!;

      // Fetch sessions in range (same as backend _fetchSessionsInRange)
      final sessionsSnapshot = await _firestore
          .collection('userSessions')
          .where(
            'startedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startDate),
          )
          .where('startedAt', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
          .orderBy('startedAt')
          .get();

      final sessions = sessionsSnapshot.docs.map((doc) => doc.data()).toList();

      // Group by platform (same as backend)
      final Map<String, PlatformStatsData> platformStats = {};
      final Map<String, Map<String, DeviceDetailData>> deviceDetails =
          {}; // platform -> deviceKey -> deviceInfo

      for (var session in sessions) {
        final platformName = ((session['platform'] as String?) ?? 'unknown')
            .toLowerCase();

        // Try to get device info from session fields first, fallback to deviceInfo map (same as backend)
        String? deviceName = session['deviceName'] as String?;
        String? deviceModel = session['deviceModel'] as String?;
        String? osVersion = session['osVersion'] as String?;

        // If missing, extract from deviceInfo map (same as backend)
        if (deviceName == null ||
            deviceModel == null ||
            osVersion == null ||
            deviceName == 'Unknown Device' ||
            deviceModel == 'Unknown' ||
            osVersion == 'Unknown') {
          final deviceInfo = session['deviceInfo'] as Map<String, dynamic>?;
          final extracted = _extractDeviceInfoFromMap(deviceInfo, platformName);

          deviceName = (deviceName != null && deviceName != 'Unknown Device')
              ? deviceName
              : (extracted['deviceName'] ?? 'Unknown Device');
          deviceModel = (deviceModel != null && deviceModel != 'Unknown')
              ? deviceModel
              : (extracted['deviceModel'] ?? 'Unknown');
          osVersion = (osVersion != null && osVersion != 'Unknown')
              ? osVersion
              : (extracted['osVersion'] ?? 'Unknown');
        }

        // Initialize platform stats (same as backend)
        if (!platformStats.containsKey(platformName)) {
          platformStats[platformName] = PlatformStatsData(
            platform: platformName,
            userCount: <String>{},
            sessionCount: 0,
            deviceCount: <String>{},
            osVersions: <String, int>{},
            deviceModels: <String, int>{},
          );
        }

        final stats = platformStats[platformName]!;
        final userId = session['userId'] as String? ?? '';
        if (userId.isNotEmpty) {
          stats.userCount.add(userId);
        }
        stats.sessionCount += 1;

        // Track unique devices by device name + model + os version (same as backend)
        final deviceKey = '$deviceName|$deviceModel|$osVersion';
        stats.deviceCount.add(deviceKey);

        // Track OS versions (same as backend)
        if (osVersion != 'Unknown') {
          stats.osVersions[osVersion] = (stats.osVersions[osVersion] ?? 0) + 1;
        }

        // Track device models (same as backend)
        if (deviceModel != 'Unknown') {
          stats.deviceModels[deviceModel] =
              (stats.deviceModels[deviceModel] ?? 0) + 1;
        }

        // Store detailed device information (same as backend)
        if (!deviceDetails.containsKey(platformName)) {
          deviceDetails[platformName] = <String, DeviceDetailData>{};
        }

        if (!deviceDetails[platformName]!.containsKey(deviceKey)) {
          deviceDetails[platformName]![deviceKey] = DeviceDetailData(
            deviceName: deviceName,
            deviceModel: deviceModel,
            osVersion: osVersion,
            userCount: <String>{},
            sessionCount: 0,
          );
        }

        final deviceInfo = deviceDetails[platformName]![deviceKey]!;
        if (userId.isNotEmpty) {
          deviceInfo.userCount.add(userId);
        }
        deviceInfo.sessionCount += 1;
      }

      // Convert Sets to counts and format response (same as backend)
      final platformArray = platformStats.values.map((stats) {
        return <String, dynamic>{
          'platform': stats.platform,
          'userCount': stats.userCount.length,
          'sessionCount': stats.sessionCount,
          'deviceCount': stats.deviceCount.length,
          'osVersions': stats.osVersions,
          'deviceModels': stats.deviceModels,
        };
      }).toList();

      // Convert device details to array format (same as backend)
      final Map<String, List<Map<String, dynamic>>> deviceDetailsArray = {};
      deviceDetails.forEach((platformName, devices) {
        final devicesList = devices.values.map((device) {
          return {
            'deviceName': device.deviceName,
            'deviceModel': device.deviceModel,
            'osVersion': device.osVersion,
            'userCount': device.userCount.length,
            'sessionCount': device.sessionCount,
          };
        }).toList();

        // Sort by session count descending (same as backend)
        devicesList.sort(
          (a, b) =>
              (b['sessionCount'] as int).compareTo(a['sessionCount'] as int),
        );
        deviceDetailsArray[platformName] = devicesList;
      });

      // Filter by platform if specified (same as backend)
      if (platform != null && platform.isNotEmpty) {
        final filteredPlatform = platformArray.firstWhere(
          (p) =>
              (p['platform'] as String).toLowerCase() == platform.toLowerCase(),
          orElse: () => <String, dynamic>{},
        );

        if (filteredPlatform.isNotEmpty) {
          return DeviceAnalytics.fromJson(<String, dynamic>{
            'platforms': [filteredPlatform],
            'deviceDetails': {
              platform.toLowerCase():
                  deviceDetailsArray[platform.toLowerCase()] ?? [],
            },
          });
        } else {
          return DeviceAnalytics.fromJson(<String, dynamic>{
            'platforms': [],
            'deviceDetails': {},
          });
        }
      }

      // Sort platforms by userCount descending (same as backend)
      platformArray.sort(
        (a, b) => (b['userCount'] as int).compareTo(a['userCount'] as int),
      );

      return DeviceAnalytics.fromJson(<String, dynamic>{
        'platforms': platformArray,
        'deviceDetails': deviceDetailsArray,
      });
    } catch (e) {
      print('Error fetching device analytics: $e');
      rethrow;
    }
  }

  /// Extract device information from deviceInfo map (same logic as backend _extractDeviceInfoFromMap)
  Map<String, String?> _extractDeviceInfoFromMap(
    Map<String, dynamic>? deviceInfo,
    String platform,
  ) {
    if (deviceInfo == null || deviceInfo.isEmpty) {
      return {'deviceName': null, 'deviceModel': null, 'osVersion': null};
    }

    final platformLower = platform.toLowerCase();

    if (platformLower == 'android') {
      final model =
          deviceInfo['model'] as String? ?? deviceInfo['device'] as String?;
      final manufacturer =
          deviceInfo['manufacturer'] as String? ??
          deviceInfo['brand'] as String? ??
          '';

      String? deviceName;
      if (manufacturer.isNotEmpty && model != null && model.isNotEmpty) {
        deviceName = '$manufacturer $model'.trim();
      } else if (model != null && model.isNotEmpty) {
        deviceName = model;
      }

      String? osVersion;
      final version = deviceInfo['version'];
      if (version != null) {
        if (version is Map) {
          final release = version['release'] as String?;
          if (release != null && release.isNotEmpty && release != 'Unknown') {
            osVersion = 'Android $release';
          }
        } else if (version is String && version.isNotEmpty) {
          osVersion = 'Android $version';
        }
      }

      return {
        'deviceName': deviceName,
        'deviceModel': model,
        'osVersion': osVersion,
      };
    } else if (platformLower == 'ios') {
      final name = deviceInfo['name'] as String?;
      final model = deviceInfo['model'] as String?;
      String? osVersion;
      final systemVersion = deviceInfo['systemVersion'] as String?;
      if (systemVersion != null && systemVersion.isNotEmpty) {
        osVersion = 'iOS $systemVersion';
      }
      return {'deviceName': name, 'deviceModel': model, 'osVersion': osVersion};
    } else if (platformLower == 'web') {
      final browserName =
          deviceInfo['browserName'] as String? ??
          deviceInfo['appName'] as String?;
      final platformName = deviceInfo['platform'] as String? ?? 'Web';
      final appVersion = deviceInfo['appVersion'] as String?;
      return {
        'deviceName': browserName,
        'deviceModel': platformName,
        'osVersion': appVersion,
      };
    }

    return {'deviceName': null, 'deviceModel': null, 'osVersion': null};
  }
}

/// Helper class for platform stats aggregation (internal use)
class PlatformStatsData {
  final String platform;
  final Set<String> userCount;
  int sessionCount;
  final Set<String> deviceCount;
  final Map<String, int> osVersions;
  final Map<String, int> deviceModels;

  PlatformStatsData({
    required this.platform,
    required this.userCount,
    required this.sessionCount,
    required this.deviceCount,
    required this.osVersions,
    required this.deviceModels,
  });
}

/// Helper class for device detail aggregation (internal use)
class DeviceDetailData {
  final String deviceName;
  final String deviceModel;
  final String osVersion;
  final Set<String> userCount;
  int sessionCount;

  DeviceDetailData({
    required this.deviceName,
    required this.deviceModel,
    required this.osVersion,
    required this.userCount,
    required this.sessionCount,
  });
}
