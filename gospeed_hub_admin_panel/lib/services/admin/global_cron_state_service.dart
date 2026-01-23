import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../models/admin/cron_job_model.dart';
import 'admin_auth_service.dart';

/// A global service to track the state of running cron jobs across the app.
/// Uses Firestore snapshots for real-time updates (no polling needed)
class GlobalCronStateService extends GetxService {
  final AdminAuthService _adminAuthService = Get.find<AdminAuthService>();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final _runningJobs = <CronJob>[].obs;
  StreamSubscription<QuerySnapshot>? _runningJobsSubscription;

  /// A reactive list of currently running jobs.
  List<CronJob> get runningJobs => _runningJobs;

  /// A reactive count of currently running jobs.
  int get runningJobCount => _runningJobs.length;
  
  /// A reactive boolean indicating if there are any running jobs.
  bool get hasRunningJobs => _runningJobs.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    // Listen to admin auth state changes
    ever(_adminAuthService.isAdmin, _handleAdminStatusChange);
  }

  void _handleAdminStatusChange(bool isAdmin) {
    if (isAdmin) {
      startListening();
    } else {
      stopListening();
    }
  }

  @override
  void onClose() {
    stopListening();
    super.onClose();
  }

  /// Starts listening to running cron jobs via Firestore snapshots (real-time, no polling)
  /// Note: Backend stores jobs in 'cronJobs' collection, checks 'isRunning' field
  void startListening() {
    print('[GlobalCronStateService] Starting Firestore snapshot listener for running jobs...');
    stopListening(); // Cancel any existing subscription
    
    _runningJobsSubscription = _firestore
        .collection('cronJobs')
        .where('isRunning', isEqualTo: true)
        .snapshots()
        .listen(
      (snapshot) {
        final runningJobsList = snapshot.docs.map((doc) {
          final data = doc.data();
          return CronJob.fromJson({
            'jobId': doc.id,
            ...data,
          });
        }).toList();
        
        // Only update if the list actually changed
        if (_runningJobs.length != runningJobsList.length ||
            !_runningJobs.every((job) => 
                runningJobsList.any((j) => j.jobId == job.jobId))) {
          _runningJobs.assignAll(runningJobsList);
        }
      },
      onError: (error) {
        print('[GlobalCronStateService] Error listening to running jobs: $error');
      },
    );
  }

  /// Stops the Firestore snapshot listener.
  void stopListening() {
    print('[GlobalCronStateService] Stopping Firestore snapshot listener.');
    _runningJobsSubscription?.cancel();
    _runningJobsSubscription = null;
    _runningJobs.clear();
  }
}
