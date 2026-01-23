import 'package:get/get.dart';
import '../screens/admin/auth/admin_login_screen.dart';
import '../screens/admin/auth/admin_register_screen.dart';
import '../screens/admin/auth/admin_reset_password_screen.dart';
import '../widgets/admin_wrapper.dart';

class AppRoutes {
  // Admin Routes
  static const adminLogin = '/admin/login';
  static const adminRegister = '/admin/register';
  static const adminResetPassword = '/admin/reset-password';
  static const adminDashboard = '/admin/dashboard';

  static final routes = [
    // Admin Routes
    GetPage(name: adminLogin, page: () => const AdminLoginScreen()),
    GetPage(name: adminRegister, page: () => const AdminRegisterScreen()),
    GetPage(
      name: adminResetPassword,
      page: () => const AdminResetPasswordScreen(),
    ),
    GetPage(name: adminDashboard, page: () => const AdminWrapper()),
  ];
}
