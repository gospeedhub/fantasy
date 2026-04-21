import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';

class AuthBridgeScreen extends StatefulWidget {
  const AuthBridgeScreen({super.key});

  @override
  State<AuthBridgeScreen> createState() => _AuthBridgeScreenState();
}

class _AuthBridgeScreenState extends State<AuthBridgeScreen> {
  @override
  void initState() {
    super.initState();
    _handleSSO();
  }

  Future<void> _handleSSO() async {
    final ticketId = Get.parameters['ticket'];
    final redirect = Get.parameters['redirect'] ?? AppRoutes.home;

    try {
      // 1. SECURITY KILL-SWITCH: Clear any existing session before starting sync
      await FirebaseAuth.instance.signOut();

      if (ticketId == null || ticketId.isEmpty) {
        Get.find<ToastService>().error('Failed to switch portal');
        Get.offAllNamed(AppRoutes.landing);
        return;
      }

      final authService = Get.find<AuthService>();
      final success = await authService.consumeTicket(ticketId);

      if (success) {
        Get.offAllNamed(redirect);
      } else {
        // 2. If sync fails, ensure we are signed out before redirecting
        await FirebaseAuth.instance.signOut();
        Get.find<ToastService>().error('Failed to switch portal');
        Get.offAllNamed(AppRoutes.landing);
      }
    } catch (e) {
      print('Main AuthBridge Error: $e');
      await FirebaseAuth.instance.signOut();
      Get.find<ToastService>().error('Failed to switch portal');
      Get.offAllNamed(AppRoutes.landing);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    backgroundColor: AppTheme.accentColor.withOpacity(0.1),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.accentColor,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    minHeight: 6,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Switching to User Portal...',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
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
