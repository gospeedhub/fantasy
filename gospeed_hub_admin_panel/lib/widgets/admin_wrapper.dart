import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/admin/admin_auth_service.dart';
import '../services/admin/admin_services_init.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../widgets/admin/change_password_form.dart';
import '../routes/app_router.dart';
import '../services/toast_service.dart';

/// Admin wrapper that resolves auth state and routes accordingly
class AdminWrapper extends StatefulWidget {
  const AdminWrapper({super.key});

  @override
  State<AdminWrapper> createState() => _AdminWrapperState();
}

class _AdminWrapperState extends State<AdminWrapper> {
  late final AdminAuthService _adminAuthService;

  @override
  void initState() {
    super.initState();
    initializeAdminServices();

    try {
      _adminAuthService = Get.find<AdminAuthService>();
    } catch (_) {
      _adminAuthService = Get.put(AdminAuthService(), permanent: true);
    }

    ever(_adminAuthService.isInitialized, _onAuthResolved);
  }

  void _onAuthResolved(bool initialized) {
    if (!initialized) return;
    if (!_adminAuthService.isAdmin.value) {
      final loggingOut = _adminAuthService.isLoggingOut.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.offAllNamed(AppRoutes.adminLogin);
        if (!loggingOut) {
          ToastService.showError(
            'You do not have admin privileges. Please login as admin.',
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (!_adminAuthService.isInitialized.value) {
        return const Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Checking session...', style: TextStyle(color: Colors.grey)),
              ],
            ),
          ),
        );
      }

      if (_adminAuthService.isAdmin.value) {
        if (_adminAuthService.currentAdmin.value?.mustChangePassword == true) {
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
      }

      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    });
  }
}
