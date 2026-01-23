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

        // Show loading if no data yet
        if (currentMetric == null && metricsHistory.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Use current metric or fallback
        final displayMetric = currentMetric ?? ServerMetric(
          metricId: 'default',
          timestamp: DateTime.now(),
          cpuUsage: 0,
          memoryUsage: 0,
          memoryAvailable: 0,
          networkIn: 0,
          networkOut: 0,
          databaseQueries: 0,
          apiResponseTime: 0,
          errorRate: 0,
          activeConnections: 0,
        );

        final health = serverHealth ?? ServerHealth(
          isHealthy: true,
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
                  Text(
                    'Server Metrics',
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
                  // Connection status indicator
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: controller.isConnected.value
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        controller.isConnected.value ? 'Live' : 'Offline',
                        style: TextStyle(
                          fontSize: 12,
                          color: controller.isConnected.value
                              ? Colors.green
                              : Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              // KPI Cards
              GridView.count(
                crossAxisCount: Responsive.gridCrossAxisCount(
                  context,
                  mobile: 2,
                  tablet: 3,
                  desktop: 4,
                ),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: Responsive.isMobile(context) ? 1.8 : 2.0,
                children: [
                  AdminStatCard(
                    title: 'Server Health',
                    value: health.isHealthy ? 'Healthy' : 'Unhealthy',
                    icon: Icons.monitor_heart,
                    color: health.isHealthy ? Colors.green : Colors.red,
                  ),
                  AdminStatCard(
                    title: 'CPU Usage',
                    value: '${displayMetric.cpuUsage.toStringAsFixed(1)}%',
                    icon: Icons.memory,
                    color: ServerMetricsController.getHealthColor(
                      displayMetric.cpuUsage,
                      isCpu: true,
                    ),
                  ),
                  AdminStatCard(
                    title: 'Memory Usage',
                    value: '${displayMetric.memoryUsage.toStringAsFixed(1)}%',
                    icon: Icons.storage,
                    color: ServerMetricsController.getHealthColor(
                      displayMetric.memoryUsage,
                      isCpu: false,
                    ),
                  ),
                  AdminStatCard(
                    title: 'Uptime',
                    value: '${health.uptime.toStringAsFixed(1)}%',
                    icon: Icons.timer,
                    color: Colors.purple,
                  ),
                ],
              ),
              const SizedBox(height: 32),
              // Real-time Performance Charts
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Server Performance Trends',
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
                  if (controller.lastUpdateTime.value.isNotEmpty)
                    Text(
                      'Last update: ${_formatTime(controller.lastUpdateTime.value)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 900;
                  final crossAxisCount = isWide ? 2 : 1;
                  final itemWidth = (constraints.maxWidth - (16 * (crossAxisCount - 1))) /
                      crossAxisCount;

                  // Get health status for CPU and Memory
                  final cpuStatus = ServerMetricsController.getHealthStatus(
                    displayMetric.cpuUsage,
                    isCpu: true,
                  );
                  final memoryStatus = ServerMetricsController.getHealthStatus(
                    displayMetric.memoryUsage,
                    isCpu: false,
                  );

                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: itemWidth < 280 ? constraints.maxWidth : itemWidth,
                        child: MetricChartCard(
                          title: 'CPU Usage',
                          value: '${displayMetric.cpuUsage.toStringAsFixed(1)}%',
                          changePercent: null,
                          isPositiveChange: cpuStatus == 'Healthy',
                          subtitle: 'Status: $cpuStatus',
                          chart: ServerHeatmapChart(
                            metrics: metricsHistory,
                            metricType: 'cpu',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: itemWidth < 280 ? constraints.maxWidth : itemWidth,
                        child: MetricChartCard(
                          title: 'Memory Usage',
                          value: '${displayMetric.memoryUsage.toStringAsFixed(1)}%',
                          changePercent: null,
                          isPositiveChange: memoryStatus == 'Healthy',
                          subtitle: 'Status: $memoryStatus',
                          chart: ServerHeatmapChart(
                            metrics: metricsHistory,
                            metricType: 'memory',
                          ),
                        ),
                      ),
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

  String _formatTime(String isoString) {
    try {
      final date = DateTime.parse(isoString);
      return DateFormat('HH:mm:ss').format(date);
    } catch (e) {
      return '';
    }
  }
}

