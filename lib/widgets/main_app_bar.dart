import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/theme.dart';
import '../utils/responsive.dart';
import '../controllers/home_controller.dart';
import '../controllers/settings_controller.dart';
import '../services/auth_service.dart';
import '../utils/network_config.dart';
import 'package:url_launcher/url_launcher.dart';

class MainAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final List<Widget>? actions;
  final bool showLogo;
  final bool showSearch;
  final bool showStats;
  final bool showProfile;
  final bool isHome;
  final bool isProfile;
  final bool showLeading;
  final bool hideProfileOption;
  final bool hideSettingsOption;
  final bool useProfileAsBack;
  final bool showBackWhenNoStack;
  final String? fallbackBackRoute;
  final PreferredSizeWidget? bottom;
  final Widget? titleWidget;
  final Future<bool> Function()? onWillNavigate;

  const MainAppBar({
    super.key,
    this.title,
    this.actions,
    this.showLogo = true,
    this.showSearch = true,
    this.showStats = true,
    this.showProfile = true,
    this.isHome = false,
    this.isProfile = false,
    this.showLeading = true,
    this.hideProfileOption = false,
    this.hideSettingsOption = false,
    this.useProfileAsBack = false,
    this.showBackWhenNoStack = false,
    this.fallbackBackRoute,
    this.bottom,
    this.titleWidget,
    this.onWillNavigate,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(60 + 12.0 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);
    final bool canPop = Navigator.of(context).canPop();
    final bool canUseFallbackBack =
        showBackWhenNoStack &&
        fallbackBackRoute != null &&
        fallbackBackRoute!.isNotEmpty;
    final bool canShowBackButton =
        showLeading && (canPop || canUseFallbackBack);

    // Use safe lookup for controllers
    final homeController = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : null;
    final authService = Get.isRegistered<AuthService>()
        ? Get.find<AuthService>()
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface.withOpacity(0.92),
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).dividerColor.withOpacity(0.15),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: AppBar(
                elevation: 0,
                shadowColor: Colors.transparent,
                backgroundColor: Colors.transparent,
                iconTheme: IconThemeData(
                  color: AppTheme.getOnSurfaceColor(context),
                ),
                centerTitle: true,
                automaticallyImplyLeading: false,
                leading: isHome
                    ? Padding(
                        padding: const EdgeInsets.only(left: 24.0),
                        child: buildLogo(context, iconOnly: false),
                      )
                    : (Responsive.isMobile(context) && canPop && !showLeading)
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(left: 20.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (canShowBackButton)
                              Padding(
                                padding: const EdgeInsets.only(right: 6.0),
                                child: IconButton(
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: () async {
                                    if (onWillNavigate != null) {
                                      final canNav = await onWillNavigate!();
                                      if (!canNav) return;
                                    }
                                    if (Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                      return;
                                    }
                                    if (canUseFallbackBack) {
                                      Get.offAllNamed(fallbackBackRoute!);
                                    }
                                  },
                                ),
                              ),
                            if (!Responsive.isMobile(context) || !canPop)
                              buildLogo(context, iconOnly: isMobile && canPop),
                          ],
                        ),
                      ),
                leadingWidth: isHome
                    ? (Responsive.isMobile(context)
                          ? 220
                          : 280) // Increased from 260
                    : (Responsive.isMobile(context)
                          ? (canPop || canShowBackButton
                                ? (showLeading ? 100 : 0)
                                : 80)
                          : (canPop || canShowBackButton
                                ? 350 // Increased from 300 to prevent text overflow
                                : 280)), // Increased from 240
                title: isHome
                    ? (showStats &&
                              !Responsive.isMobile(context) &&
                              homeController != null
                          ? _buildCenterStats(context, homeController)
                          : null)
                    : (titleWidget ??
                          (title != null
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    title!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 18,
                                        tablet: 20,
                                        desktop: 22,
                                      ),
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.getOnSurfaceColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                )
                              : null)),
                actions: [
                  if (actions != null) ...actions!,
                  if (showProfile && authService != null)
                    buildRightActions(context, authService),
                  const SizedBox(width: 32),
                ],
                bottom: bottom,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4.0),
      ],
    );
  }

  Widget buildLogo(BuildContext context, {bool iconOnly = false}) {
    final bool isTablet = Responsive.isTablet(context);
    final bool isMobile = Responsive.isMobile(context);
    // Show text if not explicitly iconOnly and not on mobile (except if it's home)
    final bool showText = !iconOnly && (!isMobile || isHome);

    return InkWell(
      onTap: isHome ? null : () async {
        if (onWillNavigate != null) {
          final canNav = await onWillNavigate!();
          if (!canNav) return;
        }
        Get.offAllNamed('/home');
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: isMobile ? 32 : (isTablet ? 38 : 42),
            height: isMobile ? 32 : (isTablet ? 38 : 42),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'lib/assets/applogo/icon.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          if (showText) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'GoSpeed Hub',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: isTablet ? 18 : 20,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCenterStats(BuildContext context, HomeController controller) {
    return Obx(() {
      // Direct Reactive Path: Use controller.currentGameweek.value to ensure instant UI updates
      final gw = controller.currentGameweek.value;
      final week = gw > 0 ? 'Week $gw' : '';
      final weekNumber = week.split(' ').last;

      final points = controller.cachedUserPoints.value;
      final rank = controller.cachedUserRank.value;

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Week
          week.isEmpty
              ? Shimmer.fromColors(
                  baseColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.1),
                  highlightColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.3),
                  child: _buildShimmerStatItem(context),
                )
              : _buildStatItem(context, weekNumber, 'Week'),
          _buildDivider(context),

          // Points
          points == '--'
              ? Shimmer.fromColors(
                  baseColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.1),
                  highlightColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.3),
                  child: _buildShimmerStatItem(context),
                )
              : _buildStatItem(context, points, 'Total Points'),
          _buildDivider(context),

          // Rank
          rank == '--'
              ? Shimmer.fromColors(
                  baseColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.1),
                  highlightColor: AppTheme.getOnSurfaceColor(
                    context,
                  ).withOpacity(0.3),
                  child: _buildShimmerStatItem(context),
                )
              : _buildStatItem(context, rank, 'Weekly Rank'),
        ],
      );
    });
  }

  Widget _buildShimmerStatItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Ensure min size for AppBar
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 14,
            decoration: BoxDecoration(
              color: AppTheme.getOnSurfaceColor(context).withOpacity(0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 30,
            height: 10,
            decoration: BoxDecoration(
              color: AppTheme.getOnSurfaceColor(context).withOpacity(0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, String value, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 4),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.getOnSurfaceColor(context),
                ),
              ),
            ],
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: AppTheme.getOnSurfaceColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Container(
      height: 24,
      width: 1,
      color: AppTheme.getOnSurfaceColor(context).withOpacity(0.15),
    );
  }

  Widget buildRightActions(BuildContext context, AuthService authService) {
    final settingsController = Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Welcome Text
        if (!Responsive.isMobile(context) && isHome)
          Obx(() {
            final user = authService.currentUser;
            final name = user?.displayName ?? 'User';
            return Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Welcome to GoSpeedHub,',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.getOnSurfaceVariantColor(context),
                    ),
                  ),
                  Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.getOnSurfaceColor(context),
                    ),
                  ),
                ],
              ),
            );
          }),

        const SizedBox(width: 4),

        // Profile Menu
        Obx(() {
          final user = authService.currentUser;
          final bool isDark = settingsController?.currentTheme == 'dark';
          return PopupMenuButton<String>(
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) async {
              if (value == 'logout') {
                _showLogoutDialog(context, authService);
              } else if (value == 'profile') {
                if (onWillNavigate != null) {
                  final canNav = await onWillNavigate!();
                  if (!canNav) return;
                }
                if (useProfileAsBack) {
                  Get.back();
                } else {
                  Get.toNamed('/profile');
                }
              } else if (value == 'settings') {
                if (onWillNavigate != null) {
                  final canNav = await onWillNavigate!();
                  if (!canNav) return;
                }
                final isFromProfile =
                    Get.currentRoute == '/profile' || isProfile;
                Get.toNamed(
                  '/settings',
                  arguments: {'fromProfile': isFromProfile},
                );
              } else if (value == 'admin') {
                authService.switchToAdminPanel();
              } else if (value == 'toggle_theme' &&
                  settingsController != null) {
                final bool isDark = settingsController.currentTheme == 'dark';
                await settingsController.setThemeMode(
                  isDark ? 'light' : 'dark',
                );
              }
            },
            child: Obx(() {
              if (authService.isSwitchingToAdmin.value) {
                return SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppTheme.accentColor,
                    ),
                  ),
                );
              }
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppTheme.accentColor,
                    backgroundImage: user?.photoURL != null
                        ? NetworkImage(user!.photoURL!)
                        : null,
                    child: user?.photoURL == null
                        ? Text(
                            () {
                              if (user == null) return 'U';
                              final isGoogle = user.providerData.any(
                                (userInfo) =>
                                    userInfo.providerId == 'google.com',
                              );
                              if (isGoogle &&
                                  user.email != null &&
                                  user.email!.isNotEmpty) {
                                return user.email![0].toUpperCase();
                              } else if (user.displayName != null &&
                                  user.displayName!.isNotEmpty) {
                                return user.displayName![0].toUpperCase();
                              }
                              return 'U';
                            }(),
                            style: TextStyle(
                              color: AppTheme.getOnSurfaceColor(context),
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          )
                        : null,
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        color: AppTheme.getOnSurfaceColor(context),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        size: 10,
                        color: Theme.of(context).colorScheme.surface,
                      ),
                    ),
                  ),
                ],
              );
            }),
            itemBuilder: (context) => [
              if (!hideProfileOption)
                PopupMenuItem(
                  value: 'profile',
                  child: _buildPopupItem(
                    context,
                    Icons.person_outline,
                    'My Profile',
                  ),
                ),
              if (authService.isAdmin.value)
                PopupMenuItem(
                  value: 'admin',
                  child: _buildPopupItem(
                    context,
                    Icons.admin_panel_settings_outlined,
                    'Admin Panel',
                  ),
                ),
              if (!hideSettingsOption)
                PopupMenuItem(
                  value: 'settings',
                  child: _buildPopupItem(
                    context,
                    Icons.settings_outlined,
                    'Settings',
                  ),
                ),
              if (settingsController != null)
                PopupMenuItem(
                  value: 'toggle_theme',
                  child: _buildPopupItem(
                    context,
                    isDark ? Icons.light_mode : Icons.dark_mode,
                    isDark ? 'Light Mode' : 'Dark Mode',
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'logout',
                child: _buildPopupItem(
                  context,
                  Icons.logout,
                  'Logout',
                  color: Colors.redAccent,
                ),
              ),
              if (kIsWeb) const PopupMenuDivider(),
              if (kIsWeb)
                PopupMenuItem(
                  enabled: false,
                  value: 'legal',
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          launchUrl(
                            Uri.parse('https://gospeedhub.com/privacy/'),
                            mode: LaunchMode.inAppBrowserView,
                            webOnlyWindowName: '_blank',
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_new,
                                size: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Privacy Policy',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          launchUrl(
                            Uri.parse(
                              'https://gospeedhub.com/terms-of-service/',
                            ),
                            mode: LaunchMode.inAppBrowserView,
                            webOnlyWindowName: '_blank',
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.open_in_new,
                                size: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Terms of Service',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildPopupItem(
    BuildContext context,
    IconData icon,
    String label, {
    Color? color,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: color ?? (isDark ? Colors.white70 : Colors.black87),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            color: color ?? (isDark ? Colors.white : Colors.black87),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              authService.signOut();
            },
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }
}
