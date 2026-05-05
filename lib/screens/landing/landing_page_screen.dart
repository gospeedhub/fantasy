import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../widgets/legal_links_widget.dart';
import '../../widgets/social_links_widget.dart';

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../routes/app_router.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import '../../services/deep_link_service.dart';
import '../../config/app_config.dart';
import '../../controllers/settings_controller.dart';

class LandingPageScreen extends StatefulWidget {
  const LandingPageScreen({super.key});

  @override
  State<LandingPageScreen> createState() => _LandingPageScreenState();
}

class _LandingPageScreenState extends State<LandingPageScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      final scrolled = _scrollController.offset > 40;
      if (scrolled != _isScrolled) {
        setState(() => _isScrolled = scrolled);
      }
    });

    // Referral and install prompt
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkReferralAndPlatform();
    });
  }

  void _checkReferralAndPlatform() {
    if (!kIsWeb) return;

    final DeepLinkService deepLinkService = Get.find<DeepLinkService>();
    final pendingCode = deepLinkService.pendingInviteCode.value;

    // Show install prompt on Android mobile only
    if (Responsive.isMobile(context) &&
        defaultTargetPlatform == TargetPlatform.android) {
      _showMobileInstallPrompt(pendingCode);
    } else if (pendingCode != null) {
      // Invite captured - UI will handle showing the banner/indicator
    }
  }

  void _showMobileInstallPrompt(String? inviteCode) {
    // Mobile install prompt
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(
                          context,
                        ).colorScheme.shadow.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'lib/assets/applogo/icon.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GoSpeed Hub',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        'The Ultimate Fantasy Football Experience',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withOpacity(0.6),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (inviteCode != null) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.accentColor.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.stars_rounded,
                      color: AppTheme.accentColor,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Referral code $inviteCode applied. Join now to get bonus points!',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final url = AppConfig.getAppStoreUrlWithReferral(
                    inviteCode ?? '',
                  );
                  debugPrint(
                    '[INFO] [LandingPage] Launching App Store URL: $url',
                  );
                  launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                  );
                },
                icon: SvgPicture.asset(
                  'lib/assets/svgs/google_play.svg',
                  width: 24,
                  height: 24,
                ),
                label: Text(
                  'Download the app in Play Store',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  elevation: 2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Get.back(),
              child: Text(
                'Continue on Web',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      isScrollControlled: true,
      persistent: false,
      enableDrag: true,
      enterBottomSheetDuration: const Duration(milliseconds: 400),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          const _AnimatedMeshBackground(),

          CustomScrollView(
            controller: _scrollController,
            slivers: [
              _buildHeroSection(context),
              _buildFeaturesSection(context),
              _buildReferralSection(context),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
              const SliverToBoxAdapter(
                child: LegalLinksWidget(isWebFooter: true),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),

          _buildNavBar(context),
          _buildInvitationBanner(context),
        ],
      ),
    );
  }

  Widget _buildInvitationBanner(BuildContext context) {
    final deepLinkService = Get.find<DeepLinkService>();
    return Obx(() {
      final inviter = deepLinkService.inviterData.value;
      if (inviter == null) return const SizedBox.shrink();

      final String displayName = inviter['displayName'] ?? '';
      final String? photoURL = inviter['photoURL'];

      return Positioned(
        top: 85,
        left: 0,
        right: 0,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Minimalist Avatar
              CircleAvatar(
                radius: 12,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primary.withOpacity(0.16),
                backgroundImage: photoURL != null
                    ? NetworkImage(photoURL)
                    : null,
                child: photoURL == null
                    ? Icon(
                        Icons.person_rounded,
                        color: Theme.of(context).colorScheme.onSurface,
                        size: 14,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              // Clear, High-Contrast Text
              Text(
                "$displayName invited you to join Gospeedhub",
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 600.ms).slideY(begin: -0.2, end: 0),
        ),
      );
    });
  }

  void _handleAuthNavigation(BuildContext context, {required bool isLogin}) {
    if (kIsWeb) {
      _showAuthDialog(context, isLogin: isLogin);
    } else {
      Get.toNamed(isLogin ? AppRoutes.login : AppRoutes.register);
    }
  }

  // ==============================
  // NAVBAR
  // ==============================

  Widget _buildNavBar(BuildContext context) {
    final SettingsController? settingsController =
        Get.isRegistered<SettingsController>()
        ? Get.find<SettingsController>()
        : null;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedContainer(
        duration: 300.ms,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withOpacity(0.95),
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).dividerColor.withOpacity(0.1),
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.2),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Get.offAllNamed(
                    kIsWeb ? AppRoutes.auth : AppRoutes.landing,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).colorScheme.shadow.withOpacity(0.1),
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
                      const SizedBox(width: 12),
                      Text(
                        'GoSpeed Hub',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (Responsive.isMobile(context) &&
                    defaultTargetPlatform == TargetPlatform.android) ...[
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      final inviteCode =
                          Get.find<DeepLinkService>().pendingInviteCode.value;
                      final url = AppConfig.getAppStoreUrlWithReferral(
                        inviteCode ?? '',
                      );
                      debugPrint(
                        '[INFO] [LandingPage] Launching App Store URL from NavBar: $url',
                      );
                      launchUrl(
                        Uri.parse(url),
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    icon: SvgPicture.asset(
                      'lib/assets/svgs/google_play.svg',
                      width: 16,
                      height: 16,
                    ),
                    label: Text(
                      "Get App",
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      elevation: 2,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ).animate().fadeIn().scale(),
                ],

                const Spacer(flex: 2), // Gives more weight to the left spacer to push links right
                
                if (!Responsive.isMobile(context)) ...[
                  _NavTextButton(
                    text: "Blog",
                    onPressed: () async {
                      final Uri url = Uri.parse('https://gospeedhub.com/blogs');
                      if (await canLaunchUrl(url)) {
                        if (!context.mounted) return;
                        await launchUrl(
                          url,
                          webOnlyWindowName: kIsWeb ? '_self' : null,
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 32), // Good spacing between nav links
                  _NavTextButton(
                    text: "Login",
                    onPressed: () => _handleAuthNavigation(context, isLogin: true),
                  ),
                  
                  const Spacer(flex: 1), // Smaller spacer on the right
                ],

                if (Responsive.isMobile(context)) const Spacer(),

                if (!Responsive.isMobile(context)) ...[
                  const SocialLinksWidget(isNav: true),
                  const SizedBox(width: 24),
                  Container(
                    width: 1,
                    height: 24,
                    color: Theme.of(context).dividerColor.withOpacity(0.2),
                  ),
                  const SizedBox(width: 12),
                  if (settingsController != null)
                    Obx(() {
                      final bool isDark =
                          settingsController.currentTheme == 'dark';
                      return IconButton(
                        tooltip: isDark
                            ? 'Switch to light mode'
                            : 'Switch to dark mode',
                        icon: Icon(
                          isDark ? Icons.light_mode : Icons.dark_mode,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        onPressed: () async {
                          await settingsController.setThemeMode(
                            isDark ? 'light' : 'dark',
                          );
                        },
                      );
                    }),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () =>
                        _handleAuthNavigation(context, isLogin: false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          20,
                        ), // Pill shape as in design
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          "Sign Up",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ] else ...[
                  if (settingsController != null)
                    Obx(() {
                      final bool isDark =
                          settingsController.currentTheme == 'dark';
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: IconButton(
                          tooltip: isDark
                              ? 'Switch to light mode'
                              : 'Switch to dark mode',
                          icon: Icon(
                            isDark ? Icons.light_mode : Icons.dark_mode,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          onPressed: () async {
                            await settingsController.setThemeMode(
                              isDark ? 'light' : 'dark',
                            );
                          },
                        ),
                      );
                    }),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.menu,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 8,
                    position: PopupMenuPosition.under,
                    onSelected: (value) async {
                      if (value == 'blog') {
                        final Uri url = Uri.parse(AppConfig.blogUrl);
                        if (await canLaunchUrl(url)) {
                          if (!context.mounted) return;
                          await launchUrl(
                            url,
                            webOnlyWindowName: kIsWeb ? '_self' : null,
                          );
                        }
                      } else if (value == 'login') {
                        if (!context.mounted) return;
                        _handleAuthNavigation(context, isLogin: true);
                      } else if (value == 'signup') {
                        if (!context.mounted) return;
                        _handleAuthNavigation(context, isLogin: false);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'blog',
                        child: Row(
                          children: [
                            Icon(
                              Icons.article_outlined,
                              size: 20,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withOpacity(0.7),
                            ),
                            const SizedBox(width: 12),
                            Text("Blog", style: GoogleFonts.poppins()),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'login',
                        child: Row(
                          children: [
                            Icon(
                              Icons.login,
                              size: 20,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withOpacity(0.7),
                            ),
                            const SizedBox(width: 12),
                            Text("Login", style: GoogleFonts.poppins()),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'signup',
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_add_outlined,
                              size: 20,
                              color: AppTheme.accentColor,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              "Sign Up",
                              style: GoogleFonts.poppins(
                                color: AppTheme.accentColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==============================
  // HERO
  // ==============================

  Widget _buildHeroSection(BuildContext context) {
    return SliverToBoxAdapter(
      child: Obx(() {
        final hasInviter =
            Get.find<DeepLinkService>().inviterData.value != null;
        return Padding(
          padding: EdgeInsets.only(top: hasInviter ? 140 : 80, bottom: 60),
          child: Responsive.centeredContainer(
            context: context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: AppTheme.accentColor.withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    "Where Fantasy Meets Predictions",
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentColor,
                    ),
                  ),
                ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.5, end: 0),

                const SizedBox(height: 24),

                Text(
                      "Build your dream team.\nPredict the action.",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 42,
                          tablet: 64,
                          desktop: 80,
                        ),
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    )
                    .animate()
                    .fadeIn(duration: 800.ms, delay: 200.ms)
                    .slideY(begin: 0.1, end: 0),

                const SizedBox(height: 16),

                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Text(
                    "The ultimate fantasy football experience. Build your dream team, and earn points by predicting real-world match outcomes in the Premier League.",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 20,
                        desktop: 22,
                      ),
                      height: 1.6,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ).animate().fadeIn(duration: 800.ms, delay: 400.ms),
                ),

                const SizedBox(height: 48),

                Wrap(
                  spacing: 20,
                  runSpacing: 20,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton(
                          onPressed: () =>
                              _handleAuthNavigation(context, isLogin: false),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentColor,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 42,
                              vertical: 24,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 8,
                            shadowColor: AppTheme.accentColor.withOpacity(0.4),
                          ),
                          child: Obx(() {
                            final inviter =
                                Get.find<DeepLinkService>().inviterData.value;
                            final name = inviter?['displayName'];
                            return Text(
                              name != null
                                  ? "Join $name in Gospeedhub"
                                  : "Join Gospeedhub",
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            );
                          }),
                        )
                        .animate()
                        .fadeIn(delay: 600.ms)
                        .scale(begin: const Offset(0.9, 0.9)),

                    OutlinedButton(
                          onPressed: () =>
                              Get.toNamed(AppRoutes.tutorialPreview),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 42,
                              vertical: 24,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            side: BorderSide(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withOpacity(0.2),
                              width: 2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.play_circle_outline_rounded,
                                size: 24,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "Watch Trailer",
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        )
                        .animate()
                        .fadeIn(delay: 700.ms)
                        .scale(begin: const Offset(0.9, 0.9)),
                  ],
                ),

                const SizedBox(height: 40),

                _buildHeroVisualMockup(context),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildHeroVisualMockup(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    // Adjusted sizes for a tighter, more premium look
    final centerWidth = isDesktop ? 340.0 : 220.0;
    final sideWidth = isDesktop ? 260.0 : 160.0;

    // Helper to build a card with a premium shadow
    Widget buildPremiunCard(String asset, double width) {
      return Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppTheme.accentColor.withOpacity(0.15),
              blurRadius: 30,
              spreadRadius: 5,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(asset, fit: BoxFit.cover),
        ),
      );
    }

    return SizedBox(
      height: isDesktop ? 310 : 200,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          // Left Card (card3.png)
          Transform.translate(
                offset: Offset(isDesktop ? -160 : -100, isDesktop ? 40 : 20),
                child: Transform.rotate(
                  angle: -0.15,
                  child: buildPremiunCard(
                    'lib/assets/images/Onscreen/card3.png',
                    sideWidth,
                  ),
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(
                begin: 2,
                end: -4,
                duration: const Duration(seconds: 4),
                curve: Curves.easeInOutSine,
              )
              .fadeIn(
                duration: const Duration(milliseconds: 1000),
                delay: const Duration(milliseconds: 300),
              )
              .slideY(
                begin: 0.1,
                end: 0,
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
              ),

          // Right Card (card2.png)
          Transform.translate(
                offset: Offset(isDesktop ? 160 : 100, isDesktop ? 40 : 20),
                child: Transform.rotate(
                  angle: 0.15,
                  child: buildPremiunCard(
                    'lib/assets/images/Onscreen/card2.png',
                    sideWidth,
                  ),
                ),
              )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(
                begin: -3,
                end: 3,
                duration: const Duration(milliseconds: 4500),
                curve: Curves.easeInOutSine,
              )
              .fadeIn(
                duration: const Duration(milliseconds: 1000),
                delay: const Duration(milliseconds: 400),
              )
              .slideY(
                begin: 0.1,
                end: 0,
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
              ),

          // Center Card (card1.png) - Topmost
          buildPremiunCard('lib/assets/images/Onscreen/card1.png', centerWidth)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .moveY(
                begin: 4,
                end: -4,
                duration: const Duration(milliseconds: 3800),
                curve: Curves.easeInOutSine,
              )
              .fadeIn(
                duration: const Duration(milliseconds: 1000),
                delay: const Duration(milliseconds: 200),
              )
              .scale(
                begin: const Offset(0.95, 0.95),
                delay: const Duration(milliseconds: 200),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
              ),
        ],
      ),
    );
  }

  // ==============================
  // FEATURES
  // ==============================

  Widget _buildFeaturesSection(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Responsive.centeredContainer(
          context: context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Platform Features",
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.accentColor,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "Everything you need to manage your squad.",
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 32,
                          tablet: 40,
                          desktop: 48,
                        ),
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 60),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Responsive.isMobile(context)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _buildFeatureItems(context, isMobile: true),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _buildFeatureItems(context, isMobile: false),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFeatureItems(
    BuildContext context, {
    required bool isMobile,
  }) {
    final items = [
      const _FeatureItem(
        title: "Squad Building",
        description:
            "Draft a 16-player Premier League squad, set your starting XI, and manage your roster for the upcoming match weeks.",
      ),
      const _FeatureItem(
        title: "Match Predictions",
        description:
            "Predict weekly match outcomes and season winners. Test your football knowledge against the community.",
      ),
      const _FeatureItem(
        title: "Leaderboards",
        description:
            "Climb the weekly and seasonal rankings. Compete for awards and ultimate glory against managers worldwide.",
      ),
    ];

    if (isMobile) {
      return [
        items[0].animate().fadeIn(duration: 800.ms).slideX(begin: 0.1, end: 0),
        const SizedBox(height: 48),
        items[1]
            .animate()
            .fadeIn(duration: 800.ms, delay: 200.ms)
            .slideX(begin: 0.1, end: 0),
        const SizedBox(height: 48),
        items[2]
            .animate()
            .fadeIn(duration: 800.ms, delay: 400.ms)
            .slideX(begin: 0.1, end: 0),
      ];
    } else {
      return [
        Expanded(
          child: items[0]
              .animate()
              .fadeIn(duration: 800.ms)
              .slideY(begin: 0.1, end: 0),
        ),
        const SizedBox(width: 48),
        Expanded(
          child: items[1]
              .animate()
              .fadeIn(duration: 800.ms, delay: 200.ms)
              .slideY(begin: 0.1, end: 0),
        ),
        const SizedBox(width: 48),
        Expanded(
          child: items[2]
              .animate()
              .fadeIn(duration: 800.ms, delay: 400.ms)
              .slideY(begin: 0.1, end: 0),
        ),
      ];
    }
  }

  // ==============================
  // REFERRAL
  // ==============================

  Widget _buildReferralSection(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 120, horizontal: 24),
        color: AppTheme.accentColor.withOpacity(0.05),
        child: Responsive.centeredContainer(
          context: context,
          child: Column(
            children: [
              const _SectionHeader(
                title: "Invite Friends. Earn Points.",
                subtitle:
                    "Earn up to 5 points for every new manager you bring, plus bonus points when they invite their friends.",
              ),
              // Invitation info is now displayed in the top banner for a cleaner, more persistent UX
            ],
          ),
        ),
      ),
    );
  }
}

// ===================================
// FEATURE CARD
// ===================================

class _FeatureItem extends StatelessWidget {
  final String title;
  final String description;

  const _FeatureItem({required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            fontSize: 22,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          description,
          style: GoogleFonts.poppins(
            fontSize: 16,
            height: 1.6,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }
}

// ===================================
// SECTION HEADER
// ===================================

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 28,
              tablet: 36,
              desktop: 48,
            ),
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 18,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ),
      ],
    );
  }
}

// ===================================
// NAV TEXT BUTTON
// ===================================

class _NavTextButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const _NavTextButton({required this.text, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w500,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        ),
      ),
    );
  }
}

// ===================================
// ANIMATED BACKGROUND
// ===================================

class _AnimatedMeshBackground extends StatefulWidget {
  const _AnimatedMeshBackground();

  @override
  State<_AnimatedMeshBackground> createState() =>
      _AnimatedMeshBackgroundState();
}

class _AnimatedMeshBackgroundState extends State<_AnimatedMeshBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
            _blob(
              AppTheme.accentColor.withOpacity(isDark ? 0.15 : 0.08),
              Alignment(
                0.6 * math.cos(_controller.value * 2 * math.pi),
                0.5 * math.sin(_controller.value * 2 * math.pi),
              ),
              600,
            ),
          ],
        );
      },
    );
  }

  Widget _blob(Color color, Alignment align, double size) {
    return Align(
      alignment: align,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      ),
    );
  }
}

// ===================================
// AUTH DIALOG WRAPPER
// ===================================
class _AuthDialogWrapper extends StatefulWidget {
  final bool initialIsLogin;

  const _AuthDialogWrapper({this.initialIsLogin = true});

  @override
  State<_AuthDialogWrapper> createState() => _AuthDialogWrapperState();
}

class _AuthDialogWrapperState extends State<_AuthDialogWrapper> {
  late bool _isLogin;

  @override
  void initState() {
    super.initState();
    _isLogin = widget.initialIsLogin;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: 500,
        height: 750, // Fixed height to allow scrolling inside the auth screens
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Stack(
          children: [
            if (_isLogin)
              LoginScreen(
                isDialog: true,
                onSwitchToRegister: () => setState(() => _isLogin = false),
              )
            else
              RegisterScreen(
                isDialog: true,
                onSwitchToLogin: () => setState(() => _isLogin = true),
              ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _showAuthDialog(BuildContext context, {required bool isLogin}) {
  showDialog(
    context: context,
    builder: (context) => _AuthDialogWrapper(initialIsLogin: isLogin),
  );
}
