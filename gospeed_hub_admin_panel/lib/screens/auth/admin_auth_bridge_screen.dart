import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/responsive.dart';
import '../../services/admin/admin_auth_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';

class AdminAuthBridgeScreen extends StatefulWidget {
  const AdminAuthBridgeScreen({super.key});

  @override
  State<AdminAuthBridgeScreen> createState() => _AdminAuthBridgeScreenState();
}

class _AdminAuthBridgeScreenState extends State<AdminAuthBridgeScreen> {
  @override
  void initState() {
    super.initState();
    _handleSSO();
  }

  Future<void> _handleSSO() async {
    final ticketId = Get.parameters['ticket'];
    final redirect = Get.parameters['redirect'] ?? AppRoutes.adminDashboard;

    try {
      // 1. SECURITY KILL-SWITCH: Clear any existing admin session first
      await FirebaseAuth.instance.signOut();

      if (ticketId == null || ticketId.isEmpty) {
        _handleFailure();
        return;
      }

      final authService = Get.find<AdminAuthService>();
      final success = await authService.consumeTicket(ticketId);

      if (success) {
        Get.offAllNamed(redirect);
      } else {
        await FirebaseAuth.instance.signOut();
        _handleFailure();
      }
    } catch (e) {
      print('Admin AuthBridge Error: $e');
      await FirebaseAuth.instance.signOut();
      _handleFailure();
    }
  }

  void _handleFailure() {
    ToastService.showError('Failed to switch portal');
    // Stay in Admin Panel and go to Admin Login
    Get.offAllNamed(AppRoutes.adminLogin);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
        /// ---------------- SYNC INDICATOR ----------------
            SizedBox(
              width: 200,
              child: Column(
                children: [
                  LinearProgressIndicator(
                    backgroundColor: AppTheme.barcolor.withOpacity(0.1),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.barcolor,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    minHeight: 6,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Switching to Admin Panel...',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.getOnSurfaceVariantColor(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
