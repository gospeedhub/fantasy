import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/admin/admin_auth_service.dart';
import '../services/admin/admin_services_init.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../widgets/admin/change_password_form.dart';
import '../routes/app_router.dart';
import '../services/toast_service.dart';

/// Admin wrapper that checks if user is admin before showing admin dashboard
class AdminWrapper extends StatelessWidget {
  const AdminWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // Initialize all admin services
    initializeAdminServices();

    // Ensure AdminAuthService is available
    AdminAuthService adminAuthService;
    try {
      adminAuthService = Get.find<AdminAuthService>();
    } catch (e) {
      // If not found, get it from initialization
      adminAuthService = Get.put(AdminAuthService(), permanent: true);
    }

    return Obx(() {
      // Only show global loader if we haven't determined admin status yet
      if (adminAuthService.isLoading.value && !adminAuthService.isAdmin.value) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }

      if (adminAuthService.isAdmin.value) {
        if (adminAuthService.currentAdmin.value?.mustChangePassword == true) {
          return Scaffold(
            backgroundColor: Colors.grey[50],
            body: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 450),
                padding: const EdgeInsets.all(32),
                child: const ChangePasswordForm(forced: true),
              ),
            ),
          );
        }
        return const AdminDashboardScreen();
      } else {
        // User is not admin, redirect to admin login
        // Only show error if not logging out intentionally
        if (!adminAuthService.isLoggingOut.value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Get.offAllNamed(AppRoutes.adminLogin);
            ToastService.showError(
              'You do not have admin privileges. Please login as admin.',
            );
          });
        } else {
          // Just redirect without error
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Get.offAllNamed(AppRoutes.adminLogin);
          });
        }

        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
    });
  }
}
