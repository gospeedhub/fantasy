import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import '../../routes/app_router.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/settings_controller.dart';
import '../../utils/responsive.dart';
import 'package:url_launcher/url_launcher.dart';
// import '../support/rate_app_dialog.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic>? args = Get.arguments as Map<String, dynamic>?;
    final bool useProfileAsBack = args?['fromProfile'] == true;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'Settings',
        showSearch: false,
        hideSettingsOption: true,
        useProfileAsBack: useProfileAsBack, // Use back logic if from profile
        showBackWhenNoStack: true,
        fallbackBackRoute: useProfileAsBack
            ? AppRoutes.profile
            : AppRoutes.home,
      ),
      body: Scrollbar(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.maxContentWidth(context),
                  ),
                  child: Padding(
                    padding: Responsive.responsivePadding(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Section
                        _buildHeaderSection(context),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 24.0
                              : Responsive.isTablet(context)
                              ? 32.0
                              : 40.0,
                        ),

                        // Push notifications: hide entire section on web (no parity with native push UX)
                        if (!kIsWeb) ...[
                          _buildSectionTitle(context, 'Notifications'),
                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 12.0
                                : Responsive.isTablet(context)
                                ? 16.0
                                : 20.0,
                          ),
                          _buildNotificationSection(context),
                          SizedBox(
                            height: Responsive.isMobile(context)
                                ? 24.0
                                : Responsive.isTablet(context)
                                ? 32.0
                                : 40.0,
                          ),
                        ],

                        // Appearance Section
                        _buildSectionTitle(context, 'Appearance'),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 12.0
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 20.0,
                        ),
                        _buildAppearanceSection(context),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 24.0
                              : Responsive.isTablet(context)
                              ? 32.0
                              : 40.0,
                        ),

                        // Legal & privacy section
                        _buildSectionTitle(context, 'Legal & Privacy'),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 12.0
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 20.0,
                        ),
                        _buildAboutSection(context),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 24.0
                              : Responsive.isTablet(context)
                              ? 32.0
                              : 40.0,
                        ),

                        // Support Section
                        _buildSectionTitle(context, 'Support'),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 12.0
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 20.0,
                        ),
                        _buildSupportSection(context),
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          ClipOval(
            child: Image.asset(
              'lib/assets/applogo/icon.png',
              width: Responsive.isMobile(context)
                  ? 80.0
                  : Responsive.isTablet(context)
                  ? 100.0
                  : 120.0,
              height: Responsive.isMobile(context)
                  ? 80.0
                  : Responsive.isTablet(context)
                  ? 100.0
                  : 120.0,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 12.0
                : Responsive.isTablet(context)
                ? 16.0
                : 20.0,
          ),
          Text(
            'App Settings',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 18,
                tablet: 20,
                desktop: 22,
              ),
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 8.0,
          ),
          Text(
            'Customize your Fantasy League experience',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: Responsive.responsiveFontSize(
          context,
          mobile: 16,
          tablet: 18,
          desktop: 20,
        ),
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _buildNotificationSection(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Obx(() {
        final settingsController = Get.find<SettingsController>();
        return _buildSettingTile(
          context: context,
          icon: Icons.notifications,
          title: 'Push Notifications',
          subtitle: 'Receive notifications for important updates',
          color: Colors.blue,
          trailing: Switch(
            value: settingsController.pushNotificationsEnabled.value,
            onChanged: settingsController.isLoading.value
                ? null
                : (value) => settingsController.togglePushNotifications(),
            activeColor: Theme.of(context).colorScheme.primary,
          ),
        );
      }),
    );
  }

  Widget _buildAppearanceSection(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: GetX<SettingsController>(
        builder: (controller) => _buildSettingTile(
          context: context,
          icon: Icons.palette,
          title: 'Theme',
          subtitle: controller.currentTheme == 'light' ? 'Light' : 'Dark',
          color: Colors.purple,
          trailing: Switch(
            value: controller.currentTheme == 'dark',
            onChanged: (value) {
              controller.setThemeMode(value ? 'dark' : 'light');
            },
          ),
          onTap: null, // Handled by switch
        ),
      ),
    );
  }

  Widget _buildAboutSection(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            context: context,
            icon: Icons.description,
            title: 'Terms of Service',
            subtitle: 'Read our terms and conditions',
            color: Colors.orange,
            trailing: Icon(
              Icons.open_in_new,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 20.0
                  : Responsive.isTablet(context)
                  ? 24.0
                  : 28.0,
            ),
            onTap: () {
              launchUrl(
                Uri.parse('https://gospeedhub.com/blogs/terms-of-service/'),
                mode: LaunchMode.inAppBrowserView,
                webOnlyWindowName: '_blank',
              );
            },
          ),
          _buildDivider(context),
          _buildSettingTile(
            context: context,
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            subtitle: 'Learn how we protect your data',
            color: Colors.red,
            trailing: Icon(
              Icons.open_in_new,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 20.0
                  : Responsive.isTablet(context)
                  ? 24.0
                  : 28.0,
            ),
            onTap: () {
              launchUrl(
                Uri.parse('https://gospeedhub.com/blogs/privacy/'),
                mode: LaunchMode.inAppBrowserView,
                webOnlyWindowName: '_blank',
              );
            },
          ),
          _buildDivider(context),
          _buildSettingTile(
            context: context,
            icon: Icons.delete_outline,
            title: 'Data Deletion Policy',
            subtitle: 'How to request data deletion',
            color: Colors.grey,
            trailing: Icon(
              Icons.open_in_new,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 20.0
                  : Responsive.isTablet(context)
                  ? 24.0
                  : 28.0,
            ),
            onTap: () {
              launchUrl(
                Uri.parse('https://gospeedhub.com/blogs/data-deletion/'),
                mode: LaunchMode.inAppBrowserView,
                webOnlyWindowName: '_blank',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSupportSection(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
            Theme.of(context).colorScheme.primary.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            context: context,
            icon: Icons.help_outline,
            title: 'Help & FAQ',
            subtitle: 'Get answers to common questions',
            color: Colors.green,
            trailing: Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
            ),
            onTap: () {
              Get.toNamed(AppRoutes.helpFAQ);
            },
          ),
          /*
          _buildDivider(context),
          _buildSettingTile(
            context: context,
            icon: Icons.support_agent,
            title: 'Contact Support',
            subtitle: 'Get help from our support team',
            color: Colors.blue,
            trailing: Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
            ),
            onTap: () {
              Get.toNamed(AppRoutes.contactSupport);
            },
          ),
          */
          _buildDivider(context),
          _buildSettingTile(
            context: context,
            icon: Icons.info,
            title: 'About App',
            subtitle: 'Learn more about Fantasy League',
            color: Colors.orange,
            trailing: Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
            ),
            onTap: () {
              Get.toNamed(AppRoutes.aboutApp);
            },
          ),
          /*
          _buildDivider(context),
          _buildSettingTile(
            context: context,
            icon: Icons.star_outline,
            title: 'Rate App',
            subtitle: 'Share your feedback with us',
            color: Colors.amber,
            trailing: Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
            ),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const RateAppDialog(),
              );
            },
          ),
          */
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(
                  Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: Responsive.isMobile(context)
                      ? 20.0
                      : Responsive.isTablet(context)
                      ? 24.0
                      : 28.0,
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
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(
                      height: Responsive.isMobile(context)
                          ? 2.0
                          : Responsive.isTablet(context)
                          ? 4.0
                          : 6.0,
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
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Container(
      margin: Responsive.responsiveHorizontalPadding(context),
      height: 1,
      color: Theme.of(context).colorScheme.outline,
    );
  }
}
