import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/toast_service.dart';
import '../../controllers/team_management_controller.dart';
import '../../controllers/team_controller.dart';
import '../../controllers/home_controller.dart';
import '../../models/premier_league_player_model.dart';
import 'team_preview_screen.dart';
import 'team_builder_screen.dart';
import '../league/epl_team_selection_screen.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({super.key});

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen>
    with TickerProviderStateMixin {
  late TeamManagementController _teamManagementController;
  late TeamController _teamController;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();

    // Initialize TeamManagementController and TeamController
    try {
      _teamManagementController = Get.find<TeamManagementController>();
      _teamController = Get.find<TeamController>();
    } catch (e) {
      print('[ERROR] Error initializing controllers: $e');
      // Try to register them manually as a fallback
      try {
        Get.put(TeamManagementController(), permanent: true);
        Get.put(TeamController(), permanent: true);
        _teamManagementController = Get.find<TeamManagementController>();
        _teamController = Get.find<TeamController>();
        print('[SUCCESS] Controllers registered manually');
      } catch (fallbackError) {
        print(
          '[ERROR] Failed to register controllers manually: $fallbackError',
        );
        ToastService.showError(
          'Team controllers not available. Please restart the app.',
        );
        return;
      }
    }

    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh team state when returning to this screen
    _refreshTeamState();
  }

  /// Refresh team state to ensure it's in sync with TeamController
  void _refreshTeamState() {
    try {
      // Force refresh TeamController state
      _teamController.forceRefresh();

      // Clear processing state if TeamController shows complete team
      if (_teamController.hasTeam.value && _teamController.isViewMode.value) {
        _teamManagementController.showProcessingState.value = false;
        print(
          '[INFO] Team management screen: Cleared processing state - team is complete',
        );
      }

      print('[INFO] Team management screen: Team state refreshed');
    } catch (e) {
      print('[ERROR] Team management screen: Failed to refresh team state: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      // appBar: const MainAppBar(),
      body: Obx(() {
        print(
          '[DEBUG] TeamManagementScreen build - isAuthenticated: ${_teamManagementController.isAuthenticated}',
        );
        print(
          '[DEBUG] TeamManagementScreen build - isLoading: ${_teamManagementController.isLoading.value}',
        );
        print(
          '[DEBUG] TeamManagementScreen build - hasTeam: ${_teamController.hasTeam.value}',
        );
        print(
          '[DEBUG] TeamManagementScreen build - hasDraftTeam: ${_teamController.hasDraftTeam.value}',
        );

        // Check authentication state
        if (!_teamManagementController.isAuthenticated) {
          print('[DEBUG] Showing unauthenticated state');
          return _buildUnauthenticatedState();
        }

        return Stack(
          children: [
            _buildMainContent(),
            // Historical loading overlay
            Obx(() {
              if (_teamManagementController.isLoadingHistory.value) {
                return Container(
                  color: Colors.black.withOpacity(0.3),
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                );
              }
              return const SizedBox.shrink();
            }),
          ],
        );
      }),
    );
  }

  Widget _buildMainContent() {
    return Obx(() {
      try {
        print('[DEBUG] Inside Obx - hasTeam: ${_teamController.hasTeam.value}');
        print(
          '[DEBUG] Inside Obx - hasDraftTeam: ${_teamController.hasDraftTeam.value}',
        );
        print(
          '[DEBUG] Inside Obx - showProcessingState: ${_teamManagementController.showProcessingState.value}',
        );

        // Check if data is still loading - only show if we don't have ANY data to show
        if (_teamManagementController.isLoading.value ||
            (_teamController.isTeamDataLoading.value &&
                !_teamController.hasTeam.value &&
                !_teamController.hasDraftTeam.value)) {
          print('[DEBUG] Showing team management skeleton loading state');
          return _buildTeamManagementSkeleton();
        }

        // Check if we should show processing state (team was just saved) - PRIORITY CHECK
        if (_teamManagementController.showProcessingState.value) {
          print('[DEBUG] Showing processing state');
          return _buildProcessingState();
        }

        // Check if user has a complete team - Use TeamController as source of truth
        if (_teamManagementController.hasTeam.value ||
            _teamController.hasTeam.value) {
          print('[DEBUG] Showing team management tabs');
          return Column(
            children: [
              // Custom TabBar with white background (constrained to responsive width)
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.maxContentWidth(context),
                  ),
                  child: Padding(
                    padding: Responsive.responsivePadding(context),
                    child: Container(
                      color: Theme.of(context).colorScheme.surface,
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          tabBarTheme: TabBarThemeData(
                            indicatorColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            labelColor: Theme.of(context).colorScheme.primary,
                            unselectedLabelColor: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            labelStyle: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 17,
                                desktop: 18,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                            unselectedLabelStyle: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 14,
                                tablet: 15,
                                desktop: 16,
                              ),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          indicatorWeight: 3,
                          tabs: const [
                            Tab(text: 'Overview', icon: Icon(Icons.dashboard)),
                            Tab(text: 'Players', icon: Icon(Icons.people)),
                            Tab(text: 'Stats', icon: Icon(Icons.analytics)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // TabBarView content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOverviewTab(),
                    _buildPlayersTab(),
                    _buildStatsTab(),
                  ],
                ),
              ),
            ],
          );
        }
        // Check if user has a draft team but no complete team - Use TeamController as source of truth
        else if (_teamController.hasDraftTeam.value) {
          print('[DEBUG] Showing draft team state');
          return _buildDraftTeamState();
        }
        // No team and no draft
        else {
          print('[DEBUG] Showing no team state');
          return _buildNoTeamState();
        }
      } catch (e) {
        print('[ERROR] Error accessing controllers: $e');
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Controllers Not Available',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Please restart the app to fix this issue',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Get.back(),
                child: const Text('Go Back'),
              ),
            ],
          ),
        );
      }
    });
  }

  void _showDeleteConfirmationDialog() {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.red, size: 24),
            const SizedBox(width: 8),
            const Text('Delete Team'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete your fantasy team?',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              // child: Column(
              //   crossAxisAlignment: CrossAxisAlignment.start,
              //   children: [
              //     Text(
              //       'This action will:',
              //       style: GoogleFonts.poppins(
              //         fontSize: 14,
              //         fontWeight: FontWeight.bold,
              //         color: Colors.red,
              //       ),
              //     ),
              //     const SizedBox(height: 4),
              //     Text(
              //       '• Refund all drafting points for selected players',
              //       style: Theme.of(
              //         context,
              //       ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
              //     ),
              //     Text(
              //       '• Permanently delete your team from Firebase',
              //       style: Theme.of(
              //         context,
              //       ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
              //     ),
              //     Text(
              //       '• Remove all player selections and statistics',
              //       style: Theme.of(
              //         context,
              //       ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
              //     ),
              //     Text(
              //       '• Clear your team formation and settings',
              //       style: Theme.of(
              //         context,
              //       ).textTheme.bodySmall?.copyWith(color: Colors.red[700]),
              //     ),
              //   ],
              // ),
            ),
            const SizedBox(height: 12),
            Text(
              'This action cannot be undone.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: _deleteTeam,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Team'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTeam() async {
    try {
      // Close the dialog first
      Get.back();

      // Show loading indicator
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      // Delete the team using TeamManagementController (independent of backend)
      final success = await _teamManagementController.deleteFantasyTeam();

      // Close loading dialog immediately
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      if (success) {
        // IMPORTANT: Also clear TeamController state so team builder screen knows user can draft again
        try {
          final teamController = Get.find<TeamController>();
          teamController
              .forceClearAllTeamData(); // Force clear without view mode check

          // Manually reset state variables since forceClearAllTeamData doesn't reset them
          teamController.isViewMode.value = false;
          teamController.hasTeam.value = false;
          teamController.hasDraftTeam.value = false;
          teamController.currentSavedTeam.value = null;
          teamController.currentDraftTeam.value = null;

          //  Also clear any draft team data from storage to prevent restoration
          await teamController.clearDraftTeamState();

          print(
            '[SUCCESS] TeamController state and draft data forcefully cleared after team deletion',
          );
        } catch (e) {
          print('[WARNING] Could not clear TeamController state: $e');
        }

        //  Refresh home controller to immediately show "no team" state
        try {
          final homeController = Get.find<HomeController>();
          homeController.refreshTeamConfig();
          print('[SUCCESS] Home controller refreshed after team deletion');
        } catch (e) {
          print('[WARNING] Could not refresh home controller: $e');
        }

        // Show success message
        // ToastService.showSuccess(
        //  'Your team has been deleted successfully.',
        // );

        // Wait a moment for the snackbar to show, then navigate back
        await Future.delayed(const Duration(milliseconds: 300));
        Get.back(); // Go back to previous screen (likely home)
      } else {
        // Show error message if deletion failed
        ToastService.showError('Failed to delete team. Please try again.');
      }
    } catch (e) {
      // Close loading dialog if still open
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      ToastService.showError('Failed to delete team. Please try again.');
    }
  }

  Widget _buildDraftTeamState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Draft Status Card
              _buildDraftStatusCard(),
              const SizedBox(height: 16),
              // Draft Team Actions
              _buildDraftTeamActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDraftTeamActions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Complete Your Team',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Finish drafting your team to start managing it and competing in the fantasy league.',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _continueDraft(),
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Continue Draft'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showDeleteDraftDialog(),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Delete Draft'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red[600],
                    side: BorderSide(color: Colors.red[300]!),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoTeamState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sports_soccer,
            size: 80,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No Team Created',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your fantasy team to start managing it',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Get.toNamed('/team/create'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
            child: const Text('Create Team'),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Padding(
            padding: Responsive.responsivePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Draft Status Card (if applicable) - Use TeamController as source of truth
                Obx(() {
                  if (_teamController.hasDraftTeam.value &&
                      !_teamController.hasTeam.value) {
                    return Column(
                      children: [
                        _buildDraftStatusCard(),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 2,
                        ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                }),
                // Team Score Card (only show if there's a saved team) - Use both controllers for stability
                Obx(() {
                  if (_teamManagementController.hasTeam.value ||
                      _teamController.hasTeam.value) {
                    return Column(
                      children: [
                        _buildTeamScoreCard(),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 2,
                        ),
                        // Formation Card
                        _buildFormationCard(),
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 2,
                        ),
                        // Quick Actions
                        _buildQuickActionsCard(),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                }),
                // No Team State (when there's no team and no draft) - Use both controllers for stability
                Obx(() {
                  if (!_teamManagementController.hasTeam.value &&
                      !_teamController.hasTeam.value &&
                      !_teamController.hasDraftTeam.value) {
                    return _buildNoTeamOverviewState();
                  }
                  return const SizedBox.shrink();
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDraftStatusCard() {
    return Obx(() {
      final draftInfo = _teamController.draftTeamInfo.value;
      if (draftInfo == null) return const SizedBox.shrink();

      // Get accurate player count from team controller
      int playerCount = draftInfo['playerCount'] as int? ?? 0;
      if (!_teamController.isTeamDataLoading.value) {
        playerCount = _teamController.selected.length;
      }

      final hasFormation = draftInfo['hasFormation'] as bool? ?? false;
      final hasManager = draftInfo['hasManager'] as bool? ?? false;
      final formationName = draftInfo['formationName'] as String?;
      final managerName = draftInfo['managerName'] as String?;
      final teamName = draftInfo['teamName'] as String? ?? 'Unknown Team';

      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade600, Colors.blue.shade700],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.blue.withOpacity(0.3),
              blurRadius: 12,
              offset: Offset(0, Responsive.responsiveSpacing(context) * 0.75),
            ),
          ],
        ),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with team name and status
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(
                      Responsive.responsiveSpacing(context),
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.sports_soccer,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Draft in Progress',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 20,
                              tablet: 22,
                              desktop: 24,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          teamName,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Status grid
              Container(
                padding: EdgeInsets.all(
                  Responsive.responsiveSpacing(context) * 1.5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildDraftStatusItem(
                        'Players',
                        '$playerCount/11',
                        playerCount == 11,
                        Icons.people,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 40,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    Expanded(
                      child: _buildDraftStatusItem(
                        'Formation',
                        hasFormation ? (formationName ?? 'Set') : 'Pending',
                        hasFormation,
                        Icons.sports_soccer,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 40,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    Expanded(
                      child: _buildDraftStatusItem(
                        'Manager',
                        hasManager ? (managerName ?? 'Set') : 'Pending',
                        hasManager,
                        Icons.person,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildDraftStatusItem(
    String label,
    String value,
    bool isComplete,
    IconData icon,
  ) {
    return Column(
      children: [
        Icon(
          icon,
          color: isComplete ? Colors.white : Colors.white70,
          size: Responsive.responsiveIconSize(context),
        ),
        SizedBox(height: Responsive.responsiveSpacing(context)),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white70,
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: Responsive.responsiveSpacing(context) * 0.5),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
            ),
            fontWeight: FontWeight.bold,
            color: isComplete ? Colors.white : Colors.white70,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildUnauthenticatedState() {
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'Authentication Required',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please log in to manage your team',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Get.offAllNamed('/login'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Go to Login',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoTeamOverviewState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.withOpacity(0.1)
            : Colors.grey[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        children: [
          Icon(
            Icons.sports_soccer_outlined,
            size: 80,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No Team Created',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start building your fantasy team to begin competing',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              Get.to(() => const EPLTeamSelectionScreen());
            },
            icon: const Icon(Icons.add),
            label: const Text('Start Drafting'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _continueDraft() async {
    final draftInfo = await _teamManagementController.getDraftTeamInfo();
    if (draftInfo != null) {
      final teamId = draftInfo['teamId'] as String?;
      final teamName = draftInfo['teamName'] as String?;

      // Validate only teamName is required for mixed teams
      if (teamName != null && teamName.isNotEmpty) {
        Get.to(
          () => TeamBuilderScreen(
            selectedTeamId: teamId, // Can be null for mixed teams
            selectedTeamName: teamName,
            // bottomNavIndex: 1, // Team management index
          ),
        );
      }
    }
  }

  void _showDeleteDraftDialog() {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
            const SizedBox(width: 8),
            const Text('Delete Draft Team'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to delete your draft team?',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This action will:',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[700],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Refund all drafting points for selected players',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                  Text(
                    '• Delete all selected players and formation',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                  Text(
                    '• Remove coach selection and team settings',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.orange[700]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This action cannot be undone.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Get.back(); // Close dialog first
              await _deleteDraftTeam();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteDraftTeam() async {
    try {
      // Show loading indicator
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      // Delete the draft team using TeamManagementController (independent of backend)
      await _teamManagementController.clearDraftTeam();

      // IMPORTANT: Also clear TeamController draft state
      try {
        final teamController = Get.find<TeamController>();
        teamController
            .forceClearAllTeamData(); // Force clear without view mode check

        // Manually reset state variables since forceClearAllTeamData doesn't reset them
        teamController.isViewMode.value = false;
        teamController.hasTeam.value = false;
        teamController.hasDraftTeam.value = false;
        teamController.currentSavedTeam.value = null;
        teamController.currentDraftTeam.value = null;

        //  Also clear any draft team data from storage to prevent restoration
        await teamController.clearDraftTeamState();

        print(
          '[SUCCESS] TeamController draft state and storage data forcefully cleared after draft deletion',
        );
      } catch (e) {
        print('[WARNING] Could not clear TeamController draft state: $e');
      }

      // Close loading dialog immediately
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      // Show success message
      // ToastService.showSuccess(
      //   'Your draft team has been deleted successfully.',
      // );
    } catch (e) {
      // Close loading dialog if still open
      if (Get.isDialogOpen == true) {
        Get.back();
      }

      // Show error message
      ToastService.showError('Failed to delete draft team. Please try again.');
    }
  }

  Widget _buildTeamScoreCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team Name
          Row(
            children: [
              Icon(Icons.sports_soccer, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _teamManagementController.teamName.value,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  // overflow: TextOverflow.ellipsis, // Removed to show full name
                  maxLines: 2,
                ),
              ),
              // Gameweek Selector
              _buildGameweekSelector(),
            ],
          ),

          // Historical view badge removed
          const SizedBox(height: 8),

          // Manager Name
          if (_teamManagementController.selectedManagerName.value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Row(
                children: [
                  const Icon(Icons.person, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Manager: ${_teamManagementController.selectedManagerName.value}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Text(
            'Team Score',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            _teamManagementController.totalScore.value.toStringAsFixed(1),
            style: GoogleFonts.poppins(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatItem(
                'Starting XI',
                _teamManagementController.selectedPlayers.length.toString(),
              ),
              const SizedBox(width: 24),
              _buildStatItem(
                'Substitutes',
                _teamManagementController.substitutes.length.toString(),
              ),
              const SizedBox(width: 24),
              _buildStatItem(
                'Avg Score',
                _teamManagementController.getAverageScore().toStringAsFixed(1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGameweekSelector() {
    return Obx(() {
      final available = _teamManagementController.availableGameweeks;
      final selected = _teamManagementController.selectedGameweek.value;

      if (available.isEmpty) return const SizedBox.shrink();

      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 2,
        ), // Reduced padding
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: selected,
            hint: Text(
              'Week',
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
            ),
            dropdownColor: AppTheme.accentColor,
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: Colors.white,
              size: 18,
            ),
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            items: [
              const DropdownMenuItem<int>(value: 0, child: Text('Total')),
              ...available.map((int gw) {
                return DropdownMenuItem<int>(
                  value: gw,
                  child: Text(
                    'Week $gw${gw == _teamManagementController.currentGameweek.value ? " (Current)" : ""}',
                  ),
                );
              }),
            ],
            onChanged: (int? newValue) {
              if (newValue != null) {
                _teamManagementController.selectGameweek(newValue);
              }
            },
          ),
        ),
      );
    });
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildFormationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Formation',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, dynamic>?>(
            future: _teamManagementController.getCurrentFormation(),
            builder: (context, snapshot) {
              final formation = snapshot.data;
              if (formation == null) {
                return const Text('No formation selected');
              }

              return Column(
                children: [
                  Text(
                    formation['name'] ?? 'Unknown Formation',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.accentColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formation['description'] ??
                        'Formation details not available',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Actions',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'Edit Team',
                  Icons.edit,
                  () => ToastService.showInfo(
                    'You can\'t edit team now. Wait for the next team draft window.',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildActionButton(
                  'View Team',
                  Icons.visibility,
                  () => Get.to(() => const TeamPreviewScreen(isViewMode: true)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: _buildDeleteButton())]),
        ],
      ),
    );
  }

  Widget _buildDeleteButton() {
    return GestureDetector(
      onTap: _showDeleteConfirmationDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline, color: Colors.red, size: 20),
            const SizedBox(width: 8),
            Text(
              'Delete Team',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: AppTheme.accentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.accentColor, size: 20),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTheme.accentColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayersTab() {
    return Obx(() {
      // Only show players if there's a saved team
      if (!_teamManagementController.hasTeam.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people,
                size: 64,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'No Team Players',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete your team draft to view players',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      }

      final allPlayers = [
        ..._teamManagementController.selectedPlayers,
        ..._teamManagementController.substitutes,
      ];

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: ListView.builder(
            padding: Responsive.responsivePadding(context),
            itemCount: allPlayers.length + 2, // +2 for section headers
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildSectionHeader(
                  'Starting XI',
                  _teamManagementController.selectedPlayers.length,
                );
              } else if (index ==
                  _teamManagementController.selectedPlayers.length + 1) {
                return _buildSectionHeader(
                  'Substitutes',
                  _teamManagementController.substitutes.length,
                );
              } else if (index <=
                  _teamManagementController.selectedPlayers.length) {
                final player =
                    _teamManagementController.selectedPlayers[index - 1];
                return _buildPlayerCard(player, isSubstitute: false);
              } else {
                final player =
                    _teamManagementController.substitutes[index -
                        _teamManagementController.selectedPlayers.length -
                        2];
                return _buildPlayerCard(player, isSubstitute: true);
              }
            },
          ),
        ),
      );
    });
  }

  Widget _buildSectionHeader(String title, int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12, top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.accentColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.accentColor,
            ),
          ),
          const Spacer(),
          Text(
            '$count players',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppTheme.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCard(
    PremierLeaguePlayer player, {
    required bool isSubstitute,
  }) {
    final colors = {
      'GK': Colors.blue,
      'DEF': Colors.green,
      'MID': Colors.orange,
      'FWD': Colors.red,
    };
    final positionColor = colors[player.position] ?? Colors.grey;
    final playerScore = player.totalPoints;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSubstitute
              ? Theme.of(context).colorScheme.outline
              : positionColor.withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          // Player Image
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey.shade700
                  : Colors.grey[200],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                player.fullPhotoUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.person,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Player Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        player.name,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (isSubstitute)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'SUB',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${player.position} • ${player.teamShortName}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          // Player Score
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: playerScore > 0
                  ? AppTheme.accentColor.withOpacity(0.1)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${playerScore} pts',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: playerScore > 0
                    ? AppTheme.accentColor
                    : Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    return Obx(() {
      // Only show stats if there's a saved team
      if (!_teamManagementController.hasTeam.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.sports_soccer,
                size: 64,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'No Team Stats Available',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete your team draft to view statistics',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: Responsive.responsivePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.maxContentWidth(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Team Overview Stats
                _buildTeamOverviewStats(),
                SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                // Top Performers
                _buildTopPerformersCard(),
                SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                // Position Distribution
                _buildPositionDistributionCard(),
                SizedBox(height: Responsive.responsiveSpacing(context) * 2),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildTeamOverviewStats() {
    return SizedBox(
      height: 200,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.sports_soccer,
                    color: AppTheme.primaryColor,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Team Statistics',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Total Points',
                        value:
                            '${_teamManagementController.teamStatistics['totalFantasyPoints'] ?? 0}',
                        icon: Icons.emoji_events_outlined,
                        color: AppTheme.accentColor,
                      ),
                    ),
                    Container(
                      height: 85,
                      width: 2,
                      color: Theme.of(context).colorScheme.outline,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Average Points',
                        value:
                            '${_teamManagementController.getAverageScore().toStringAsFixed(1)}',
                        icon: Icons.trending_up,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    Container(
                      height: 85,
                      width: 2,
                      color: Theme.of(context).colorScheme.outline,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Players',
                        value: '${_teamManagementController.getTotalPlayers()}',
                        icon: Icons.groups_2,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 12),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTopPerformersCard() {
    final topPerformers = _teamManagementController.getTopPerformers();

    return SizedBox(
      height: 280,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.emoji_events,
                    color: AppTheme.primaryColor,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Top Performers',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: topPerformers.isNotEmpty
                    ? ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: topPerformers.length,
                        itemBuilder: (context, index) {
                          final player = topPerformers[index];
                          return _buildTopPerformerTile(index + 1, player);
                        },
                      )
                    : Center(
                        child: Text(
                          'No players with points yet',
                          style: GoogleFonts.poppins(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopPerformerTile(int position, PremierLeaguePlayer player) {
    final colors = [Colors.amber, Colors.grey, Colors.brown];
    final color = position <= 3 ? colors[position - 1] : Colors.grey;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Center(
              child: Text(
                '$position',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  '${player.teamShortName} • ${player.position}',
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${player.totalPoints} pts',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPositionDistributionCard() {
    final positionCount = _teamManagementController.getPositionDistribution();

    return SizedBox(
      height: 220,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Position Distribution',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: positionCount.length,
                itemBuilder: (context, index) {
                  final entry = positionCount.entries.elementAt(index);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            entry.key,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: LinearProgressIndicator(
                            value: entry.value / 11.0,
                            backgroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.grey.shade700
                                : Colors.grey[200],
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          entry.value.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessingState() {
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Padding(
            padding: Responsive.responsivePadding(context),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated loading indicator
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primaryColor.withOpacity(0.1),
                        AppTheme.accentColor.withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // Professional loading message
                Text(
                  'Setting Up Your Team',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  'We\'re calculating your team statistics and updating the leaderboards. This will only take a moment.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                // Processing steps indicator
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outline,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.black.withOpacity(0.3)
                            : Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildProcessingStep('Calculating Team Scores', true),
                      const SizedBox(height: 12),
                      _buildProcessingStep('Updating Standings', true),
                      const SizedBox(height: 12),
                      _buildProcessingStep('Computing Statistics', true),
                      const SizedBox(height: 12),
                      _buildProcessingStep('Finalizing Data', false),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Estimated time
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Estimated time: 10-15 seconds',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProcessingStep(String step, bool completed) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: completed
                ? AppTheme.accentColor
                : Theme.of(context).colorScheme.outline,
          ),
          child: completed
              ? const Icon(Icons.check, color: Colors.white, size: 12)
              : const SizedBox(),
        ),
        const SizedBox(width: 12),
        Text(
          step,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: completed
                ? AppTheme.accentColor
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildTeamManagementSkeleton() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final highlightColor = isDark ? Colors.grey[700]! : Colors.grey[100]!;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Column(
            children: [
              // Tab Bar Skeleton
              Container(
                height: 48,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    bottom: BorderSide(
                      color: Theme.of(context).dividerColor.withOpacity(0.1),
                    ),
                  ),
                ),
                child: Row(
                  children: List.generate(
                    3,
                    (index) => Expanded(
                      child: Center(
                        child: Shimmer.fromColors(
                          baseColor: baseColor,
                          highlightColor: highlightColor,
                          child: Container(
                            width: 80,
                            height: 16,
                            decoration: BoxDecoration(
                              color: baseColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Content Skeleton (Overview Tab mimics)
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      // Team Score Card Skeleton (Matches _buildTeamScoreCard)
                      Shimmer.fromColors(
                        baseColor: baseColor,
                        highlightColor: highlightColor,
                        child: Container(
                          height: 220, // Approx height of score card
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Formation Card Skeleton (Matches _buildFormationCard)
                      Shimmer.fromColors(
                        baseColor: baseColor,
                        highlightColor: highlightColor,
                        child: Container(
                          height: 120, // Approx height of formation card
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Quick Actions Skeleton (Matches _buildQuickActionsCard)
                      Shimmer.fromColors(
                        baseColor: baseColor,
                        highlightColor: highlightColor,
                        child: Container(
                          height: 150, // Approx height of quick actions
                          decoration: BoxDecoration(
                            color: baseColor,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
