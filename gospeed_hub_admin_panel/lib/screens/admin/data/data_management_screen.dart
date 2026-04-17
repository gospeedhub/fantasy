import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/api_football_service.dart';
import '../../../services/admin/master_data_service.dart';
import '../../../services/toast_service.dart';
import 'active_season_teams_screen.dart';
import 'active_season_players_screen.dart';
import 'active_season_fixtures_screen.dart';
import 'active_season_standings_screen.dart';

enum DataManagementView { main, teams, players, fixtures, standings }

/// Data and endpoint management screen with internal sub-navigation
class DataManagementScreen extends StatefulWidget {
  const DataManagementScreen({super.key});

  @override
  State<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends State<DataManagementScreen> {
  final ApiFootballService _apiService = Get.find<ApiFootballService>();
  final MasterDataService _masterService = Get.find<MasterDataService>();
  
  DataManagementView _currentView = DataManagementView.main;
  
  bool _isSyncingFull = false;
  bool _isSyncingTeams = false;
  bool _isSyncingFixtures = false;
  bool _isSyncingStats = false;
  bool _isSyncingMaster = false;

  void _setView(DataManagementView view) {
    setState(() => _currentView = view);
  }

  @override
  Widget build(BuildContext context) {
    switch (_currentView) {
      case DataManagementView.teams:
        return ActiveSeasonTeamsScreen(onBack: () => _setView(DataManagementView.main));
      case DataManagementView.players:
        return ActiveSeasonPlayersScreen(onBack: () => _setView(DataManagementView.main));
      case DataManagementView.fixtures:
        return ActiveSeasonFixturesScreen(onBack: () => _setView(DataManagementView.main));
      case DataManagementView.standings:
        return ActiveSeasonStandingsScreen(onBack: () => _setView(DataManagementView.main));
      case DataManagementView.main:
        return _buildMainDashboard(context);
    }
  }

  Widget _buildMainDashboard(BuildContext context) {
    return SingleChildScrollView(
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
            'Control system-wide data synchronization',
            style: TextStyle(color: Colors.black54, fontSize: 15),
          ),
          const SizedBox(height: 32),

          // Comprehensive Full Sync Hero Section
          // _buildFullSyncHero(),

          const SizedBox(height: 40),
          
          _buildSectionHeader('Sync Data from API-Football ', Icons.cloud_sync),
          const SizedBox(height: 16),
          _buildSyncGrid(context),

          const SizedBox(height: 40),
          _buildSectionHeader('Active Season Data Management', Icons.stars),
          const SizedBox(height: 16),
          _buildActiveSeasonControl(),
          
          const SizedBox(height: 120), // Bottom padding
        ],
      ),
    );
  }

  Widget _buildFullSyncHero() {
    return Container(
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _isSyncingFull
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sync, size: 20),
                      SizedBox(width: 8),
                      Text('Sync Now', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncGrid(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _buildSyncCard(
          title: 'Teams and Table',
          description: 'Sync official Premeir League Teams and Table.',
          icon: Icons.groups_rounded,
          isLoading: _isSyncingTeams,
          onTap: _handleSyncTeams,
          color: Colors.blueAccent,
        ),
        _buildSyncCard(
          title: 'Fixtures',
          description: 'Update match schedule.',
          icon: Icons.calendar_today_rounded,
          isLoading: _isSyncingFixtures,
          onTap: _handleSyncFixtures,
          color: Colors.indigoAccent,
        ),
        _buildSyncCard(
          title: 'Player Statistics',
          description: 'Refresh players performance data.',
          icon: Icons.analytics_rounded,
          isLoading: _isSyncingStats,
          onTap: _handleSyncStatistics,
          color: Colors.deepPurpleAccent,
        ),
        _buildSyncCard(
          title: 'English Teams Pool',
          description: 'create a pool of english teams for active season team management',
          icon: Icons.storage_rounded,
          isLoading: _isSyncingMaster,
          onTap: _handleSyncMasterTeams,
          color: Colors.tealAccent.shade700,
        ),
      ],
    );
  }

  Widget _buildActiveSeasonControl() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _buildModuleCard(
          title: 'Teams',
          description: 'Manage active teams, update team info, and swap teams.',
          icon:  Icons.groups_rounded,
          onTap: () => _setView(DataManagementView.teams),
          accentColor: Colors.orange,
        ),
        _buildModuleCard(
          title: 'Players',
          description: 'Add players to teams and update player info.',
          icon: Icons.person_add_rounded,
          onTap: () => _setView(DataManagementView.players),
          accentColor: Colors.blue,
        ),
        _buildModuleCard(
          title: 'Fixtures',
          description: 'Update fixtures, or add fixtures manually.',
          icon: Icons.event_rounded,
          onTap: () => _setView(DataManagementView.fixtures),
          accentColor: Colors.green,
        ),
        _buildModuleCard(
          title: 'League Table',
          description: 'Manage league table positions and team records',
          icon: Icons.leaderboard_rounded,
          onTap: () => _setView(DataManagementView.standings),
          accentColor: Colors.deepPurple,
        ),
      ],
    );
  }

  // Helper methods from original implementation
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.accentColor),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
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
      width: Responsive.isMobile(context) ? double.infinity : 300,
      height: Responsive.isMobile(context) ? null : 88,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[100]!),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        description,
                        style: TextStyle(color: Colors.grey[500], fontSize: 11, height: 1.2),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isLoading)
                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5))
                else
                  Icon(Icons.sync_rounded, color: Colors.grey[300], size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModuleCard({
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    return Container(
      width: Responsive.isMobile(context) ? double.infinity : 360,
      height: Responsive.isMobile(context) ? null : 100,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[150] ?? Colors.black12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accentColor, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: TextStyle(color: Colors.grey[600], fontSize: 12, height: 1.3),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: Colors.grey[300]),
              ],
            ),
          ),
        ),
      ),
    );
  }


  // Sync Handlers
  Future<void> _handleFullSync() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Confirm Full System Sync'),
        content: const Text('This will update all Teams, Standings, Fixtures, and Results. Optimized for API rate limits.'),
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
      await _apiService.syncFull();
      ToastService.showSuccess('Full sync initiated.');
    } catch (e) {
      ToastService.showError('Full sync failed.');
    } finally {
      setState(() => _isSyncingFull = false);
    }
  }

  Future<void> _handleSyncTeams() async {
    setState(() => _isSyncingTeams = true);
    try {
      await _apiService.syncTeams();
      ToastService.showSuccess('Teams synced.');
    } catch (e) {
      ToastService.showError('Sync failed.');
    } finally {
      setState(() => _isSyncingTeams = false);
    }
  }

  Future<void> _handleSyncFixtures() async {
    setState(() => _isSyncingFixtures = true);
    try {
      await _apiService.syncFixtures();
      ToastService.showSuccess('Fixtures synced.');
    } catch (e) {
      ToastService.showError('Sync failed.');
    } finally {
      setState(() => _isSyncingFixtures = false);
    }
  }

  Future<void> _handleSyncStatistics() async {
    setState(() => _isSyncingStats = true);
    try {
      await _apiService.syncStatistics();
      ToastService.showInfo('Stats sync started.');
    } catch (e) {
      ToastService.showError('Sync failed.');
    } finally {
      setState(() => _isSyncingStats = false);
    }
  }

  Future<void> _handleSyncMasterTeams() async {
    setState(() => _isSyncingMaster = true);
    try {
      final result = await _masterService.syncMasterTeams();
      ToastService.showSuccess('Master Reference Pool updated (${result['totalSynced']}).');
    } catch (e) {
      ToastService.showError('Master sync failed.');
    } finally {
      setState(() => _isSyncingMaster = false);
    }
  }
}
