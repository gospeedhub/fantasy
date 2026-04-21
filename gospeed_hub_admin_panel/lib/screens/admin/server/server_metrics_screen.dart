import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../utils/responsive.dart';
import '../../../widgets/admin/admin_stat_card.dart';
import '../../../widgets/admin/analytics_chart_widgets.dart';
import '../../../widgets/admin/server_heatmap_chart.dart';
import '../../../models/admin/server_metric_model.dart';
import '../../../controllers/admin/server_metrics_controller.dart';

/// Server metrics screen with real-time monitoring
class ServerMetricsScreen extends StatelessWidget {
  const ServerMetricsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Initialize or get the real-time controller
    final controller = Get.isRegistered<ServerMetricsController>()
        ? Get.find<ServerMetricsController>()
        : Get.put(ServerMetricsController());

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Obx(() {
        final currentMetric = controller.currentMetric.value;
        final serverHealth = controller.serverHealth.value;
        final metricsHistory = controller.metricsHistory;

        // Show error if loading failed
        if (controller.hasError.value &&
            currentMetric == null &&
            metricsHistory.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 60),
                const SizedBox(height: 16),
                const Text(
                  'Failed to Load Platform Health',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    controller.errorMessage.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => controller.refreshMetrics(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Show loading if no data yet and no error
        if (currentMetric == null && metricsHistory.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Use current metric or fallback
        final displayMetric =
            currentMetric ??
            ServerMetric(
              metricId: 'default',
              timestamp: DateTime.now(),
              cpuUsage: 0,
              memoryUsage: 0,
              memoryAvailable: 0,
              networkIn: 0,
              networkOut: 0,
              databaseQueries: 0,
              apiResponseTime: 0,
              p95Latency: 0,
              errorRate: 0,
              activeConnections: 0,
              totalInvocations: 0,
            );

        final health =
            serverHealth ??
            ServerHealth(
              isHealthy: true,
              status: 'healthy',
              uptime: 100.0,
              lastCheck: DateTime.now(),
              issues: [],
            );

        return SingleChildScrollView(
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with connection status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Title and Stale Warning
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Platform Health',
                        style: TextStyle(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 24,
                            tablet: 28,
                            desktop: 32,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      if (controller.isStale.value)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 14,
                                color: Colors.orange,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Data may be stale. Observability delay detected.',
                                style: TextStyle(
                                  color: Colors.orange.shade800,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  // Manual Refresh Button and Status
                  Row(
                    children: [
                      Obx(() => IconButton(
                        icon: controller.isRefreshing.value 
                            ? const SizedBox(
                                width: 18, 
                                height: 18, 
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1E3A8A))
                              )
                            : const Icon(Icons.refresh, color: Color(0xFF1E3A8A)),
                        tooltip: 'Refresh System Health',
                        onPressed: () => controller.manualRefreshVitals(),
                      )),
                      const SizedBox(width: 16),
                      // Connection status indicator
                      Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: controller.isConnected.value && !controller.isStale.value
                                  ? Colors.green
                                  : (controller.isConnected.value ? Colors.orange : Colors.red),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            controller.isConnected.value 
                              ? (controller.isStale.value ? 'Limited' : 'Live') 
                              : 'Offline',
                            style: TextStyle(
                              fontSize: 12,
                              color: controller.isConnected.value && !controller.isStale.value
                                  ? Colors.green
                                  : (controller.isConnected.value ? Colors.orange : Colors.red),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (controller.lastUpdateTime.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Last: ${_formatTime(controller.lastUpdateTime.value)}',
                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
                ],
              ),
              const SizedBox(height: 24),
              // KPI Cards
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = Responsive.gridCrossAxisCount(
                    context,
                    mobile: 2,
                    tablet: 3,
                    desktop: 4,
                  );
                  // Calculate width to perfectly fit the cards minus the gap spacing
                  final itemWidth =
                      (constraints.maxWidth - (16 * (crossAxisCount - 1))) /
                      crossAxisCount;

                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: itemWidth,
                        child: AdminStatCard(
                          title: 'System Status',
                          value: health.status,
                          icon: Icons.monitor_heart,
                          color: _getStatusColor(health.status),
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: AdminStatCard(
                          title: 'App Speed',
                          value:
                              '${displayMetric.p95Latency.toStringAsFixed(0)}ms',
                          icon: Icons.speed,
                          color: displayMetric.p95Latency < 500
                              ? Colors.green
                              : (displayMetric.p95Latency < 1500
                                    ? Colors.orange
                                    : Colors.red),
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: AdminStatCard(
                          title: 'Success Rate',
                          value:
                              '${(100 - displayMetric.errorRate).toStringAsFixed(1)}%',
                          icon: Icons.check_circle_outline,
                          color: displayMetric.errorRate < 1
                              ? Colors.green
                              : (displayMetric.errorRate < 5
                                    ? Colors.orange
                                    : Colors.red),
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: AdminStatCard(
                          title: 'Total Traffic (Last 24 Hours)',
                          value: NumberFormat.compact().format(
                            displayMetric.totalInvocations,
                          ),
                          icon: Icons.cloud_queue,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (health.statusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _getStatusColor(health.status).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _getStatusColor(health.status).withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _getStatusIcon(health.status),
                          size: 24,
                          color: _getStatusColor(health.status),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Health Insights',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _getStatusColor(health.status).shade900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                health.statusMessage!,
                                style: TextStyle(
                                  color: _getStatusColor(health.status).shade800,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              // Real-time Performance Charts
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Platform Performance Trends',
                    style: TextStyle(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 20,
                        tablet: 24,
                        desktop: 28,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 900;
                  final crossAxisCount = isWide ? 2 : 1;
                  final itemWidth =
                      (constraints.maxWidth - (16 * (crossAxisCount - 1))) /
                      crossAxisCount;

                  return Column(
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          SizedBox(
                            width: itemWidth < 280
                                ? constraints.maxWidth
                                : itemWidth,
                            child: MetricChartCard(
                              title: 'App Speed History',
                              value:
                                  '${displayMetric.p95Latency.toStringAsFixed(0)}ms',
                              changePercent: null,
                              isPositiveChange: displayMetric.p95Latency < 500,
                              subtitle: 'Real-time performance distribution',
                              chart: ServerHeatmapChart(
                                metrics: metricsHistory,
                                metricType:
                                    'cpu', // Map to cpu data field in history
                              ),
                            ),
                          ),
                          SizedBox(
                            width: itemWidth < 280
                                ? constraints.maxWidth
                                : itemWidth,
                            child: MetricChartCard(
                              title: 'Failure Rate History',
                              value:
                                  '${displayMetric.errorRate.toStringAsFixed(2)}%',
                              changePercent: null,
                              isPositiveChange: displayMetric.errorRate < 1.0,
                              subtitle: 'System reliability tracking',
                              chart: ServerHeatmapChart(
                                metrics: metricsHistory,
                                metricType:
                                    'memory', // Map to memory data field in history
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      // Dependency Health Section
                      _buildDependencyHealth(context, displayMetric),
                      const SizedBox(height: 32),
                      // Recent Errors Feed
                      // _buildErrorFeed(context, displayMetric),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildErrorFeed(BuildContext context, ServerMetric metric) {
    // Extract recent errors from metadata/details if available
    final List<dynamic> errors = metric.metadata?['recentErrors'] ?? [];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent System Failures',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              Icon(Icons.bug_report, color: Colors.red[300], size: 20),
            ],
          ),
          const SizedBox(height: 16),
          if (errors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No recent errors detected. Systems optimal.',
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: errors.length,
              separatorBuilder: (context, index) =>
                  Divider(color: Colors.grey[100]),
              itemBuilder: (context, index) {
                final error = errors[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            error['path'] ?? 'Unknown path',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            _formatRelativeTime(error['timestamp']),
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        error['error'] ?? 'Internal Server Error',
                        style: TextStyle(color: Colors.red[700], fontSize: 12),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  String _formatRelativeTime(dynamic timestamp) {
    if (timestamp == null) return '';
    try {
      final date = DateTime.parse(timestamp.toString());
      final diff = DateTime.now().difference(date);
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return DateFormat('MMM d, HH:mm').format(date);
    } catch (e) {
      return '';
    }
  }

  Widget _buildDependencyHealth(BuildContext context, ServerMetric metric) {
    // Extract dependency info from metadata if available
    final metadata = metric.metadata ?? {};
    final deps = metadata['dependencies'] as Map<String, dynamic>? ?? {};
    final status = metadata['status'] ?? 'unknown';

    // Helper to get color for a specific status
    Color getStatusColor(String? status) {
      if (status == 'healthy') return Colors.green;
      if (status == 'unstable') return Colors.orange;
      if (status == 'down') return Colors.red;
      return Colors.blue; // "Active" or other statuses
    }

    // Extraction logic with fallbacks
    final fsStatus = deps['firestore']?['status'] ?? 'Healthy';
    final fsLatency = deps['firestore']?['latency'] ?? 0;
    
    final fcmStatus = deps['fcm']?['status'] ?? 'Healthy';
    final fcmLatency = deps['fcm']?['latency'] ?? 0;
    
    final pubsubStatus = deps['pubsub']?['status'] ?? 'Healthy';
    final pubsubLatency = deps['pubsub']?['latency'] ?? 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Background Services Health',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          _dependencyRow(
            'Firestore Database',
            fsStatus.toString().substring(0, 1).toUpperCase() + fsStatus.toString().substring(1),
            'Latency: ${fsLatency}ms',
            getStatusColor(fsStatus),
          ),
          _dependencyRow(
            'Cloud Messaging (FCM)',
            fcmStatus.toString().substring(0, 1).toUpperCase() + fcmStatus.toString().substring(1),
            'Latency: ${fcmLatency}ms',
            getStatusColor(fcmStatus),
          ),
          _dependencyRow(
            'Background Task Queue',
            pubsubStatus.toString().substring(0, 1).toUpperCase() + pubsubStatus.toString().substring(1),
            'Latency: ${pubsubLatency}ms',
            getStatusColor(pubsubStatus),
          ),
          _dependencyRow(
            'Background Data Engine',
            'Active',
            'Latency: ${metric.apiResponseTime.toInt()}ms',
            Colors.blue,
          ),
        ],
      ),
    );
  }

  Widget _dependencyRow(
    String name,
    String status,
    String latency,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
          Row(
            children: [
              Text(
                latency,
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime(String isoString) {
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('h:mm:ss a').format(date);
    } catch (e) {
      return '';
    }
  }

  MaterialColor _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'healthy':
      case 'optimal':
        return Colors.green;
      case 'congested':
        return Colors.blue;
      case 'warning':
        return Colors.orange;
      case 'degraded':
        return Colors.amber;
      case 'unstable':
      case 'critical':
      case 'failed':
      case 'down':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'healthy':
      case 'optimal':
        return Icons.check_circle;
      case 'congested':
        return Icons.speed;
      case 'warning':
      case 'warning_amber':
      case 'degraded':
        return Icons.error_outline;
      case 'unstable':
      case 'critical':
      case 'failed':
      case 'down':
        return Icons.gpp_bad;
      default:
        return Icons.help_outline;
    }
  }
}
