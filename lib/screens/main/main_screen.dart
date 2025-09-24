import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../controllers/home_controller.dart';
import '../home/home_screen.dart';
import '../fantasy_team/team_management_screen.dart';
import '../referral/referral_stats_screen.dart';
import '../profile/profile_screen.dart';

class MainScreen extends StatefulWidget {
  final int initialIndex;

  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _currentIndex);
    
    // Trigger immediate data refresh when user lands on main screen (after login)
    _triggerImmediateDataRefresh();
  }

  /// Trigger immediate data refresh for faster display of points, rank, and week
  Future<void> _triggerImmediateDataRefresh() async {
    try {
      print('[INFO] MainScreen: Starting optimized immediate data refresh...');
      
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
            print('[SUCCESS] MainScreen: Immediate data refresh completed on retry');
          }
        });
      }
    } catch (e) {
      print('[ERROR] MainScreen: Failed to trigger immediate data refresh: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onBottomNavTap(int index) {
    if (index == _currentIndex) return;

    setState(() {
      _currentIndex = index;
    });

    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        children: const [
          HomeScreenContent(),
          TeamManagementScreenContent(),
          ReferralStatsScreenContent(),
          ProfileScreenContent(),
        ],
      ),
      bottomNavigationBar: MainBottomNav(
        currentIndex: _currentIndex,
        onTap: _onBottomNavTap,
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
  const ProfileScreenContent({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProfileScreen();
  }
}
