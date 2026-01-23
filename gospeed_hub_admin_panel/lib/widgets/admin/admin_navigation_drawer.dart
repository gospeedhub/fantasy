import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/admin_auth_service.dart';

/// Responsive admin navigation drawer
/// Adapts to mobile (bottom nav), tablet (drawer), and desktop (sidebar)
class AdminNavigationDrawer extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  const AdminNavigationDrawer({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (Responsive.isMobile(context)) {
      return _buildBottomNavigation(context);
    } else {
      return _buildDrawer(context);
    }
  }

  /// Build bottom navigation for mobile
  Widget _buildBottomNavigation(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: selectedIndex,
      onTap: onItemSelected,
      type: BottomNavigationBarType.fixed,
      selectedItemColor: AppTheme.accentColor,
      unselectedItemColor: Colors.grey,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.dashboard),
          label: 'Dashboard',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.people),
          label: 'Users',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.emoji_events),
          label: 'Awards',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.leaderboard),
          label: 'Leaderboards',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.more_horiz),
          label: 'More',
        ),
      ],
    );
  }

  /// Build drawer for tablet and desktop
  Widget _buildDrawer(BuildContext context) {
    AdminAuthService? authService;
    try {
      authService = Get.find<AdminAuthService>();
    } catch (e) {
      // If not found, try to get it from initialization
      try {
        authService = Get.put(AdminAuthService(), permanent: true);
      } catch (_) {
        // If still fails, return empty drawer
        return const Drawer(child: SizedBox.shrink());
      }
    }
    
    final admin = authService?.currentAdmin.value;

    return Drawer(
      width: Responsive.sidebarWidth(context),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.accentColor,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  backgroundImage: admin?.photoURL != null
                      ? NetworkImage(admin!.photoURL!)
                      : null,
                  child: admin?.photoURL == null
                      ? const Icon(Icons.person, color: AppTheme.accentColor)
                      : null,
                ),
                const SizedBox(height: 12),
                Text(
                  admin?.displayName ?? 'Admin',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  admin?.email ?? '',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          // Navigation items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildNavItem(
                  context,
                  icon: Icons.dashboard,
                  title: 'Dashboard',
                  index: 0,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.people,
                  title: 'Users',
                  index: 1,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.emoji_events,
                  title: 'Awards',
                  index: 2,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.leaderboard,
                  title: 'Leaderboards',
                  index: 3,
                ),
                // _buildNavItem(
                //   context,
                //   icon: Icons.storage,
                //   title: 'Data & Endpoints',
                //   index: 4,
                // ),
                _buildNavItem(
                  context,
                  icon: Icons.api,
                  title: 'API Usage',
                  index: 5,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.schedule,
                  title: 'Cron Jobs',
                  index: 6,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.analytics,
                  title: 'Analytics',
                  index: 7,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.monitor,
                  title: 'Server Metrics',
                  index: 8,
                ),
                _buildNavItem(
                  context,
                  icon: Icons.description,
                  title: 'Usage Logs',
                  index: 9,
                ),
                const Divider(),
                _buildNavItem(
                  context,
                  icon: Icons.logout,
                  title: 'Logout',
                  index: 10,
                  isLogout: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int index,
    bool isLogout = false,
  }) {
    final isSelected = selectedIndex == index;
    final color = isLogout
        ? Colors.red
        : (isSelected ? AppTheme.accentColor : Colors.grey[700]);

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: TextStyle(
          color: color,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: isSelected,
      onTap: () => onItemSelected(index),
    );
  }
}

