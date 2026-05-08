import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../utils/responsive.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';
import '../../controllers/admin/admin_dashboard_controller.dart';
import '../../widgets/admin/admin_sidebar.dart';
// TODO: Uncomment when Current Gameweek section is enabled
// import '../../../widgets/admin/gameweek_widget.dart';
import '../../widgets/admin/top_users_widget.dart';
import '../../widgets/admin/activity_chart_widget.dart';
import '../../models/admin/analytics_model.dart';
import '../../services/admin/admin_services_init.dart';
import '../../services/admin/admin_auth_service.dart';
import '../../services/admin/date_range_filter_service.dart';
import '../../services/toast_service.dart';
import 'users/users_list_screen.dart';
import 'awards/awards_list_screen.dart';
import 'leaderboards/leaderboards_admin_screen.dart';
import 'data/data_management_screen.dart';
import 'api_football/api_usage_screen.dart';
import 'cron_jobs/cron_jobs_screen.dart';
import 'analytics/analytics_screen.dart';
import 'server/server_metrics_screen.dart';
import 'logs/usage_logs_screen.dart';
import 'videos/videos_management_screen.dart';
import 'predictions/prediction_management_screen.dart';
import 'knockout/knockout_manager_screen.dart';
import 'profile/admin_profile_screen.dart';

/// Main admin dashboard screen
/// Responsive design for mobile, tablet, and web
/// Desktop: Always visible collapsible sidebar
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  bool _sidebarExpanded = true; // Sidebar expanded by default on desktop

  @override
  void initState() {
    super.initState();
    final controller = Get.put(AdminDashboardController());
    controller.navigateToScreen = _onItemSelected;
  }

  final List<Widget> _screens = [
    const _DashboardContent(),
    const UsersListScreen(),
    const AwardsListScreen(),
    const LeaderboardsAdminScreen(),
    const DataManagementScreen(),
    const ApiUsageScreen(),
    const CronJobsScreen(),
    const AnalyticsScreen(),
    const ServerMetricsScreen(),
    const UsageLogsScreen(),
    const VideosManagementScreen(),
    const PredictionManagementScreen(),
    const KnockoutManagerScreen(),
    const AdminProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);
    final isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: isMobile ? _buildAppBar(context) : null,
      drawer: isMobile ? _buildMobileDrawer(context) : null,
      body: isDesktop
          ? _buildDesktopLayout(context)
          : _buildMobileLayout(context),
    );
  }

  Widget _buildDesktopLayout(BuildContext context) {
    return Row(
      children: [
        // Collapsible sidebar - always visible on desktop
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: _sidebarExpanded ? 280 : 70,
          child: AdminSidebar(
            selectedIndex: _selectedIndex,
            isExpanded: _sidebarExpanded,
            onItemSelected: _onItemSelected,
            onToggle: () {
              setState(() {
                _sidebarExpanded = !_sidebarExpanded;
              });
            },
          ),
        ),
        // Main content area
        Expanded(
          child: Column(
            children: [
              // Top app bar for desktop
              _buildDesktopAppBar(context),
              // Content
              Expanded(child: _screens[_selectedIndex]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return Column(
      children: [
        // Main content - takes available space
        Expanded(child: _screens[_selectedIndex]),
        // Bottom navigation - always at bottom
        _buildBottomNavigation(context),
      ],
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final authService = getAdminAuthService();
    return AppBar(
      backgroundColor: AppTheme.accentColor,
      foregroundColor: Colors.white,
      elevation: 2,
      shadowColor: Colors.black12,
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text(
        _getAppBarTitle(),
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 18,
          color: Colors.white,
        ),
      ),
      actions: [
        _buildTopBarProfile(context, authService: authService, isMobile: true),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildDesktopAppBar(BuildContext context) {
    final authService = getAdminAuthService();
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: AppTheme.accentColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Spacer to balance the centered title
          const SizedBox(width: 140),
          Expanded(
            child: Center(
              child: Text(
                _getAppBarTitle(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          _buildTopBarProfile(context, authService: authService),
        ],
      ),
    );
  }

  Widget _buildTopBarProfile(
    BuildContext context, {
    AdminAuthService? authService,
    bool isMobile = false,
  }) {
    final service = authService ?? getAdminAuthService();
    return Obx(() {
      final admin = service.currentAdmin.value;
      return PopupMenuButton<int>(
        offset: const Offset(0, 50),
        onSelected: _onItemSelected,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 13, // Profile
            child: Row(
              children: [
                Icon(Icons.person_outline, size: 20, color: Colors.grey[700]),
                const SizedBox(width: 12),
                const Text('My Profile'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 15, // Return to App
            child: Row(
              children: [
                Icon(Icons.exit_to_app, size: 20, color: Colors.blue[600]),
                const SizedBox(width: 12),
                const Text('Switch to User Portal'),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 14, // Logout
            child: Row(
              children: [
                Icon(Icons.logout, size: 20, color: Colors.red[400]),
                const SizedBox(width: 12),
                Text('Logout', style: TextStyle(color: Colors.red[400])),
              ],
            ),
          ),
        ],
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 4 : 12,
              vertical: 6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isMobile) ...[
                  Flexible(
                    child: Text(
                      admin?.displayName ?? 'Admin',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white24,
                  backgroundImage: admin?.photoURL != null
                      ? NetworkImage(admin!.photoURL!)
                      : null,
                  child: admin?.photoURL == null
                      ? Text(
                          _getInitials(admin?.displayName),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                if (!isMobile) ...[const SizedBox(width: 4)],
              ],
            ),
          ),
        ),
      );
    });
  }

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return 'A';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  Widget _buildMobileDrawer(BuildContext context) {
    return AdminSidebar(
      selectedIndex: _selectedIndex,
      isExpanded: true,
      onItemSelected: (index) {
        _onItemSelected(index);
        Navigator.of(context).pop();
      },
      onToggle: () {},
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 65,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(Icons.dashboard, 'Dashboard', 0),
              _buildBottomNavItem(Icons.people, 'Users', 1),
              _buildBottomNavItem(Icons.emoji_events, 'Awards', 2),
              _buildBottomNavItem(Icons.more_horiz, 'More', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(IconData icon, String label, int index) {
    final isMoreOption = index == 3;
    // For "More" option, check if any of the menu options (3-9) are selected
    final isSelected = isMoreOption
        ? _selectedIndex >= 3 && _selectedIndex <= 11
        : _selectedIndex == index;

    return GestureDetector(
      onTap: () {
        if (isMoreOption) {
          _showMoreOptionsMenu(context);
        } else {
          _onItemSelected(index);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? AppTheme.accentColor : Colors.grey[600],
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? AppTheme.accentColor : Colors.grey[600],
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMoreOptionsMenu(BuildContext context) {
    final auth = getAdminAuthService();
    final isAdmin = auth.currentAdmin.value?.role == 'super_admin';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Text(
                  'More Options',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              const Divider(height: 1),
              // Filtered list based on permissions - must match sidebar logic
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.leaderboard,
                  title: 'Leaderboards',
                  index: 3,
                ),
              if (auth.hasPermission('manage_data') || isAdmin)
                _buildMoreOptionItem(
                  context,
                  icon: Icons.storage,
                  title: 'Data Management',
                  index: 4,
                ),
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.api,
                  title: 'API Usage',
                  index: 5,
                ),
              if (auth.hasPermission('view_analytics'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.schedule,
                  title: 'Cron Jobs',
                  index: 6,
                ),
              if (auth.hasPermission('view_analytics'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.analytics,
                  title: 'Analytics',
                  index: 7,
                ),
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.health_and_safety_rounded,
                  title: 'Platform Health',
                  index: 8,
                ),
              if (auth.hasPermission('view_logs'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.description,
                  title: 'Usage Logs',
                  index: 9,
                ),
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.video_library,
                  title: 'Videos',
                  index: 10,
                ),
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.online_prediction,
                  title: 'Predictions',
                  index: 11,
                ),
              if (auth.hasPermission('view_users'))
                _buildMoreOptionItem(
                  context,
                  icon: Icons.account_tree_outlined,
                  title: 'FIFA World Cup 2026',
                  index: 12,
                ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMoreOptionItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        _onItemSelected(index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? AppTheme.accentColor : Colors.grey[600],
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected ? AppTheme.accentColor : Colors.black87,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check, color: AppTheme.accentColor, size: 20),
          ],
        ),
      ),
    );
  }

  String _getAppBarTitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'User Management';
      case 2:
        return 'Award Management';
      case 3:
        return 'Leaderboards';
      case 4:
        return 'Data Management';
      case 5:
        return 'API Usage';
      case 6:
        return 'Cron Jobs';
      case 7:
        return 'Analytics';
      case 8:
        return 'Platform Health';
      case 9:
        return 'Usage Logs';
      case 10:
        return 'Video Management';
      case 11:
        return 'Prediction Management';
      case 12:
        return 'FIFA World Cup 2026';
      case 13:
        return 'My Profile';
      default:
        return 'Admin Dashboard';
    }
  }

  Future<void> _onItemSelected(int index) async {
    if (index == 14) {
      // Logout
      try {
        final authService = getAdminAuthService();
        await authService.logout();
        ToastService.showSuccess('Logged out successfully.');
      } catch (e) {
        print('Error during logout: $e');
        ToastService.showError('Logout failed: $e');
      }
      Get.offAllNamed(AppRoutes.adminLogin);
      return;
    }
    if (index == 15) {
      // Return to Main App
      final service = getAdminAuthService();
      await service.switchToMainApp();
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }
}

/// Dashboard content widget
class _DashboardContent extends StatelessWidget {
  const _DashboardContent();

  static void _showCustomDateRangePicker(
    BuildContext context,
    AdminDashboardController controller,
  ) async {
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now;

    // Get initial dates
    DateTime? startDate = controller.customActivityStartDate.value;
    DateTime? endDate = controller.customActivityEndDate.value;

    // If no dates set, default to last 7 days
    if (startDate == null || endDate == null) {
      endDate = now;
      startDate = now.subtract(const Duration(days: 7));
    }

    // Show date picker for start date with white background theme
    final pickedStartDate = await showDatePicker(
      context: context,
      initialDate: startDate,
      firstDate: firstDate,
      lastDate: endDate,
      helpText: 'Select Start Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.accentColor,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
              surface: Colors.white,
            ),
            dialogBackgroundColor: Colors.white,
            textTheme: Theme.of(context).textTheme.apply(
              bodyColor: Colors.black87,
              displayColor: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedStartDate == null) return;

    // Show date picker for end date with white background theme
    final pickedEndDate = await showDatePicker(
      context: context,
      initialDate: endDate.isAfter(pickedStartDate) ? endDate : pickedStartDate,
      firstDate: pickedStartDate,
      lastDate: lastDate,
      helpText: 'Select End Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.accentColor,
              onPrimary: Colors.white,
              onSurface: Colors.black87,
              surface: Colors.white,
            ),
            dialogBackgroundColor: Colors.white,
            textTheme: Theme.of(context).textTheme.apply(
              bodyColor: Colors.black87,
              displayColor: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedEndDate == null) return;

    // Validate the range
    final validationError = DateRangeFilterService.validateCustomRange(
      startDate: pickedStartDate,
      endDate: pickedEndDate,
    );

    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationError),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Set the custom range
    controller.setCustomActivityRange(pickedStartDate, pickedEndDate);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AdminDashboardController>();

    return SingleChildScrollView(
      // Prevent scroll from affecting layout
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildWelcomeSection(context),
          const SizedBox(height: 32),
          Obx(() => _buildKPIRow(context, controller)),
          const SizedBox(height: 24),
          // TODO: Uncomment when gameweekRankings data is available
          // Current Gameweek section - commented out until data is available
          // The section requires:
          // 1. gameweekRankings collection with data for current gameweek
          // 2. systemConfig/gameweekConfig document with currentGameweek
          // 3. standings array in gameweekRankings document
          /*
          Obx(() {
            final gameweekInfo = controller.currentGameweek.value;
            if (gameweekInfo == null) {
              return const SizedBox.shrink();
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GameweekWidget(gameweekInfo: gameweekInfo),
                const SizedBox(height: 24),
              ],
            );
          }),
          */
          // Activity Chart - isolated container to prevent layout shifts
          // Use RepaintBoundary to isolate chart repaints and prevent affecting other widgets
          RepaintBoundary(
            child: Obx(
              () => ActivityChartWidget(
                data: controller.userActivityData,
                selectedRange: controller.selectedActivityRange.value,
                isLoading: controller.isAnalyticsLoading.value,
                onRangeChanged: controller.setActivityRange,
                customStartDate: controller.customActivityStartDate.value,
                customEndDate: controller.customActivityEndDate.value,
                onCustomRangeTap: () =>
                    _DashboardContent._showCustomDateRangePicker(
                      context,
                      controller,
                    ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Top Users and System Status - isolated containers
          Responsive.isDesktop(context)
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Container(
                        constraints: const BoxConstraints(),
                        child: _TopUsersWidgetWrapper(controller: controller),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 1,
                      child: Container(
                        constraints: const BoxConstraints(),
                        child: Obx(() => _buildStatsGrid(context, controller)),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      constraints: const BoxConstraints(),
                      child: _TopUsersWidgetWrapper(controller: controller),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      constraints: const BoxConstraints(),
                      child: Obx(() => _buildStatsGrid(context, controller)),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildKPIRow(
    BuildContext context,
    AdminDashboardController controller,
  ) {
    final kpiData = [
      {
        'title': 'Total Users',
        'value': controller.totalUsers.value.toString(),
        'icon': Icons.groups_rounded,
        'color': const Color(0xFF5B8DEF),
        'screenIndex': 1, // Users screen
      },
      {
        'title': 'Online Users',
        'value': controller.onlineUsers.value.toString(),
        'icon': Icons.wifi_tethering_rounded,
        'color': const Color(0xFF2CC08C),
        'screenIndex': 1, // Users screen (admins can filter by online)
      },
      {
        'title': 'Total Teams',
        'value': controller.totalTeams.value.toString(),
        'icon': Icons.diversity_3_rounded,
        'color': const Color(0xFFFFA53B),
        'screenIndex': null, // No dedicated screen
      },
      {
        'title': 'Cron Jobs',
        'value': controller.totalCronJobs.value.toString(),
        'icon': Icons.schedule_rounded,
        'color': const Color(0xFF3BC8EF),
        'screenIndex': 6, // Cron Jobs screen
      },
      {
        'title': 'API Quota',
        'value': '${controller.apiQuotaUsage.value.toStringAsFixed(2)}%',
        'icon': Icons.api_rounded,
        'color': Colors.purple,
        'screenIndex': 5, // API Usage screen
      },
      {
        'title': 'Platform Health',
        'value': controller.serverHealthy.value ? 'Healthy' : 'Unstable',
        'icon': Icons.health_and_safety_rounded,
        'color': controller.serverHealthy.value
            ? const Color(0xFF4CAF50)
            : const Color(0xFFE53935),
        'screenIndex': 8, // Platform Health screen
      },
    ];

    Widget buildCard(Map<String, dynamic> data) {
      final screenIndex = data['screenIndex'] as int?;
      return _buildKPICard(
        data['title'] as String,
        data['value'] as String,
        data['icon'] as IconData,
        data['color'] as Color,
        onTap: screenIndex != null
            ? () => controller.navigateToScreen?.call(screenIndex)
            : null,
      );
    }

    Widget metricsGrid;

    if (Responsive.isMobile(context)) {
      metricsGrid = Column(
        children: [
          Row(
            children: [
              Expanded(child: buildCard(kpiData[0])),
              const SizedBox(width: 12),
              Expanded(child: buildCard(kpiData[1])),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: buildCard(kpiData[2])),
              const SizedBox(width: 12),
              Expanded(child: buildCard(kpiData[3])),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: buildCard(kpiData[4])),
              const SizedBox(width: 12),
              Expanded(child: buildCard(kpiData[5])),
            ],
          ),
        ],
      );
    } else {
      metricsGrid = LayoutBuilder(
        builder: (context, constraints) {
          final columns = Responsive.isDesktop(context) ? 5 : 4;
          const spacing = 16.0;
          final cardWidth =
              (constraints.maxWidth - ((columns - 1) * spacing)) / columns;
          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: kpiData
                .map(
                  (data) => SizedBox(width: cardWidth, child: buildCard(data)),
                )
                .toList(),
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Key Metrics',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        metricsGrid,
      ],
    );
  }

  Widget _buildWelcomeSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome to GoSpeed Hub Admin Panel',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 22,
                tablet: 26,
                desktop: 28,
              ),
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Monitor and manage your GoSpeed Hub platform with real-time insights and comprehensive analytics.',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              color: Colors.grey[600],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKPICard(
    String title,
    String value,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = Responsive.isMobile(context)
            ? 116.0
            : Responsive.isTablet(context)
            ? 124.0
            : 130.0;

        return SizedBox(
          height: height,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: constraints.maxWidth,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 15,
                                tablet: 16,
                                desktop: 16,
                              ),
                              fontWeight: FontWeight.w600,
                              color: Colors.black54,
                            ),
                            softWrap: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: color, size: 32),
                            if (onTap != null) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                color: Colors.grey[400],
                                size: 12,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: TextStyle(
                          fontSize: Responsive.isMobile(context)
                              ? 22.0
                              : Responsive.isTablet(context)
                              ? 24.0
                              : 28.0,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatsGrid(
    BuildContext context,
    AdminDashboardController controller,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'System Status',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          _buildStatCard(
            title: 'Platform Health',
            value: controller.serverHealthy.value ? 'Healthy' : 'Unstable',
            icon: Icons.health_and_safety_rounded,
            color: controller.serverHealthy.value ? Colors.green : Colors.red,
          ),
          const SizedBox(height: 12),
          _buildStatCard(
            title: 'Cron Jobs',
            value: controller.totalCronJobs.value.toString(),
            icon: Icons.schedule,
            color: const Color(0xFF3BC8EF),
          ),
          const SizedBox(height: 12),
          _buildStatCard(
            title: controller.apiAccountStatus.value != null
                ? '${controller.apiAccountStatus.value!.plan} Plan'
                : 'API Quota',
            value: controller.apiAccountStatus.value != null
                ? '${controller.apiAccountStatus.value!.requestsUsed} / ${controller.apiAccountStatus.value!.dailyLimit}'
                : '${controller.apiQuotaUsage.value.toStringAsFixed(2)}%',
            icon: Icons.api_rounded,
            color: Colors.purple,
            subtitle: controller.apiAccountStatus.value != null
                ? 'Daily usage (Live)'
                : 'Quota utilized',
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[500],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Wrapper for TopUsersWidget to handle category selection
class _TopUsersWidgetWrapper extends StatelessWidget {
  final AdminDashboardController controller;

  const _TopUsersWidgetWrapper({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final category = controller.topUsersCategory.value;

      // Access both lists to ensure GetX tracks them all
      final gameweek = controller.topUsersGameweek;
      final season = controller.topUsersSeason;

      // Select the appropriate list based on category
      final users = <TopUser>[...(category == 'gameweek' ? gameweek : season)];

      return TopUsersWidget(
        users: users,
        category: category,
        onCategoryChanged: controller.setTopUsersCategory,
        isLoading: controller.isTopUsersLoading.value,
      );
    });
  }
}
