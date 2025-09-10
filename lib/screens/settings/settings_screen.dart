import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/notification_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../theme/theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Settings',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          // Notification Demo Button (for testing)
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(50),
            ),
            child: IconButton(
              icon: const Icon(Icons.notifications_active, color: Colors.white),
              onPressed: () => _showNotificationDemo(context),
              tooltip: 'Test Notification',
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            _buildHeaderSection(),
            const SizedBox(height: 24),

            // Notifications Section
            _buildSectionTitle('Notifications'),
            const SizedBox(height: 12),
            _buildNotificationSection(),
            const SizedBox(height: 24),

            // Appearance Section
            _buildSectionTitle('Appearance'),
            const SizedBox(height: 12),
            _buildAppearanceSection(),
            const SizedBox(height: 24),

            // About Section
            _buildSectionTitle('About'),
            const SizedBox(height: 12),
            _buildAboutSection(),
            const SizedBox(height: 24),

            // Support Section
            _buildSectionTitle('Support'),
            const SizedBox(height: 12),
            _buildSupportSection(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: AppTheme.accentColor.withOpacity(0.1),
            child: ClipOval(
              child: Image.asset(
                'lib/assets/applogo/icon.png',
                width: 60,
                height: 60,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'App Settings',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Customize your Fantasy League experience',
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    );
  }

  Widget _buildNotificationSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor.withOpacity(0.1),
            AppTheme.accentColor.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Obx(() {
        final settingsController = Get.find<SettingsController>();
        return _buildSettingTile(
          icon: Icons.notifications,
          title: 'Push Notifications',
          subtitle: 'Receive notifications for important updates',
          color: Colors.blue,
          trailing: Switch(
            value: settingsController.pushNotificationsEnabled.value,
            onChanged: settingsController.isLoading.value
                ? null
                : (value) => settingsController.togglePushNotifications(),
            activeColor: AppTheme.accentColor,
          ),
        );
      }),
    );
  }

  Widget _buildAppearanceSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor.withOpacity(0.1),
            AppTheme.accentColor.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: _buildSettingTile(
        icon: Icons.palette,
        title: 'Theme',
        subtitle: 'Light',
        color: Colors.purple,
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () {
          // Functionality will be implemented later
        },
      ),
    );
  }

  Widget _buildAboutSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor.withOpacity(0.1),
            AppTheme.accentColor.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            icon: Icons.info_outline,
            title: 'App Version',
            subtitle: '1.0.0',
            color: Colors.green,
            trailing: const SizedBox.shrink(),
          ),
          _buildDivider(),
          _buildSettingTile(
            icon: Icons.description,
            title: 'Terms of Service',
            subtitle: 'Read our terms and conditions',
            color: Colors.orange,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
          _buildDivider(),
          _buildSettingTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            subtitle: 'Learn how we protect your data',
            color: Colors.red,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSupportSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor.withOpacity(0.1),
            AppTheme.accentColor.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSettingTile(
            icon: Icons.help_outline,
            title: 'Help & FAQ',
            subtitle: 'Get answers to common questions',
            color: Colors.teal,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
          _buildDivider(),
          _buildSettingTile(
            icon: Icons.support_agent,
            title: 'Contact Support',
            subtitle: 'Get help from our support team',
            color: Colors.indigo,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
          _buildDivider(),
          _buildSettingTile(
            icon: Icons.info,
            title: 'About App',
            subtitle: 'Learn more about Fantasy League',
            color: Colors.brown,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
          _buildDivider(),
          _buildSettingTile(
            icon: Icons.star_outline,
            title: 'Rate App',
            subtitle: 'Share your feedback with us',
            color: Colors.amber,
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () {
              // Functionality will be implemented later
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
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
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey[600],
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

  Widget _buildDivider() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 1,
      color: Colors.grey[200],
    );
  }

  void _showNotificationDemo(BuildContext context) {
    final notificationController = Get.find<NotificationController>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Test Notifications',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Demo notification
            _buildNotificationIconButton(
              controller: notificationController,
              icon: Icons.notifications_active,
              color: AppTheme.accentColor,
              onTap: () {
                Navigator.of(ctx).pop();
                notificationController.showDemoNotification();
              },
            ),
            const SizedBox(height: 12),

            // Points notification
            _buildNotificationIconButton(
              controller: notificationController,
              icon: Icons.sports_soccer,
              color: Colors.green,
              onTap: () {
                Navigator.of(ctx).pop();
                notificationController.showTestPointsNotification();
              },
            ),
            const SizedBox(height: 12),

            // Achievement notification
            _buildNotificationIconButton(
              controller: notificationController,
              icon: Icons.emoji_events,
              color: Colors.orange,
              onTap: () {
                Navigator.of(ctx).pop();
                notificationController.showTestAchievementNotification();
              },
            ),
            const SizedBox(height: 12),

            // League update notification
            _buildNotificationIconButton(
              controller: notificationController,
              icon: Icons.leaderboard,
              color: Colors.blue,
              onTap: () {
                Navigator.of(ctx).pop();
                notificationController.showTestLeagueNotification();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationIconButton({
    required NotificationController controller,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Obx(
      () => Container(
        width: double.infinity,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: controller.isLoading.value ? null : onTap,
            borderRadius: BorderRadius.circular(12),
            child: Center(
              child: controller.isLoading.value
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(icon, color: color, size: 32),
            ),
          ),
        ),
      ),
    );
  }
}
