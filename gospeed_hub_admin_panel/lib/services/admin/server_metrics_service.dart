import 'package:get/get.dart';
import '../../models/admin/server_metric_model.dart';
import 'admin_api_service.dart';

/// Service for server metrics management
class ServerMetricsService extends GetxService {
  final AdminApiService _apiService = AdminApiService();

  /// Get server health
  Future<ServerHealth> getServerHealth() async {
    final response = await _apiService.get('/api/admin/server/health');
    if (response['success'] == true) {
      return ServerHealth.fromJson(response['data'] as Map<String, dynamic>?);
    }
    throw Exception(response['error'] ?? 'Failed to fetch server health');
  }

  /// Get current server metrics
  Future<ServerMetric> getCurrentMetrics() async {
    final response = await _apiService.get('/api/admin/server/metrics');
    if (response['success'] == true) {
      return ServerMetric.fromJson(response['data'] as Map<String, dynamic>?);
    }
    throw Exception(response['error'] ?? 'Failed to fetch server metrics');
  }

  /// Get server metrics history
  Future<List<ServerMetric>> getMetricsHistory({int limit = 100}) async {
    final response = await _apiService.get(
      '/api/admin/server/metrics/history?limit=$limit',
    );
    if (response['success'] == true) {
      final List<dynamic> metrics = response['data'] ?? [];
      return metrics.map((m) => ServerMetric.fromJson(m)).toList();
    }
    throw Exception(response['error'] ?? 'Failed to fetch metrics history');
  }

  /// Trigger a manual aggregation cycle on the backend
  Future<void> triggerManualAggregation() async {
    await _apiService.post('/api/admin/cron-jobs/system-observability-aggregator/trigger', null);
  }
}
