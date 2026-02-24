import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../models/admin/cron_job_model.dart';
import 'admin_api_service.dart';

/// Service for cron job management
/// Uses Firestore directly for reads (free) and API for writes (requires validation)
class CronJobsService extends GetxService {
  final AdminApiService _apiService = AdminApiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get all cron jobs from Firestore (direct access, no backend API)
  /// Note: Backend stores jobs in 'cronJobs' collection (not 'cronJobLogs')
  Future<List<CronJob>> getCronJobs() async {
    try {
      final snapshot = await _firestore
          .collection('cronJobs')
          .orderBy('updatedAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return CronJob.fromJson({'jobId': doc.id, ...data});
      }).toList();
    } catch (e) {
      print('Error fetching cron jobs from Firestore: $e');
      rethrow;
    }
  }

  /// Get cron jobs stream (real-time updates via Firestore snapshots)
  /// Note: Backend stores jobs in 'cronJobs' collection (not 'cronJobLogs')
  Stream<List<CronJob>> getCronJobsStream() {
    return _firestore
        .collection('cronJobs')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            return CronJob.fromJson({'jobId': doc.id, ...data});
          }).toList();
        });
  }

  /// Get cron job by ID from Firestore
  /// Note: Backend stores jobs in 'cronJobs' collection (not 'cronJobLogs')
  Future<CronJob> getCronJob(String jobId) async {
    try {
      final doc = await _firestore.collection('cronJobs').doc(jobId).get();

      if (!doc.exists) {
        throw Exception('Cron job not found');
      }

      final data = doc.data()!;
      return CronJob.fromJson({'jobId': doc.id, ...data});
    } catch (e) {
      print('Error fetching cron job from Firestore: $e');
      rethrow;
    }
  }

  /// Enable cron job (Direct Firestore write)
  /// Backend listens to changes and schedules the job
  Future<bool> enableCronJob(String jobId) async {
    try {
      await _firestore.collection('cronJobs').doc(jobId).update({
        'isActive': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      print('Error enabling cron job: $e');
      throw Exception('Failed to enable cron job: $e');
    }
  }

  /// Disable cron job (Direct Firestore write)
  /// Backend listens to changes and unschedules the job
  Future<bool> disableCronJob(String jobId) async {
    try {
      await _firestore.collection('cronJobs').doc(jobId).update({
        'isActive': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      print('Error disabling cron job: $e');
      throw Exception('Failed to disable cron job: $e');
    }
  }

  /// Trigger cron job manually (API call)
  /// Keeps API call as it requires immediate execution logic not easily triggered by data change
  Future<bool> triggerCronJob(String jobId) async {
    try {
      final response = await _apiService.post(
        '/api/admin/cron-jobs/$jobId/trigger',
        null,
      );
      if (response['success'] == true) {
        return true;
      }
      throw Exception(
        response['error'] ??
            response['message'] ??
            'Failed to trigger cron job',
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Get cron job logs
  Future<List<CronJobLog>> getCronJobLogs(
    String jobId, {
    int limit = 50,
  }) async {
    try {
      final response = await _apiService.get(
        '/api/admin/cron-jobs/$jobId/logs?limit=$limit',
      );
      if (response['success'] == true) {
        final List<dynamic> logs = response['data'] ?? [];
        return logs.map((log) => CronJobLog.fromJson(log)).toList();
      }
      throw Exception(
        response['error'] ??
            response['message'] ??
            'Failed to fetch cron job logs',
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Update cron job schedule (Direct Firestore write)
  ///
  /// [localDateTime] should be in the user's local timezone.
  ///
  /// By default this will perform a one-off schedule (update `manualNextExecutionTime`)
  /// using UTC. To create a recurring schedule set `oneOff` to false and a
  /// cron-like schedule will be created.
  Future<bool> updateCronJobSchedule(
    String jobId,
    DateTime localDateTime, {
    bool oneOff = true,
  }) async {
    try {
      if (oneOff) {
        // Convert local DateTime to UTC for storage
        // Backend scheduler listens to this field and schedules a one-off task
        final utcDateTime = localDateTime.toUtc();

        await _firestore.collection('cronJobs').doc(jobId).update({
          'manualNextExecutionTime': Timestamp.fromDate(utcDateTime),
          // Also update nextExecutionTime so the UI reflects the change immediately
          // (Backend skips recalculating nextExecutionTime when manual time is set)
          'nextExecutionTime': Timestamp.fromDate(utcDateTime),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      }

      // Recurring schedule: create cron expression from LOCAL time components
      // Backend interprets cron expressions in server's local timezone (or job timezone if set)
      final cronExpression =
          '0 ${localDateTime.minute} ${localDateTime.hour} * * *';

      await _firestore.collection('cronJobs').doc(jobId).update({
        'schedule': cronExpression,
        'updatedAt': FieldValue.serverTimestamp(),
        // Clear manual time if switching to recurring
        'manualNextExecutionTime': null,
      });

      return true;
    } catch (e) {
      print('Error updating cron job schedule: $e');
      throw Exception('Failed to update cron job schedule: $e');
    }
  }

  /// Trigger weekly points calculation via API
  Future<bool> triggerWeeklyCalculation(int gameweek) async {
    try {
      // Logic from WeeklyEndpointsScreen transferred here, but using AdminApiService
      // Note: The original code used direct http calls with user token.
      // AdminApiService handles auth headers automatically.

      final response = await _apiService.post(
        '/api/weekly/calculate/$gameweek',
        {'season': '2025/26'},
      );

      if (response['success'] == true) {
        return true;
      }

      throw Exception(
        response['error'] ??
            response['message'] ??
            'Failed to trigger weekly calculation',
      );
    } catch (e) {
      print('Error triggering weekly calculation: $e');
      rethrow;
    }
  }

  /// Trigger complete weekly recalculation via API
  Future<bool> triggerCompleteRecalculation(int gameweek) async {
    try {
      final response = await _apiService.post(
        '/api/weekly/trigger-complete-calculation/$gameweek',
        {'season': '2025/26'},
      );

      if (response['success'] == true) {
        return true;
      }

      throw Exception(
        response['error'] ??
            response['message'] ??
            'Failed to trigger complete recalculation',
      );
    } catch (e) {
      print('Error triggering complete recalculation: $e');
      rethrow;
    }
  }
}
