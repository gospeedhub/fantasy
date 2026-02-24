import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/theme.dart';
import '../utils/responsive.dart';
import '../controllers/home_controller.dart';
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
  final PreferredSizeWidget? bottom;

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
    this.bottom,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(60 + 4.0 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);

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
        AppBar(
          elevation: 3,
          shadowColor: Colors.black.withOpacity(0.5),
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: isHome
              ? Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: buildLogo(context, iconOnly: false),
                )
              : (Responsive.isMobile(context) &&
                    Navigator.of(context).canPop() &&
                    !showLeading)
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 8.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showLeading && Navigator.of(context).canPop())
                        Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      if (!Responsive.isMobile(context) ||
                          !Navigator.of(context).canPop())
                        buildLogo(
                          context,
                          iconOnly: isMobile && Navigator.of(context).canPop(),
                        ),
                    ],
                  ),
                ),
          leadingWidth: isHome
              ? (Responsive.isMobile(context)
                    ? 140
                    : 180) // Increase mobile home width for logo text
              : (Responsive.isMobile(context)
                    ? (Navigator.of(context).canPop()
                          ? (showLeading
                                ? 72
                                : 0) // Increased to 72 to prevent overflow (8+48+6 = 62 > 56)
                          : 56)
                    : (Navigator.of(context).canPop() ? 220 : 180)),
          title: isHome
              ? (showStats &&
                        !Responsive.isMobile(context) &&
                        homeController != null
                    ? _buildCenterStats(context, homeController)
                    : null)
              : (title != null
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
                            color: Colors.white,
                          ),
                        ),
                      )
                    : null),
          actions: [
            if (actions != null) ...actions!,
            if (showProfile && authService != null)
              buildRightActions(context, authService),
            const SizedBox(width: 24),
          ],
          bottom: bottom,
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
      onTap: isHome ? null : () => Get.offAllNamed('/home'),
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
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'GoSpeed',
                  style: GoogleFonts.bebasNeue(
                    fontSize: isTablet ? 18 : 22,
                    fontWeight: FontWeight.bold,
                    color: const Color.fromARGB(255, 77, 218, 25),
                    height: 1.0,
                  ),
                ),
                Text(
                  'Hub',
                  style: GoogleFonts.bebasNeue(
                    fontSize: isTablet ? 14 : 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentColor,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCenterStats(BuildContext context, HomeController controller) {
    return Obx(() {
      final isLoading = controller.isPointsLoading.value;
      if (isLoading) {
        return Shimmer.fromColors(
          baseColor: Colors.white.withOpacity(0.4),
          highlightColor: Colors.white.withOpacity(0.8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildShimmerStatItem(),
              _buildDivider(context),
              _buildShimmerStatItem(),
              _buildDivider(context),
              _buildShimmerStatItem(),
            ],
          ),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildStatItem(
            context,
            controller.cachedCurrentWeek.value,
            'GW status',
            Icons.calendar_today,
          ),
          _buildDivider(context),
          _buildStatItem(
            context,
            controller.cachedUserPoints.value,
            'Points',
            Icons.stars,
          ),
          _buildDivider(context),
          _buildStatItem(
            context,
            controller.cachedUserRank.value,
            'Rank',
            Icons.leaderboard,
          ),
        ],
      );
    });
  }

  Widget _buildShimmerStatItem() {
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 30,
            height: 10,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String value,
    String label,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppTheme.accentColor),
              const SizedBox(width: 4),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: Colors.white,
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
      color: Colors.white.withOpacity(0.15),
    );
  }

  Widget buildRightActions(BuildContext context, AuthService authService) {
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
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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
          return PopupMenuButton<String>(
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (value) async {
              if (value == 'logout') {
                _showLogoutDialog(context, authService);
              } else if (value == 'profile') {
                if (useProfileAsBack) {
                  Get.back();
                } else {
                  Get.toNamed('/profile');
                }
              } else if (value == 'settings') {
                final isFromProfile =
                    Get.currentRoute == '/profile' || isProfile;
                Get.toNamed(
                  '/settings',
                  arguments: {'fromProfile': isFromProfile},
                );
              } else if (value == 'admin') {
                final url = Uri.parse(NetworkConfig.adminPanelUrl);
                if (await canLaunchUrl(url)) {
                  await launchUrl(url, webOnlyWindowName: '_self');
                }
              }
            },
            child: Stack(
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
                              (userInfo) => userInfo.providerId == 'google.com',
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
                          style: const TextStyle(
                            color: Colors.white,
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
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      size: 12,
                      color: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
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
