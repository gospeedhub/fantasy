import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../services/profile_picture_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import 'package:image_picker/image_picker.dart';
import '../../widgets/referral_widget.dart';

import '../../controllers/profile_controller.dart';
import '../../controllers/unified_points_controller.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../utils/network_config.dart';
import '../../utils/responsive.dart';
import '../../utils/validators.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../widgets/main_app_bar.dart';

class ProfileScreen extends StatefulWidget {
  /// Controls whether to show the internal AppBar.
  /// Set to [false] when this screen is embedded as a tab in [MainScreen]
  /// to avoid duplicate AppBars.
  final bool showAppBar;
  const ProfileScreen({super.key, this.showAppBar = true});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isDataReady = false;

  @override
  void initState() {
    super.initState();
    _ensureDataLoaded();
  }

  /// Ensure ProfileController data is loaded from existing sources before showing screen
  Future<void> _ensureDataLoaded() async {
    try {
      print(
        '[INFO] ProfileScreen: Ensuring data is loaded before showing screen...',
      );

      // Ensure ProfileController is registered and loads existing data immediately
      if (!Get.isRegistered<ProfileController>()) {
        Get.put(ProfileController(), permanent: true);
      }

      final controller = Get.find<ProfileController>();

      // CRITICAL: Wait for WeeklyPerformanceController to load gameweek data first
      // This is required for "Games Played" to have correct value (not zero)
      int gameweekValue = 0;
      try {
        if (!Get.isRegistered<WeeklyPerformanceController>()) {
          Get.put(WeeklyPerformanceController(), permanent: true);
        }

        final weeklyController = Get.find<WeeklyPerformanceController>();
        print(
          '[INFO] ProfileScreen: Waiting for WeeklyPerformanceController to load gameweek...',
        );

        // Load gameweek if not already loaded
        if (weeklyController.currentGameweek.value <= 0) {
          await weeklyController.loadCurrentGameweek();
        }

        // Wait for gameweek to be available (with timeout)
        int retries = 0;
        const maxRetries = 30; // 3 seconds max wait
        while (retries < maxRetries &&
            weeklyController.currentGameweek.value <= 0) {
          await Future.delayed(const Duration(milliseconds: 100));
          retries++;
        }

        gameweekValue = weeklyController.currentGameweek.value;
        if (gameweekValue > 0) {
          // Ensure ProfileController has the gameweek
          controller.currentGameweek.value = gameweekValue;
          // controller.gamesPlayed.value = gameweekValue.clamp(0, 38); // REMOVED: Incorrectly assumes user played all gameweeks
          print(
            '[SUCCESS] ProfileScreen: Gameweek loaded: ${controller.currentGameweek.value}, Games Played: ${controller.gamesPlayed.value}',
          );
        } else {
          print(
            '[WARNING] ProfileScreen: Gameweek still not loaded after waiting',
          );
        }
      } catch (e) {
        print('[ERROR] ProfileScreen: Error loading gameweek: $e');
      }

      // Load points and games played from UnifiedPointsController if available
      if (Get.isRegistered<UnifiedPointsController>()) {
        try {
          final unifiedController = Get.find<UnifiedPointsController>();

          // Wait briefly for unified data to be ready if needed
          if (!unifiedController.isInitialized.value) {
            await Future.delayed(const Duration(milliseconds: 500));
          }

          if (unifiedController.hasUserPoints) {
            final userPoints = unifiedController.currentUserPoints;
            if (userPoints != null) {
              // Points
              if (userPoints.totalPoints > 0 ||
                  controller.totalPoints.value == 0) {
                controller.totalPoints.value = userPoints.totalPoints;
                print(
                  '[INFO] ProfileScreen: Loaded points from Unified: ${userPoints.totalPoints}',
                );
              }

              // Games Played (Count of gameweeks with TEAM PERFORMANCE)
              // We filter out gameweeks where the user only got login/referral bonuses but didn't play.
              final playedCount = userPoints.gameweekBreakdown.values
                  .where((gw) => gw.teamPerformance != 0)
                  .length;

              if (playedCount > 0) {
                controller.gamesPlayed.value = playedCount;
                print(
                  '[INFO] ProfileScreen: Loaded Games Played from Unified (Team Perf != 0): $playedCount',
                );
              } else {
                // Explicitly set to 0 if they haven't played, overriding any default
                controller.gamesPlayed.value = 0;
              }
            }
          }
        } catch (e) {
          print(
            '[DEBUG] ProfileScreen: Could not get data from UnifiedPointsController: $e',
          );
        }
      }

      // Only show screen when games played has valid data (not zero unless it's actually zero)
      // But wait for at least one retry to ensure data was attempted to load
      if (controller.gamesPlayed.value > 0 || gameweekValue > 0) {
        print(
          '[SUCCESS] ProfileScreen: Data ready - Games: ${controller.gamesPlayed.value}, Points: ${controller.totalPoints.value}',
        );
        setState(() {
          _isDataReady = true;
        });
      } else {
        // If still zero, wait a bit more and check again
        await Future.delayed(const Duration(milliseconds: 200));
        // Show screen anyway but log warning
        print('[WARNING] ProfileScreen: Showing screen with default values');
        setState(() {
          _isDataReady = true;
        });
      }
    } catch (e) {
      print('[ERROR] ProfileScreen: Error ensuring data loaded: $e');
      setState(() {
        _isDataReady = true; // Show screen anyway
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final AuthService authService = Get.find<AuthService>();

    // Show loading screen while waiting for data
    if (!_isDataReady) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: widget.showAppBar
            ? const MainAppBar(
                title: 'My Profile',
                showLeading: true,
                hideProfileOption: true,
                isProfile: true, // Explicitly mark as profile screen
              )
            : null,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: widget.showAppBar
          ? const MainAppBar(
              title: 'My Profile',
              showLeading: true,
              hideProfileOption: true,
              isProfile: true, // Explicitly mark as profile screen
            )
          : null,
      body: CustomScrollView(
        slivers: [
          // Content
          SliverToBoxAdapter(
            child: Obx(() {
              final user = authService.currentUser;
              return Column(
                children: [
                  // Profile Header moved to main content
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: Responsive.maxContentWidth(context),
                      ),
                      child: Container(
                        margin: EdgeInsets.only(
                          top: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 8.0
                              : 12.0,
                        ),
                        child: _buildProfileHeader(context, user, accent),
                      ),
                    ),
                  ),

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 16.0,
                  ),

                  // Stats Cards
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: Responsive.maxContentWidth(context),
                      ),
                      child: Container(
                        transform: Matrix4.translationValues(0, 0, 0),
                        child: _buildStatsCards(context),
                      ),
                    ),
                  ),

                  // Referral Widget with enhanced design
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: Responsive.maxContentWidth(context),
                      ),
                      child: const ReferralWidget(),
                    ),
                  ),

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),

                  // Account Section
                  _buildSection(
                    context,
                    title: 'profile_account'.tr,
                    icon: Icons.person,
                    children: [
                      _buildModernTile(
                        context,
                        icon: Icons.edit_outlined,
                        title: 'profile_edit_name'.tr,
                        subtitle: user?.displayName ?? 'profile_no_name'.tr,
                        color: Colors.blue,
                        onTap: () => _editDisplayName(
                          context,
                          authService,
                          user?.displayName ?? '',
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: Theme.of(context).colorScheme.outline,
                        indent: 16,
                        endIndent: 16,
                      ),
                      _buildModernTile(
                        context,
                        icon: Icons.email_outlined,
                        title: 'profile_email'.tr,
                        subtitle: user?.email ?? 'profile_no_email'.tr,
                        color: Colors.green,
                      ),
                      if (!(user?.isAnonymous ?? true)) ...[
                        Divider(
                          height: 1,
                          color: Theme.of(context).colorScheme.outline,
                          indent: 16,
                          endIndent: 16,
                        ),
                        if (AuthService.userHasPasswordProvider(user)) ...[
                          _buildModernTile(
                            context,
                            icon: Icons.lock_outline,
                            title: 'profile_change_password'.tr,
                            color: Colors.orange,
                            onTap: () => _changePassword(context),
                          ),
                          Divider(
                            height: 1,
                            color: Theme.of(context).colorScheme.outline,
                            indent: 16,
                            endIndent: 16,
                          ),
                        ] else if (AuthService.userCanAddPassword(user)) ...[
                          _buildModernTile(
                            context,
                            icon: Icons.add_moderator_outlined,
                            title: 'profile_add_password'.tr,
                            subtitle: 'profile_add_password_subtitle'.tr,
                            color: Colors.orange,
                            onTap: () => _addPassword(context),
                          ),
                          Divider(
                            height: 1,
                            color: Theme.of(context).colorScheme.outline,
                            indent: 16,
                            endIndent: 16,
                          ),
                        ],
                        _buildModernTile(
                          context,
                          icon: Icons.settings_outlined,
                          title: 'Settings',
                          color: Colors.purple,
                          onTap: () => _navigateToSettings(context),
                        ),
                        Divider(
                          height: 1,
                          color: Theme.of(context).colorScheme.outline,
                          indent: 16,
                          endIndent: 16,
                        ),
                        _buildModernTile(
                          context,
                          icon: Icons.delete_forever_outlined,
                          title: 'profile_delete_account'.tr,
                          subtitle: 'profile_delete_account_warning'.tr,
                          color: Colors.red,
                          onTap: () =>
                              _confirmDeleteAccount(context, authService),
                        ),
                      ],
                    ],
                  ),

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 32.0,
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, dynamic user, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      child: Row(
        children: [
          // Profile Picture with enhanced design
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.shadow.withOpacity(0.2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              children: [
                Container(
                  width: Responsive.isMobile(context)
                      ? 60.0
                      : Responsive.isTablet(context)
                      ? 80.0
                      : 100.0,
                  height: Responsive.isMobile(context)
                      ? 60.0
                      : Responsive.isTablet(context)
                      ? 80.0
                      : 100.0,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.surface,
                      width: Responsive.isMobile(context)
                          ? 2.0
                          : Responsive.isTablet(context)
                          ? 3.0
                          : 4.0,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: Responsive.isMobile(context)
                        ? 28.0
                        : Responsive.isTablet(context)
                        ? 38.0
                        : 48.0,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    backgroundImage: user?.photoURL != null
                        ? NetworkImage(user!.photoURL!)
                        : null,
                    child: user?.photoURL == null
                        ? Icon(
                            Icons.person,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            size: Responsive.isMobile(context)
                                ? 24.0
                                : Responsive.isTablet(context)
                                ? 34.0
                                : 44.0,
                          )
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: Responsive.isMobile(context)
                        ? 22.0
                        : Responsive.isTablet(context)
                        ? 28.0
                        : 34.0,
                    height: Responsive.isMobile(context)
                        ? 22.0
                        : Responsive.isTablet(context)
                        ? 28.0
                        : 34.0,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.surface,
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).colorScheme.shadow.withOpacity(0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.camera_alt,
                        color: accent,
                        size: Responsive.isMobile(context)
                            ? 12.0
                            : Responsive.isTablet(context)
                            ? 14.0
                            : 16.0,
                      ),
                      onPressed: () => _showProfilePictureOptions(context),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            width: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),

          // User Name and Email in Column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Greeting with Name
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: user?.displayName ?? 'profile_no_name'.tr,
                        style: GoogleFonts.poppins(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 16,
                            tablet: 18,
                            desktop: 20,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 0.0
                      : Responsive.isTablet(context)
                      ? 2.0
                      : 4.0,
                ),

                // User Email with subtle styling
                Text(
                  user?.email ?? 'profile_no_email'.tr,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 11,
                      tablet: 12,
                      desktop: 13,
                    ),
                    fontWeight: FontWeight.w400,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCards(BuildContext context) {
    // Ensure ProfileController is initialized when screen builds
    if (!Get.isRegistered<ProfileController>()) {
      Get.put(ProfileController(), permanent: true);
    }

    return GetBuilder<ProfileController>(
      init: Get.find<ProfileController>(),
      builder: (controller) {
        return Container(
          margin: Responsive.responsiveHorizontalPadding(context),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: controller.isLoading.value
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Games Played',
                        value: controller.formattedGamesPlayed,
                        icon: Icons.sports_soccer,
                        color: Colors.blue,
                      ),
                    ),

                    // Container(
                    //   height: Responsive.isMobile(context)
                    //       ? 40.0
                    //       : Responsive.isTablet(context)
                    //       ? 50.0
                    //       : 60.0,
                    //   width: 1,
                    //   color: Theme.of(context).colorScheme.outline,
                    //   margin: EdgeInsets.symmetric(
                    //     horizontal: Responsive.isMobile(context)
                    //         ? 4.0
                    //         : Responsive.isTablet(context)
                    //         ? 8.0
                    //         : 12.0,
                    //   ),
                    // ),
                    // Expanded(
                    //   child: _buildStatCard(
                    //     context,
                    //     title: 'Win Rate',
                    //     value: controller.formattedWinRate,
                    //     icon: Icons.trending_up,
                    //     color: Colors.green,
                    //   ),
                    // ),
                    Container(
                      height: Responsive.isMobile(context)
                          ? 40.0
                          : Responsive.isTablet(context)
                          ? 50.0
                          : 60.0,
                      width: 1,
                      color: Theme.of(context).colorScheme.outline,
                      margin: EdgeInsets.symmetric(
                        horizontal: Responsive.isMobile(context)
                            ? 4.0
                            : Responsive.isTablet(context)
                            ? 8.0
                            : 12.0,
                      ),
                    ),
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'Points',
                        value: controller.formattedTotalPoints,
                        icon: Icons.star,
                        color: Colors.orangeAccent,
                      ),
                    ),
                  ],
                ),
        );
      },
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
        Icon(
          icon,
          color: color,
          size: Responsive.isMobile(context)
              ? 18.0
              : Responsive.isTablet(context)
              ? 22.0
              : 26.0,
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 4.0
              : Responsive.isTablet(context)
              ? 6.0
              : 8.0,
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 18,
              tablet: 20,
              desktop: 22,
            ),
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 0.0
              : Responsive.isTablet(context)
              ? 2.0
              : 4.0,
        ),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 11,
              tablet: 12,
              desktop: 13,
            ),
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey
                : Colors.black54,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Padding(
          padding: Responsive.responsiveHorizontalPadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 18,
                        tablet: 20,
                        desktop: 22,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryColor.withOpacity(0.1),
                      AppTheme.accentColor.withOpacity(0.1),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  // boxShadow: [
                  //   BoxShadow(
                  //     color: Colors.black.withOpacity(0.05),
                  //     blurRadius: 10,
                  //     offset: const Offset(0, 2),
                  //   ),
                  // ],
                ),
                child: Column(children: children),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 14.0
                      : 16.0,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 28.0
                      : 32.0,
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 16,
                          tablet: 17,
                          desktop: 18,
                        ),
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 4.0
                            : Responsive.isTablet(context)
                            ? 6.0
                            : 8.0,
                      ),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white70
                      : Colors.black54,
                  size: Responsive.isMobile(context)
                      ? 24.0
                      : Responsive.isTablet(context)
                      ? 28.0
                      : 32.0,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _editDisplayName(
    BuildContext context,
    AuthService authService,
    String currentName,
  ) async {
    final controller = TextEditingController(text: currentName);
    await showDialog(
      context: context,
      builder: (ctx) {
        String? errorText;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text('profile_edit_name'.tr, style: GoogleFonts.poppins()),
              content: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.poppins(),
                onChanged: (_) {
                  if (errorText != null) {
                    setState(() => errorText = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'profile_name_hint'.tr,
                  hintStyle: GoogleFonts.poppins(),
                  errorText: errorText,
                  errorStyle: GoogleFonts.poppins(fontSize: 12),
                  errorMaxLines: 2, // Ensure error message is not trimmed
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: AppTheme.accentColor,
                      width: 2,
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text('cancel'.tr, style: GoogleFonts.poppins()),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () async {
                    final text = controller.text.trim();
                    if (text.isEmpty) {
                      setState(() {
                        errorText = 'Name cannot be empty';
                      });
                      return;
                    }

                    if (text == currentName) {
                      setState(() {
                        errorText = 'Please enter a new display name.';
                      });
                      return;
                    }

                    // Close dialog immediately to prevent double-clicks and provide instant feedback
                    Navigator.of(ctx).pop();

                    try {
                      // Update Firebase Auth display name
                      await authService.currentUser?.updateDisplayName(text);

                      // Update Firestore display name via API
                      final response = await http.put(
                        Uri.parse(
                          '${NetworkConfig.backendUrl}/api/auth/update-display-name',
                        ),
                        headers: {
                          'Content-Type': 'application/json',
                          'Authorization':
                              'Bearer ${await authService.currentUser?.getIdToken()}',
                        },
                        body: jsonEncode({'displayName': text}),
                      );

                      if (response.statusCode == 200) {
                        await authService.refreshCurrentUser();
                        ToastService.showSuccess('profile_name_updated'.tr);
                      } else {
                        throw Exception(
                          'Failed to update display name in database',
                        );
                      }
                    } catch (e) {
                      ToastService.showError(
                        'Failed to update display name. Please try again.',
                      );
                    }
                  },
                  child: Text('save'.tr, style: GoogleFonts.poppins()),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _changePassword(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const _ChangePasswordDialog(),
    );
  }

  void _addPassword(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const _AddPasswordDialog(),
    );
  }

  void _confirmDeleteAccount(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              Icons.warning,
              color: Theme.of(context).colorScheme.error,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'profile_delete_account_title'.tr,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'profile_delete_account_message'.tr,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'profile_delete_account_data_warning'.tr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'profile_delete_account_data_list'.tr,
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('cancel'.tr, style: const TextStyle(fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _deleteAccount(authService);
            },
            child: Text(
              'profile_delete_account_confirm'.tr,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  /// Handles the complete account deletion process with user confirmation and feedback.
  ///
  /// This method performs the following steps:
  /// 1. Shows a loading dialog to inform the user about the deletion process
  /// 2. Calls the AuthService to perform the actual account deletion
  /// 3. Handles success and error cases appropriately
  /// 4. Navigates to the authentication screen on successful deletion
  /// 5. Provides comprehensive error handling and user feedback
  ///
  /// The method includes detailed logging for debugging purposes and ensures
  /// the loading dialog is properly dismissed in all scenarios.
  ///
  /// [authService] The authentication service instance to perform the deletion
  Future<void> _deleteAccount(AuthService authService) async {
    try {
      print('[INFO] ProfileScreen: Starting account deletion process');

      // Show loading dialog with more informative message
      Get.dialog(
        AlertDialog(
          content: Builder(
            builder: (context) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Deleting your account...',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This may take a few moments',
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        barrierDismissible: false,
      );

      print(
        '[INFO] ProfileScreen: Loading dialog shown, calling authService.deleteAccount()',
      );
      final success = await authService.deleteAccount();

      print(
        '[INFO] ProfileScreen: deleteAccount() completed with result: $success',
      );

      // Close loading dialog
      if (Get.isDialogOpen == true) {
        Get.back();
        print('[SUCCESS] ProfileScreen: Loading dialog closed');
      }

      if (success) {
        print(
          '[SUCCESS] ProfileScreen: Account deletion successful, navigating to auth screen',
        );
        // Navigate to auth screen
        Get.offAllNamed('/auth');
      } else {
        print('[ERROR] ProfileScreen: Account deletion failed');
        // Error message is already shown by AuthService
      }
    } catch (e) {
      print('[ERROR] ProfileScreen: Exception during account deletion: $e');
      print('[ERROR] ProfileScreen: Exception type: ${e.runtimeType}');

      // Close loading dialog if it's still open
      if (Get.isDialogOpen == true) {
        Get.back();
        print('[SUCCESS] ProfileScreen: Loading dialog closed after exception');
      }

      ToastService.showError('Failed to delete account. Please try again.');
    }
  }

  Future<void> _showProfilePictureOptions(BuildContext context) async {
    try {
      final profilePictureService = Get.find<ProfilePictureService>();
      final authService = Get.find<AuthService>();
      final user = authService.currentUser;

      if (user == null) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (context) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(25),
              topRight: Radius.circular(25),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 16),
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 24),

              Text(
                'Profile Picture',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),

              const SizedBox(height: 20),

              if (user.photoURL != null) ...[
                _buildBottomSheetOption(
                  context,
                  icon: Icons.delete_outline,
                  title: 'Remove Profile Picture',
                  color: Theme.of(context).colorScheme.error,
                  onTap: () async {
                    Navigator.pop(context);
                    await _removeProfilePicture(
                      profilePictureService,
                      user.photoURL!,
                    );
                  },
                ),
                const Divider(height: 1),
              ],

              _buildBottomSheetOption(
                context,
                icon: Icons.photo_library_outlined,
                title: 'Choose from Gallery',
                color: Colors.blue,
                onTap: () async {
                  Navigator.pop(context);
                  await _updateProfilePicture(
                    profilePictureService,
                    ImageSource.gallery,
                  );
                },
              ),

              if (!kIsWeb) ...[
                const Divider(height: 1),
                _buildBottomSheetOption(
                  context,
                  icon: Icons.camera_alt_outlined,
                  title: 'Take a Photo',
                  color: Colors.green,
                  onTap: () async {
                    Navigator.pop(context);
                    await _updateProfilePicture(
                      profilePictureService,
                      ImageSource.camera,
                    );
                  },
                ),
              ],

              const SizedBox(height: 30),
            ],
          ),
        ),
      );
    } catch (e) {
      print('Error showing profile picture options: $e');
      ToastService.showError(
        'Failed to load profile picture options. Please try again.',
      );
    }
  }

  Widget _buildBottomSheetOption(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateProfilePicture(
    ProfilePictureService profilePictureService,
    ImageSource source,
  ) async {
    try {
      XFile? picked;

      if (source == ImageSource.gallery) {
        picked = await profilePictureService.pickImageFromGallery();
      } else if (source == ImageSource.camera) {
        picked = await profilePictureService.takePhotoWithCamera();
      }

      if (picked != null) {
        final photoURL = await profilePictureService.uploadProfilePicture(
          picked,
        );

        if (photoURL != null) {
          final success = await profilePictureService.updateProfilePictureUrl(
            photoURL,
          );

          if (success) {
            await Get.find<AuthService>().refreshCurrentUser();
          }
        }
      }
    } catch (e) {
      print('Error updating profile picture: $e');
      ToastService.showError(
        'Failed to update profile picture. Please try again.',
      );
    }
  }

  Future<void> _removeProfilePicture(
    ProfilePictureService profilePictureService,
    String photoURL,
  ) async {
    try {
      final success = await profilePictureService.deleteProfilePicture(
        photoURL,
      );

      if (success) {
        await Get.find<AuthService>().refreshCurrentUser();
      }
    } catch (e) {
      print('Error removing profile picture: $e');
      ToastService.showError(
        'Failed to remove profile picture. Please try again.',
      );
    }
  }

  void _navigateToSettings(BuildContext context) {
    Get.toNamed('/settings', arguments: {'fromProfile': true});
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final currentController = TextEditingController();
  final newController = TextEditingController();
  final confirmController = TextEditingController();
  final AuthService authService = Get.find<AuthService>();

  bool obscureCurrent = true;
  bool obscureNew = true;
  bool obscureConfirm = true;

  // Error states
  String? _currentPasswordError;
  String? _newPasswordError;
  String? _confirmPasswordError;
  String? _generalError;

  bool _isLoading = false;

  @override
  void dispose() {
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  void _clearErrors() {
    setState(() {
      _currentPasswordError = null;
      _newPasswordError = null;
      _confirmPasswordError = null;
      _generalError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('profile_change_password'.tr, style: GoogleFonts.poppins()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_generalError != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _generalError!,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            _buildPasswordField(
              controller: currentController,
              label: 'current_password'.tr,
              obscure: obscureCurrent,
              errorText: _currentPasswordError,
              onToggle: () => setState(() => obscureCurrent = !obscureCurrent),
              onChanged: (_) => _clearErrors(),
            ),
            const SizedBox(height: 16),
            _buildPasswordField(
              controller: newController,
              label: 'new_password'.tr,
              obscure: obscureNew,
              errorText: _newPasswordError,
              onToggle: () => setState(() => obscureNew = !obscureNew),
              onChanged: (_) => _clearErrors(),
            ),
            const SizedBox(height: 16),
            _buildPasswordField(
              controller: confirmController,
              label: 'confirm_password'.tr,
              obscure: obscureConfirm,
              errorText: _confirmPasswordError,
              onToggle: () => setState(() => obscureConfirm = !obscureConfirm),
              onChanged: (_) => _clearErrors(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text('cancel'.tr, style: GoogleFonts.poppins()),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentColor,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isLoading
              ? null
              : () async {
                  _clearErrors();
                  final current = currentController.text;
                  final newP = newController.text;
                  final confirm = confirmController.text;

                  // Local validation
                  bool hasError = false;
                  if (current.isEmpty) {
                    setState(
                      () => _currentPasswordError =
                          'Current password is required',
                    );
                    hasError = true;
                  }
                  if (newP.isEmpty) {
                    setState(
                      () => _newPasswordError = 'New password is required',
                    );
                    hasError = true;
                  }
                  if (confirm.isEmpty) {
                    setState(
                      () => _confirmPasswordError =
                          'Please confirm your password',
                    );
                    hasError = true;
                  }

                  if (!hasError && newP != confirm) {
                    setState(
                      () => _confirmPasswordError = 'passwords_do_not_match'.tr,
                    );
                    hasError = true;
                  }

                  if (hasError) return;

                  setState(() => _isLoading = true);

                  final error = await authService.updatePasswordWithReauth(
                    currentPassword: current,
                    newPassword: newP,
                  );

                  if (mounted) {
                    setState(() => _isLoading = false);
                    if (error == null) {
                      // Success
                      Navigator.of(context).pop();
                    } else {
                      // Handle specific errors
                      if (error.contains('Current password')) {
                        setState(() => _currentPasswordError = error);
                      } else if (error.contains('weak')) {
                        setState(() => _newPasswordError = error);
                      } else {
                        setState(() => _generalError = error);
                      }
                    }
                  }
                },
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text('save'.tr, style: GoogleFonts.poppins()),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      style: GoogleFonts.poppins(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(),
        errorText: errorText,
        errorStyle: GoogleFonts.poppins(fontSize: 12),
        errorMaxLines: 2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: onToggle,
        ),
      ),
    );
  }
}

class _AddPasswordDialog extends StatefulWidget {
  const _AddPasswordDialog();

  @override
  State<_AddPasswordDialog> createState() => _AddPasswordDialogState();
}

class _AddPasswordDialogState extends State<_AddPasswordDialog> {
  final newController = TextEditingController();
  final confirmController = TextEditingController();
  final AuthService authService = Get.find<AuthService>();

  bool obscureNew = true;
  bool obscureConfirm = true;
  String? _newPasswordError;
  String? _confirmPasswordError;
  String? _generalError;
  bool _isLoading = false;

  @override
  void dispose() {
    newController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  void _clearErrors() {
    setState(() {
      _newPasswordError = null;
      _confirmPasswordError = null;
      _generalError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final email = authService.currentUser?.email ?? '';

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'profile_add_password'.tr,
        style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (email.isEmpty)
              Text(
                'Your account has no email. Password sign-in cannot be added.',
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 14,
                ),
              )
            else ...[
              Text(
                email,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_generalError != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _generalError!,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            if (email.isNotEmpty) ...[
              _buildAddPasswordField(
                controller: newController,
                label: 'new_password'.tr,
                obscure: obscureNew,
                errorText: _newPasswordError,
                onToggle: () => setState(() => obscureNew = !obscureNew),
                onChanged: (_) => _clearErrors(),
              ),
              const SizedBox(height: 16),
              _buildAddPasswordField(
                controller: confirmController,
                label: 'confirm_password'.tr,
                obscure: obscureConfirm,
                errorText: _confirmPasswordError,
                onToggle: () =>
                    setState(() => obscureConfirm = !obscureConfirm),
                onChanged: (_) => _clearErrors(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text('cancel'.tr, style: GoogleFonts.poppins()),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentColor,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isLoading || email.isEmpty
              ? null
              : () async {
                  _clearErrors();
                  final newP = newController.text;
                  final confirm = confirmController.text;

                  final pwErr = Validators.validatePassword(newP);
                  if (pwErr != null) {
                    setState(() => _newPasswordError = pwErr);
                    return;
                  }
                  if (confirm.isEmpty) {
                    setState(
                      () => _confirmPasswordError =
                          'Please confirm your password',
                    );
                    return;
                  }
                  if (newP != confirm) {
                    setState(
                      () => _confirmPasswordError =
                          'passwords_do_not_match'.tr,
                    );
                    return;
                  }

                  setState(() => _isLoading = true);
                  final error = await authService.linkPasswordToCurrentUser(
                    newPassword: newP.trim(),
                  );

                  if (mounted) {
                    setState(() => _isLoading = false);
                    if (error == null) {
                      Navigator.of(context).pop();
                    } else {
                      if (error.toLowerCase().contains('weak')) {
                        setState(() => _newPasswordError = error);
                      } else {
                        setState(() => _generalError = error);
                      }
                    }
                  }
                },
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'Link',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
        ),
      ],
    );
  }

  Widget _buildAddPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      onChanged: onChanged,
      style: GoogleFonts.poppins(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(),
        errorText: errorText,
        errorStyle: GoogleFonts.poppins(fontSize: 12),
        errorMaxLines: 2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: onToggle,
        ),
      ),
    );
  }
}
