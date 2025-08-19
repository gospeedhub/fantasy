import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../services/auth_service.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../widgets/referral_widget.dart';
import '../../services/app_launch_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final AuthService authService = Get.find<AuthService>();

    return Scaffold(
      appBar: AppBar(
        title: Text('profile_title'.tr),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _confirmLogout(context, authService),
          ),
        ],
      ),
      body: Obx(() {
        final user = authService.currentUser;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: accent.withOpacity(0.2),
                  backgroundImage: user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                  child: user?.photoURL == null
                      ? const Icon(Icons.person, color: Colors.black87, size: 32)
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? 'profile_no_name'.tr,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.email ?? 'profile_no_email'.tr,
                        style: const TextStyle(color: AppTheme.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                )
              ],
            ),
            
            // Referral Widget
            const ReferralWidget(),

            // Account actions
            _SectionHeader(text: 'profile_account'.tr),
            const SizedBox(height: 8),
            _ProfileTile(
              icon: Icons.person_outline,
              title: 'profile_edit_name'.tr,
              subtitle: (user?.displayName ?? 'profile_no_name'.tr),
              onTap: () => _editDisplayName(context, authService, user?.displayName ?? ''),
            ),
            _ProfileTile(
              icon: Icons.email_outlined,
              title: 'profile_email'.tr,
              subtitle: user?.email ?? 'profile_no_email'.tr,
            ),
            if (!(user?.isAnonymous ?? true))
              _ProfileTile(
                icon: Icons.key_outlined,
                title: 'profile_change_password'.tr,
                onTap: () => _changePassword(context),
              ),

            const SizedBox(height: 24),

            // About
            _ProfileTile(
              icon: Icons.info_outline,
              title: 'profile_about'.tr,
              onTap: () => _showAbout(context),
            ),

            // Debug section (only in development)
            if (const bool.fromEnvironment('dart.vm.product') == false) ...[
              const SizedBox(height: 24),
              _SectionHeader(text: 'Debug Options'),
              const SizedBox(height: 8),
              _ProfileTile(
                icon: Icons.refresh,
                title: 'Reset First Launch',
                subtitle: 'Reset app to first launch state',
                onTap: () => _resetFirstLaunch(context),
              ),
            ],
          ],
        );
      }),
      bottomNavigationBar: const MainBottomNav(currentIndex: 3),
    );
  }

  void _confirmLogout(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('logout_title'.tr),
        content: Text('logout_confirm'.tr),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('cancel'.tr),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              authService.signOut();
            },
            child: Text('logout'.tr),
          ),
        ],
      ),
    );
  }

  void _editDisplayName(BuildContext context, AuthService authService, String currentName) async {
    final controller = TextEditingController(text: currentName);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('profile_edit_name'.tr),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: 'profile_name_hint'.tr),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('cancel'.tr)),
          ElevatedButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                await authService.currentUser?.updateDisplayName(text);
                await authService.refreshCurrentUser();
                Navigator.of(ctx).pop();
                Get.snackbar('profile_updated'.tr, 'profile_name_updated'.tr);
              }
            },
            child: Text('save'.tr),
          )
        ],
      ),
    );
  }

  void _changePassword(BuildContext context) {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final AuthService authService = Get.find<AuthService>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('profile_change_password'.tr),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: InputDecoration(labelText: 'current_password'.tr),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newController,
              obscureText: true,
              decoration: InputDecoration(labelText: 'new_password'.tr),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: InputDecoration(labelText: 'confirm_password'.tr),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('cancel'.tr)),
          ElevatedButton(
            onPressed: () async {
              final current = currentController.text;
              final newP = newController.text;
              final confirm = confirmController.text;
              if (current.isEmpty || newP.isEmpty || confirm.isEmpty) {
                Get.snackbar('Error', 'please_fill_fields'.tr);
                return;
              }
              if (newP != confirm) {
                Get.snackbar('Error', 'passwords_do_not_match'.tr);
                return;
              }
              final ok = await authService.updatePasswordWithReauth(
                currentPassword: current,
                newPassword: newP,
              );
              if (ok && context.mounted) Navigator.of(ctx).pop();
            },
            child: Text('save'.tr),
          )
        ],
      ),
    );
  }

  // Language change removed per request; app currently uses fixed English locale.

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Fantora',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(Icons.sports_soccer),
      children: [Text('profile_about_desc'.tr)],
    );
  }

  void _resetFirstLaunch(BuildContext context) {
    try {
      final appLaunchService = Get.find<AppLaunchService>();
      appLaunchService.resetToFirstLaunch();
      
      Get.snackbar(
        'Debug', 
        'First launch state reset. Restart the app to see onboarding again.',
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      Get.snackbar('Error', 'Failed to reset first launch state: $e');
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .titleLarge
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  const _ProfileTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppTheme.surfaceSoft,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle != null ? Text(subtitle!) : null,
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}


