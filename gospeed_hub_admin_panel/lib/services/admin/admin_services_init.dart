import 'package:get/get.dart';
import 'admin_api_service.dart';
import 'admin_auth_service.dart';
import 'admin_invite_service.dart';
import 'users_admin_service.dart';
import 'awards_admin_service.dart';
import 'cron_jobs_service.dart';
import 'api_football_service.dart';
import 'server_metrics_service.dart';
import 'usage_logs_service.dart';
import 'analytics_service.dart';
import 'admin_presence_service.dart';
import 'global_cron_state_service.dart';
import 'firestore_admin_service.dart';
import 'admin_prediction_service.dart';
import 'master_data_service.dart';
import 'admin_session_tracking_service.dart';
import 'knockout_admin_service.dart';

/// Initialize all admin services
/// Call this before accessing admin dashboard
void initializeAdminServices() {
  // Register base API service
  if (!Get.isRegistered<AdminApiService>()) {
    Get.put(AdminApiService(), permanent: true);
  }

  // Register master data service
  if (!Get.isRegistered<MasterDataService>()) {
    Get.put(MasterDataService(), permanent: true);
  }

  // Register admin auth service
  if (!Get.isRegistered<AdminAuthService>()) {
    Get.put(AdminAuthService(), permanent: true);
  }

  // Register admin presence service
  if (!Get.isRegistered<AdminPresenceService>()) {
    Get.put(AdminPresenceService(), permanent: true);
  }

  // Register admin session tracking service
  if (!Get.isRegistered<AdminSessionTrackingService>()) {
    Get.put(AdminSessionTrackingService(), permanent: true);
  }

  // Register admin invite service
  if (!Get.isRegistered<AdminInviteService>()) {
    Get.put(AdminInviteService(), permanent: true);
  }

  // Register user management service
  if (!Get.isRegistered<UsersAdminService>()) {
    Get.put(UsersAdminService(), permanent: true);
  }

  // Register awards service
  if (!Get.isRegistered<AwardsAdminService>()) {
    Get.put(AwardsAdminService(), permanent: true);
  }

  // Register cron jobs service
  if (!Get.isRegistered<CronJobsService>()) {
    Get.put(CronJobsService(), permanent: true);
  }

  // Register the global cron state service
  if (!Get.isRegistered<GlobalCronStateService>()) {
    Get.put(GlobalCronStateService(), permanent: true);
  }

  // Register API football service
  if (!Get.isRegistered<ApiFootballService>()) {
    Get.put(ApiFootballService(), permanent: true);
  }

  // Register server metrics service
  if (!Get.isRegistered<ServerMetricsService>()) {
    Get.put(ServerMetricsService(), permanent: true);
  }

  // Register usage logs service
  if (!Get.isRegistered<UsageLogsService>()) {
    Get.put(UsageLogsService(), permanent: true);
  }

  // Register analytics service
  if (!Get.isRegistered<AnalyticsService>()) {
    Get.put(AnalyticsService(), permanent: true);
  }

  // Register Firestore admin service (for direct Firestore access)
  if (!Get.isRegistered<FirestoreAdminService>()) {
    Get.put(FirestoreAdminService(), permanent: true);
  }

  // Register prediction management service
  if (!Get.isRegistered<AdminPredictionService>()) {
    Get.put(AdminPredictionService(), permanent: true);
  }

  // Register knockout bracket service
  if (!Get.isRegistered<KnockoutAdminService>()) {
    Get.put(KnockoutAdminService(), permanent: true);
  }
}

/// Safely get AdminAuthService, registering it if not found
AdminAuthService getAdminAuthService() {
  if (!Get.isRegistered<AdminAuthService>()) {
    Get.put(AdminAuthService(), permanent: true);
  }
  return Get.find<AdminAuthService>();
}

