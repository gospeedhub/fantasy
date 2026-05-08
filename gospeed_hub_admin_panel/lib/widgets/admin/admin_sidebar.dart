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
          // Header - Logo Section
          GestureDetector(
            onTap: () => onItemSelected(0),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding: EdgeInsets.all(isExpanded ? 20 : 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
                ),
                child: Row(
                  mainAxisAlignment: isExpanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    ClipOval(
                      child: Image.asset(
                        'lib/assets/applogo/icon.png',
                        height: isExpanded ? 36 : 30,
                        width: isExpanded ? 36 : 30,
                        fit: BoxFit.cover,
                      ),
                    ),
                    if (isExpanded) ...[
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'GoSpeed Hub Admin',
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Toggle button
          if (!Responsive.isMobile(context))
            InkWell(
              onTap: onToggle,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                color: Colors.grey[50],
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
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
          GestureDetector(
            onTap: () {
              onItemSelected(0);
              Navigator.of(context).pop();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: const BoxDecoration(color: AppTheme.accentColor),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'lib/assets/applogo/icon.png',
                        height: 40,
                        width: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'gospeedhub admin panel',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                      maxLines: 2,
                    ),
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
    if (auth.hasPermission('manage_data') ||
        auth.currentAdmin.value?.role == 'super_admin') {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.storage,
          title: 'Data Management',
          index: 4,
        ),
      );
    }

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
          icon: Icons.health_and_safety_rounded,
          title: 'Platform Health',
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

    // FIFA 2026 Bracket
    if (auth.hasPermission('view_users')) {
      navItems.add(
        _buildNavItem(
          context,
          icon: Icons.account_tree_outlined,
          title: 'FIFA World Cup 2026',
          index: 12,
        ),
      );
    }

    navItems.add(
      _buildNavItem(
        context,
        icon: Icons.person_outline,
        title: 'Profile',
        index: 13,
      ),
    );
    // Switch to Main App
    navItems.add(Divider(height: Responsive.isMobile(context) ? 1 : 16));
    navItems.add(
      Obx(
        () => _SidebarItem(
          icon: Icons.exit_to_app,
          title: auth.isSwitchingToMainApp.value
              ? 'Switching...'
              : 'Switch to User Portal',
          index: -2,
          selectedIndex: selectedIndex,
          isExpanded: isExpanded,
          isLogout: false,
          isLoading: auth.isSwitchingToMainApp.value,
          customColor: const Color(0xFF5B8DEF), // Unique brand blue
          onTap: auth.isSwitchingToMainApp.value
              ? null
              : () => auth.switchToMainApp(),
        ),
      ),
    );

    navItems.add(Divider(height: Responsive.isMobile(context) ? 1 : 32));
    navItems.add(
      Obx(
        () => _buildNavItem(
          context,
          icon: Icons.logout,
          title: auth.isLoggingOut.value ? 'Logging out...' : 'Logout',
          index: 14,
          isLogout: true,
          isLoading: auth.isLoggingOut.value,
        ),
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
    bool isLoading = false,
  }) {
    return _SidebarItem(
      icon: icon,
      title: title,
      index: index,
      selectedIndex: selectedIndex,
      isExpanded: isExpanded,
      isLogout: isLogout,
      isLoading: isLoading,
      onTap: isLoading ? null : () => onItemSelected(index),
    );
  }

  String _getInitials(String? name) {
    if (name == null || name.isEmpty) return 'A';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String title;
  final int index;
  final int selectedIndex;
  final bool isExpanded;
  final bool isLogout;
  final bool isLoading;
  final Color? customColor;
  final VoidCallback? onTap;

  const _SidebarItem({
    required this.icon,
    required this.title,
    required this.index,
    required this.selectedIndex,
    required this.isExpanded,
    required this.isLogout,
    required this.isLoading,
    this.customColor,
    this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.selectedIndex == widget.index;
    final color = widget.isLogout
        ? Colors.red
        : (widget.customColor ??
              (isSelected ? AppTheme.accentColor : Colors.grey.shade700));

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? 12 : 8,
            vertical: 4,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: widget.isExpanded ? 12 : 8,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.accentColor.withOpacity(0.1)
                : (_isHovered ? color.withOpacity(0.15) : Colors.transparent),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: widget.isLoading
                    ? CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      )
                    : Icon(widget.icon, color: color, size: 24),
              ),
              if (widget.isExpanded || Responsive.isMobile(context)) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      color: color,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                      fontSize: 15,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
