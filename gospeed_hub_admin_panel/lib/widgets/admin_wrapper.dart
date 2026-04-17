import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
    
    // Explicitly listen to admin status changes to trigger redirects
    ever(_adminAuthService.isAdmin, (_) => _onAuthResolved(_adminAuthService.isInitialized.value));
    ever(_adminAuthService.isLoggingOut, (_) => _onAuthResolved(_adminAuthService.isInitialized.value));
    
    // Explicitly check current state in case it's already initialized
    // (Common during registration transitions)
    if (_adminAuthService.isInitialized.value) {
      _onAuthResolved(true);
    }
  }

  void _onAuthResolved(bool initialized) {
    if (!initialized) return;
    
    // Check if we are in registration mode
    final isEnrolling = _adminAuthService.isEnrollmentInProgress.value;
    
    if (isEnrolling) {
      // During registration, wait for the process to complete
      return;
    }
    
    if (!_adminAuthService.isAdmin.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Only redirect if we are not already on the login page
        if (Get.currentRoute != AppRoutes.adminLogin) {
          // Show unified toast for all session ends
          ToastService.showError('Your session has expired. Please log in again.');
          
          // Force navigate to login
          Get.offAllNamed(AppRoutes.adminLogin);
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
