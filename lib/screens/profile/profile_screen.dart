import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../services/profile_picture_service.dart';
import '../../theme/theme.dart';
import 'package:image_picker/image_picker.dart';
import '../../widgets/referral_widget.dart';
import '../settings/settings_screen.dart';
import '../../controllers/profile_controller.dart';
import '../../utils/network_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    final AuthService authService = Get.find<AuthService>();

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Profile',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // Logout Button
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => _confirmLogout(context, authService),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Content
          SliverToBoxAdapter(
            child: Obx(() {
              final user = authService.currentUser;
              return Column(
                children: [
                  // Profile Header moved to main content
                  Container(
                    margin: const EdgeInsets.only(top: 20),
                    child: _buildProfileHeader(context, user, accent),
                  ),

                  const SizedBox(height: 30),

                  // Stats Cards
                  Container(
                    transform: Matrix4.translationValues(0, 0, 0),
                    child: _buildStatsCards(context),
                  ),

                  // Referral Widget with enhanced design
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: const ReferralWidget(),
                  ),

                  const SizedBox(height: 30),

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

                  const SizedBox(height: 20),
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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        children: [
          // Profile Picture with enhanced design
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.shadow.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.surface,
                      width: 4,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 48,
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
                            size: 40,
                          )
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.surface,
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).colorScheme.shadow.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: Icon(Icons.camera_alt, color: accent, size: 18),
                      onPressed: () => _showProfilePictureOptions(context),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 24),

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
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 8),

                // User Email with subtle styling
                Text(
                  user?.email ?? 'profile_no_email'.tr,
                  style: GoogleFonts.poppins(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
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
    return GetBuilder<ProfileController>(
      init: Get.find<ProfileController>(),
      builder: (controller) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 20),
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
              : controller.errorMessage.value.isNotEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 24,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Failed to load stats',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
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

                        Container(
                          height: 85,
                          width: 2,
                          color: Theme.of(context).colorScheme.outline,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        Expanded(
                          child: _buildStatCard(
                            context,
                            title: 'Win Rate',
                            value: controller.formattedWinRate,
                            icon: Icons.trending_up,
                            color: Colors.green,
                          ),
                        ),
                        Container(
                          height: 85,
                          width: 2,
                          color: Theme.of(context).colorScheme.outline,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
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
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 12),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 13,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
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
          padding: const EdgeInsets.all(16),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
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
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('logout_title'.tr, style: GoogleFonts.poppins()),
        content: Text('logout_confirm'.tr, style: GoogleFonts.poppins()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('cancel'.tr, style: GoogleFonts.poppins()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              authService.signOut();
            },
            child: Text('logout'.tr, style: GoogleFonts.poppins()),
          ),
        ],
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
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('profile_edit_name'.tr, style: GoogleFonts.poppins()),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          style: GoogleFonts.poppins(),
          decoration: InputDecoration(
            hintText: 'profile_name_hint'.tr,
            hintStyle: GoogleFonts.poppins(),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppTheme.accentColor, width: 2),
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
              if (text.isNotEmpty) {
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
                    Navigator.of(ctx).pop();
                    Get.snackbar(
                      'profile_updated'.tr,
                      'profile_name_updated'.tr,
                    );
                  } else {
                    throw Exception(
                      'Failed to update display name in database',
                    );
                  }
                } catch (e) {
                  Navigator.of(ctx).pop();
                  Get.snackbar('Error', 'Failed to update display name: $e');
                }
              }
            },
            child: Text('save'.tr, style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
  }

  void _changePassword(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const _ChangePasswordDialog(),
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

      Get.snackbar(
        'Error',
        'Failed to delete account: $e',
        duration: const Duration(seconds: 5),
        snackPosition: SnackPosition.TOP,
      );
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

              const SizedBox(height: 30),
            ],
          ),
        ),
      );
    } catch (e) {
      print('Error showing profile picture options: $e');
      Get.snackbar('Error', 'Failed to load profile picture options');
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
      File? imageFile;

      if (source == ImageSource.gallery) {
        imageFile = await profilePictureService.pickImageFromGallery();
      } else if (source == ImageSource.camera) {
        imageFile = await profilePictureService.takePhotoWithCamera();
      }

      if (imageFile != null) {
        final photoURL = await profilePictureService.uploadProfilePicture(
          imageFile,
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
      Get.snackbar('Error', 'Failed to update profile picture');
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
      Get.snackbar('Error', 'Failed to remove profile picture');
    }
  }

  void _navigateToSettings(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const SettingsScreen()));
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

  @override
  void dispose() {
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('profile_change_password'.tr, style: GoogleFonts.poppins()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPasswordField(
            controller: currentController,
            label: 'current_password'.tr,
            obscure: obscureCurrent,
            onToggle: () => setState(() => obscureCurrent = !obscureCurrent),
          ),
          const SizedBox(height: 16),
          _buildPasswordField(
            controller: newController,
            label: 'new_password'.tr,
            obscure: obscureNew,
            onToggle: () => setState(() => obscureNew = !obscureNew),
          ),
          const SizedBox(height: 16),
          _buildPasswordField(
            controller: confirmController,
            label: 'confirm_password'.tr,
            obscure: obscureConfirm,
            onToggle: () => setState(() => obscureConfirm = !obscureConfirm),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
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
            if (ok && context.mounted) Navigator.of(context).pop();
          },
          child: Text('save'.tr, style: GoogleFonts.poppins()),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: GoogleFonts.poppins(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(),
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
