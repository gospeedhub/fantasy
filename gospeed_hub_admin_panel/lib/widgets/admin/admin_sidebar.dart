import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../utils/responsive.dart';
import '../../../theme/theme.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../services/admin/admin_auth_service.dart';

/// Admin sidebar with collapsible functionality
/// Always visible on desktop, can be collapsed/expanded
class AdminSidebar extends StatelessWidget {
  final int selectedIndex;
  final bool isExpanded;
  final Function(int) onItemSelected;
  final VoidCallback onToggle;

  const AdminSidebar({
    super.key,
    required this.selectedIndex,
    required this.isExpanded,
    required this.onItemSelected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    if (isMobile) {
      return _buildMobileDrawer(context);
    }

    return _buildDesktopSidebar(context);
  }

  Widget _buildDesktopSidebar(BuildContext context) {
    AdminAuthService? authService;
    try {
      authService = Get.find<AdminAuthService>();
    } catch (e) {
      try {
        authService = Get.put(AdminAuthService(), permanent: true);
      } catch (_) {
        return const SizedBox.shrink();
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Column(
        children: [
          // Header - Professional user section
          Obx(() {
            final admin = authService?.currentAdmin.value;
            return Container(
              padding: EdgeInsets.all(isExpanded ? 20 : 16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
              ),
              child: isExpanded
                  ? Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.grey[100],
                          backgroundImage: admin?.photoURL != null
                              ? NetworkImage(admin!.photoURL!)
                              : null,
                          child: admin?.photoURL == null
                              ? Icon(
                                  Icons.person,
                                  color: AppTheme.accentColor,
                                  size: 20,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            admin?.displayName ?? 'Admin',
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey[100],
                        backgroundImage: admin?.photoURL != null
                            ? NetworkImage(admin!.photoURL!)
                            : null,
                        child: admin?.photoURL == null
                            ? Icon(
                                Icons.person,
                                color: AppTheme.accentColor,
                                size: 20,
                              )
                            : null,
                      ),
                    ),
            );
          }),
          // Toggle button
          if (!Responsive.isMobile(context))
            InkWell(
              onTap: onToggle,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                color: Colors.grey[50],
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isExpanded ? Icons.chevron_left : Icons.chevron_right,
                      color: Colors.grey[600],
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          // Navigation items
          Expanded(
            child: Obx(() {
              final auth = authService;
              if (auth == null) return const SizedBox.shrink();

              return ListView(
                padding: EdgeInsets.zero,
                children: _buildNavItemsList(context, auth),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDrawer(BuildContext context) {
    AdminAuthService? authService;
    try {
      authService = Get.find<AdminAuthService>();
    } catch (e) {
      try {
        authService = Get.put(AdminAuthService(), permanent: true);
      } catch (_) {
        return const Drawer(child: SizedBox.shrink());
      }
    }

    return Drawer(
      width: 280,
      child: Column(
        children: [
          // Header
          Obx(() {
            final admin = authService?.currentAdmin.value;
            return Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: AppTheme.accentColor),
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
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            );
          }),
          // Navigation items
          Expanded(
            child: Obx(() {
              final auth = authService;
              if (auth == null) return const SizedBox.shrink();

              return ListView(
                padding: EdgeInsets.zero,
                children: _buildNavItemsList(context, auth),
              );
            }),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildNavItemsList(BuildContext context, AdminAuthService auth) {
    final navItems = <Widget>[];

    // Dashboard - always visible
    navItems.add(
      _buildNavItem(
        context,
        icon: Icons.dashboard,
        title: 'Dashboard',
        index: 0,
      ),
    );

    // Users - requires view_users permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(context, icon: Icons.people, title: 'Users', index: 1),
      );
    }

    // Awards - requires view_awards permission
    if (auth.hasPermission('view_awards') ||
        auth.hasPermission('manage_awards')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.emoji_events,
          title: 'Awards',
          index: 2,
        ),
      );
    }

    // Leaderboards - requires view_users permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.leaderboard,
          title: 'Leaderboards',
          index: 3,
        ),
      );
    }

    // Data Management - requires manage_data permission
    // if (auth.hasPermission('manage_data') ||
    //     auth.currentAdmin.value?.role == 'super_admin') {
    //   navItems.add(
    //     _buildNavItem(
    //       context,
    //       icon: Icons.storage,
    //       title: 'Data Management',
    //       index: 4,
    //     ),
    //   );
    // }

    // API Usage - requires view_analytics permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(context, icon: Icons.api, title: 'API Usage', index: 5),
      );
    }

    // Cron Jobs - requires view_analytics permission
    if (auth.hasPermission('view_analytics')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.schedule,
          title: 'Cron Jobs',
          index: 6,
        ),
      );
    }

    // Analytics - requires view_analytics permission
    if (auth.hasPermission('view_analytics')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.analytics,
          title: 'Analytics',
          index: 7,
        ),
      );
    }

    // Server Metrics - requires view_analytics permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.monitor,
          title: 'Server Metrics',
          index: 8,
        ),
      );
    }

    // Usage Logs - requires view_logs permission
    if (auth.hasPermission('view_logs')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.description,
          title: 'Usage Logs',
          index: 9,
        ),
      );
    }

    // Videos - requires view_users permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.video_library,
          title: 'Videos',
          index: 10,
        ),
      );
    }

    // Predictions - requires view_users permission
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.online_prediction,
          title: 'Predictions',
          index: 11,
        ),
      );
    }

    navItems.add(
      _buildNavItem(
        context,
        icon: Icons.person_outline,
        title: 'Profile',
        index: 12,
      ),
    );
    // Switch to Main App
    navItems.add(Divider(height: Responsive.isMobile(context) ? 1 : 16));
    navItems.add(
      ListTile(
        leading: const Icon(
          Icons.exit_to_app,
          color: Color(0xFF5B8DEF),
          size: 24,
        ),
        title: isExpanded || Responsive.isMobile(context)
            ? const Text(
                'Open Main App',
                style: TextStyle(
                  color: Color(0xFF5B8DEF),
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              )
            : null,
        onTap: () async {
          const mainAppUrl = String.fromEnvironment(
            'MAIN_APP_URL',
            defaultValue: 'https://gospeedhub.com',
          );
          final url = Uri.parse(mainAppUrl);
          if (await canLaunchUrl(url)) {
            await launchUrl(url, webOnlyWindowName: '_self');
          } else {
            debugPrint('Could not launch $url');
          }
        },
        dense: !isExpanded && !Responsive.isMobile(context),
      ),
    );

    navItems.add(Divider(height: Responsive.isMobile(context) ? 1 : 32));
    navItems.add(
      _buildNavItem(
        context,
        icon: Icons.logout,
        title: 'Logout',
        index: 13,
        isLogout: true,
      ),
    );

    return navItems;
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
      leading: Icon(icon, color: color, size: 24),
      title: isExpanded || Responsive.isMobile(context)
          ? Text(
              title,
              style: TextStyle(
                color: color,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                fontSize: 15,
              ),
            )
          : null,
      selected: isSelected,
      selectedTileColor: AppTheme.accentColor.withOpacity(0.1),
      onTap: () => onItemSelected(index),
      dense: !isExpanded && !Responsive.isMobile(context),
    );
  }
}
