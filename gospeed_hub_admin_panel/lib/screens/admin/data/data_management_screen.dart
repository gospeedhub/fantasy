import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/api_football_service.dart';
import '../../../services/toast_service.dart';


/// Data and endpoint management screen
class DataManagementScreen extends StatefulWidget {
  const DataManagementScreen({super.key});

  @override
  State<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends State<DataManagementScreen> {
  final ApiFootballService _apiService = Get.find<ApiFootballService>();
  bool _isSyncingFull = false;
  bool _isSyncingTeams = false;
  bool _isSyncingFixtures = false;
  bool _isSyncingStats = false;

  Future<void> _handleFullSync() async {
    // Show confirmation dialog
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Confirm Full System Sync'),
        content: const Text(
          'This will update all Teams, Standings, Fixtures, and Results. '
          'Player statistics will continue syncing in the background after the initial data is loaded. '
          'This operation is optimized to respect API rate limits.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentColor, foregroundColor: Colors.white),
            child: const Text('Start Full Sync'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSyncingFull = true);
    try {
      final result = await _apiService.syncFull();
      ToastService.showSuccess(result['message'] ?? 'Full system sync initiated successfully');
    } catch (e) {
      ToastService.showError('Full sync failed: ${e.toString()}');
    } finally {
      setState(() => _isSyncingFull = false);
    }
  }

  Future<void> _handleSyncTeams() async {
    setState(() => _isSyncingTeams = true);
    try {
      final result = await _apiService.syncTeams();
      ToastService.showSuccess(result['message'] ?? 'Teams synced successfully');
    } catch (e) {
      ToastService.showError('Sync failed: ${e.toString()}');
    } finally {
      setState(() => _isSyncingTeams = false);
    }
  }

  Future<void> _handleSyncFixtures() async {
    setState(() => _isSyncingFixtures = true);
    try {
      final result = await _apiService.syncFixtures();
      ToastService.showSuccess(result['message'] ?? 'Fixtures synced successfully');
    } catch (e) {
      ToastService.showError('Sync failed: ${e.toString()}');
    } finally {
      setState(() => _isSyncingFixtures = false);
    }
  }

  Future<void> _handleSyncStatistics() async {
    setState(() => _isSyncingStats = true);
    try {
      final result = await _apiService.syncStatistics();
      ToastService.showInfo(result['message'] ?? 'Statistics sync started in background');
    } catch (e) {
      ToastService.showError('Sync failed: ${e.toString()}');
    } finally {
      setState(() => _isSyncingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SingleChildScrollView(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Data Management',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Control system-wide data synchronization and API endpoints.',
              style: TextStyle(color: Colors.black54, fontSize: 15),
            ),
            const SizedBox(height: 32),

            // Comprehensive Full Sync Hero Section
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.accentColor, AppTheme.accentColor.withOpacity(0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentColor.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome, color: Colors.white, size: 32),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Comprehensive System Sync',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'One-tap sync for Standings, Teams, Players, Fixtures, and Results.',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _isSyncingFull ? null : _handleFullSync,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isSyncingFull
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.sync, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Sync Now',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 40),
            
            _buildSectionHeader('API-Football Data Provider', Icons.cloud_sync),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: Responsive.isMobile(context) ? 1 : 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 2.5,
              children: [
                _buildSyncCard(
                  title: 'Teams & Standings',
                  description: 'Sync 20 PL teams and table.',
                  icon: Icons.groups,
                  isLoading: _isSyncingTeams,
                  onTap: _handleSyncTeams,
                  color: Colors.blue,
                ),
                _buildSyncCard(
                  title: 'Season Fixtures',
                  description: 'Refresh the match schedule.',
                  icon: Icons.calendar_month,
                  isLoading: _isSyncingFixtures,
                  onTap: _handleSyncFixtures,
                  color: Colors.indigo,
                ),
                _buildSyncCard(
                  title: 'Player Statistics',
                  description: 'Full seasonal stats update.',
                  icon: Icons.bar_chart,
                  isLoading: _isSyncingStats,
                  onTap: _handleSyncStatistics,
                  color: Colors.purple,
                ),
              ],
            ),

            const SizedBox(height: 40),
            _buildSectionHeader('Fantasy Game Engine', Icons.settings_suggest),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: [
                  _buildInternalLink(
                    title: 'Weekly Points Management',
                    description: 'Trigger player points assignment and calculate user team scores.',
                    icon: Icons.scoreboard,
                    onTap: () {
                      // We can navigate to the weekly endpoints screen if needed
                      // For now, inform that it's accessible via the 'More' menu
                      ToastService.showInfo('Manage weekly points via the Weekly Endpoints screen.');
                    },
                  ),
                  const Divider(height: 32),
                  _buildInternalLink(
                    title: 'System Health Check',
                    description: 'Verify database consistency and fix orphaned records.',
                    icon: Icons.health_and_safety,
                    onTap: () {
                      ToastService.showInfo('Health check logic scheduled for next release.');
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.accentColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildSyncCard({
    required String title,
    required String description,
    required IconData icon,
    required bool isLoading,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(Icons.sync, color: Colors.grey[400], size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInternalLink({
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: Colors.grey[700]),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: Colors.grey[400]),
        ],
      ),
    );
  }
}

