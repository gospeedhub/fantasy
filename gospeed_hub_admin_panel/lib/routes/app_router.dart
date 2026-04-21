import 'package:get/get.dart';
import '../screens/admin/auth/admin_login_screen.dart';
import '../screens/admin/auth/admin_register_screen.dart';
import '../screens/admin/auth/admin_reset_password_screen.dart';
import '../widgets/admin_wrapper.dart';
import '../screens/auth/admin_auth_bridge_screen.dart';

class AppRoutes {
  // Admin Routes
  static const adminLogin = '/';
  static const adminRegister = '/register';
  static const adminResetPassword = '/reset-password';
  static const adminDashboard = '/dashboard';
  static const portalSwitch = '/portal-switch';

  static final routes = [
    // Admin Routes
    GetPage(name: adminLogin, page: () => const AdminLoginScreen()),
    GetPage(name: adminRegister, page: () => const AdminRegisterScreen()),
    GetPage(
      name: adminResetPassword,
      page: () => const AdminResetPasswordScreen(),
    ),
    GetPage(name: adminDashboard, page: () => const AdminWrapper()),
    GetPage(name: portalSwitch, page: () => const AdminAuthBridgeScreen()),
  ];
}
