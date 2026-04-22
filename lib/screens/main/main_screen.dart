import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../utils/responsive.dart';
import '../../theme/theme.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/profile_controller.dart';
import '../home/home_screen.dart';
import '../fantasy_team/team_management_screen.dart';
import '../referral/referral_stats_screen.dart';
import '../profile/profile_screen.dart';
import '../../widgets/main_app_bar.dart';
import '../../services/auth_service.dart';
import '../../routes/app_router.dart';
import '../../services/app_launch_service.dart';


class MainScreen extends StatefulWidget {
  final int initialIndex;

  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex;
  late PageController _pageController;
  int? _hoveredIndex; // For sidebar hover effect

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);

    // Ensure system UI mode is properly set when screen loads
    // This fixes overflow issues after returning from fullscreen screens like ad videos
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    });

    // Trigger immediate data refresh when user lands on main screen (after login)
    _triggerImmediateDataRefresh();

    // Mark app as ready for upgrader dialog now that we are on a stable screen
    if (Get.isRegistered<AppLaunchService>()) {
      Get.find<AppLaunchService>().setAppReady();
    }
  }

  /// Calculate responsive sidebar width based on screen size
  double _getResponsiveSidebarWidth(BuildContext context) {
    if (Responsive.isMobile(context)) {
      return 0;
    }

    final screenWidth = MediaQuery.of(context).size.width;

    if (Responsive.isTablet(context)) {
      return 158.0; // Increased by 8px from 150.0
    }

    // Desktop: scale between 160-200px based on available space
    if (screenWidth < 1500) {
      return 160.0;
    } else {
      return 200.0; // Standard Sidebar width
    }
  }

  /// Calculate responsive gap between content and sidebars
  double _getResponsiveGap(BuildContext context) {
    // If not desktop/tablet, no gap needed
    if (!Responsive.isDesktop(context) && !Responsive.isTablet(context)) {
      return 16.0;
    }

    final screenWidth = MediaQuery.of(context).size.width;

    // Desktop: scale gap based on available space
    if (screenWidth < 1500) {
      return 2.0;
    } else if (screenWidth < 1700) {
      return 4.0;
    } else {
      return 6.0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ensure system UI is restored whenever this screen is shown
    // This handles cases where user returns from fullscreen screens
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  /// Trigger immediate data refresh for faster display of points, rank, and week
  Future<void> _triggerImmediateDataRefresh() async {
    try {
      print('[INFO] MainScreen: Starting optimized immediate data refresh...');

      // Pre-load ProfileController data before screen is shown
      _preloadProfileController();

      // Wait minimal time for UI to settle
      await Future.delayed(const Duration(milliseconds: 50));

      // Get HomeController and trigger immediate refresh
      if (Get.isRegistered<HomeController>()) {
        final homeController = Get.find<HomeController>();

        // Trigger immediate refresh (this will load fresh data)
        await homeController.refreshDataOnLogin();

        print('[SUCCESS] MainScreen: Immediate data refresh completed');
      } else {
        print('[WARNING] MainScreen: HomeController not registered yet');

        // Retry after a short delay
        Future.delayed(const Duration(milliseconds: 200), () {
          if (Get.isRegistered<HomeController>()) {
            final homeController = Get.find<HomeController>();
            homeController.refreshDataOnLogin();
            print(
              '[SUCCESS] MainScreen: Immediate data refresh completed on retry',
            );
          }
        });
      }
    } catch (e) {
      print('[ERROR] MainScreen: Failed to trigger immediate data refresh: $e');
    }
  }

  /// Pre-load ProfileController data so it's ready when screen opens
  void _preloadProfileController() {
    try {
      print('[INFO] MainScreen: Pre-loading ProfileController data...');

      // Ensure ProfileController is registered
      if (!Get.isRegistered<ProfileController>()) {
        Get.put(ProfileController(), permanent: true);
        print('[INFO] MainScreen: ProfileController registered');
      }

      // ProfileController.onInit() will be called which loads existing data immediately
      print('[SUCCESS] MainScreen: ProfileController pre-loaded');
    } catch (e) {
      print('[ERROR] MainScreen: Failed to pre-load ProfileController: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onBottomNavTap(int index) {
    if (index == _currentIndex) return;

    String route;
    switch (index) {
      case 0:
        route = AppRoutes.home;
        break;
      case 1:
        route = AppRoutes.teamManagement;
        break;
      case 2:
        route = AppRoutes.referralStats;
        break;
      case 3:
        route = AppRoutes.profile;
        break;
      default:
        route = AppRoutes.home;
    }

    // Use Get.offNamed to update the URL without adding to the history stack if switching between main tabs
    // This provides a cleaner "tabs" experience in the browser
    Get.offNamed(route);
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  String? _getTabTitle(int index) {
    switch (index) {
      case 0:
        return null; // Home uses stats
      case 1:
        return 'Team Management';
      case 2:
        return 'Referral Stats';
      case 3:
        return 'My Profile';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Mobile & Tablet Portrait: Use Bottom Navigation ("Snap" Strategy)
    final bool isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    if (Responsive.isMobile(context) ||
        (Responsive.isTablet(context) && isPortrait)) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: MainAppBar(
          isHome: _currentIndex == 0,
          title: _getTabTitle(_currentIndex),
          showLeading: false, // Fix: Never show back button on main tabs
          hideProfileOption: _currentIndex == 3,
          isProfile: _currentIndex == 3, // Mark as profile for nav logic
        ),
        body: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                children: const [
                  HomeScreenContent(),
                  TeamManagementScreenContent(),
                  ReferralStatsScreenContent(),
                  ProfileScreenContent(),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: MainBottomNav(
          currentIndex: _currentIndex,
          onTap: _onBottomNavTap,
        ),
      );
    }

    // Desktop: Full screen with floating sidebar overlay
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        isHome: _currentIndex == 0,
        title: _getTabTitle(_currentIndex),
        showLeading: false, // Fix: Never show back button on main tabs
        hideProfileOption: _currentIndex == 3,
        isProfile: _currentIndex == 3, // Mark as profile for nav logic
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                // Main content area
                PageView(
                  controller: _pageController,
                  onPageChanged: _onPageChanged,
                  physics: const NeverScrollableScrollPhysics(),
                  children: const [
                    HomeScreenContent(),
                    TeamManagementScreenContent(),
                    ReferralStatsScreenContent(),
                    ProfileScreenContent(),
                  ],
                ),

                // Floating left sidebar navigation
                if (Responsive.isDesktop(context) ||
                    (Responsive.isTablet(context) && !isPortrait))
                  Positioned(
                    right:
                        (MediaQuery.of(context).size.width * 0.5) +
                        (Responsive.maxContentWidth(context) * 0.5) +
                        _getResponsiveGap(context),
                    top: 50, // Adjusted for 60px header + 2px gap + offset
                    child: _buildFloatingNavSidebar(context),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Floating sidebar with icon + text, transparent background
  Widget _buildFloatingNavSidebar(BuildContext context) {
    final sidebarWidth = _getResponsiveSidebarWidth(context);

    return Container(
      width: sidebarWidth,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildNavItem(context, 0, 'lib/assets/svgs/home.svg', 'Home'),
          const SizedBox(height: 6),
          _buildNavItem(context, 1, 'lib/assets/svgs/teambuild.svg', 'My Team'),
          const SizedBox(height: 6),
          _buildNavItem(
            context,
            2,
            'lib/assets/svgs/referrals.svg',
            'Referrals',
          ),
          const SizedBox(height: 6),
          _buildNavItem(context, 3, 'lib/assets/svgs/profile.svg', 'Profile'),

          // Switch to Admin Panel (Only for Admins)
          GetX<AuthService>(
            builder: (authService) {
              if (authService.isAdmin.value) {
                return Padding(
                  padding: const EdgeInsets.only(
                    top: 6,
                  ), // Reverted to original compact padding
                  child: InkWell(
                    onTap: () => authService.switchToAdminPanel(),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.accentColor.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          authService.isSwitchingToAdmin.value
                              ? SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppTheme.accentColor,
                                    ),
                                  ),
                                )
                              : Icon(
                                  Icons.admin_panel_settings_outlined,
                                  size: 22,
                                  color: AppTheme.accentColor,
                                ),
                          const SizedBox(width: 8), // Reduced from 14
                          Text(
                            authService.isSwitchingToAdmin.value
                                ? 'Switching...'
                                : 'Admin Panel',
                            style: TextStyle(
                              fontSize: 11.5, // Reduced from 13
                              fontWeight: FontWeight.w600,
                              color: AppTheme.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    int index,
    String asset,
    String label,
  ) {
    final isSelected = _currentIndex == index;
    final isHovered = _hoveredIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final color = isSelected
        ? Theme.of(context).colorScheme.primary
        : (isHovered
              ? Theme.of(context).colorScheme.primary.withOpacity(0.8)
              : Theme.of(context).colorScheme.onSurfaceVariant);

    return InkWell(
      onTap: () => _onBottomNavTap(index),
      onHover: (hovering) {
        setState(() {
          _hoveredIndex = hovering ? index : null;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: !isSelected && isHovered
              ? (isDark
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.15)
                    : Theme.of(context).colorScheme.primary.withOpacity(0.08))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            SvgPicture.asset(
              asset,
              width: 22,
              height: 22,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Content widgets that extract the body content from existing screens
class HomeScreenContent extends StatelessWidget {
  const HomeScreenContent({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeScreen();
  }
}

class TeamManagementScreenContent extends StatelessWidget {
  const TeamManagementScreenContent({super.key});

  @override
  Widget build(BuildContext context) {
    return const TeamManagementScreen();
  }
}

class ReferralStatsScreenContent extends StatelessWidget {
  const ReferralStatsScreenContent({super.key});

  @override
  Widget build(BuildContext context) {
    return const ReferralStatsScreen();
  }
}

class ProfileScreenContent extends StatelessWidget {
  /// When used in MainScreen (tabs), we don't show the internal AppBar
  /// because MainScreen provides its own global AppBar.
  final bool showAppBar;
  const ProfileScreenContent({super.key, this.showAppBar = false});

  @override
  Widget build(BuildContext context) {
    return ProfileScreen(showAppBar: showAppBar);
  }
}
