import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../services/admin/admin_auth_service.dart';
import '../../../services/toast_service.dart';
import '../../../widgets/shared/custom_button.dart';
import '../../../routes/app_router.dart';

class AdminResetPasswordScreen extends StatefulWidget {
  const AdminResetPasswordScreen({super.key});

  @override
  State<AdminResetPasswordScreen> createState() =>
      _AdminResetPasswordScreenState();
}

class _AdminResetPasswordScreenState extends State<AdminResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _adminAuthService = Get.find<AdminAuthService>();

  bool _isLoading = true;
  bool _isVerifying = true;
  bool _tokenValid = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  late String _email;
  late String _token;

  @override
  void initState() {
    super.initState();
    _email = Get.parameters['resetEmail'] ?? '';
    _token = Get.parameters['resetToken'] ?? '';
    _verifyToken();
  }

  Future<void> _verifyToken() async {
    if (_email.isEmpty || _token.isEmpty) {
      setState(() {
        _isVerifying = false;
        _tokenValid = false;
        _isLoading = false;
      });
      return;
    }

    final isValid = await _adminAuthService.verifyPasswordResetToken(
      _email,
      _token,
    );

    if (mounted) {
      setState(() {
        _isVerifying = false;
        _tokenValid = isValid;
        _isLoading = false;
      });

      if (!isValid) {
        ToastService.showError(
          'Invalid or expired reset link. Please request a new one.',
        );
      }
    }
  }

  Future<void> _handleReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final success = await _adminAuthService.resetPassword(
        _email,
        _passwordController.text,
      );

      if (success && mounted) {
        Get.offAllNamed(AppRoutes.adminLogin);
      }
    } catch (e) {
      // Error handled by service
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Center(
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(24),
          child: _buildContent(),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isVerifying) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            'Verifying reset link...',
            style: TextStyle(color: Colors.black54),
          ),
        ],
      );
    }

    if (!_tokenValid) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          const Text(
            'Invalid Link',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'This password reset link is invalid or has expired.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: 'Back to Login',
            onPressed: () => Get.offAllNamed(AppRoutes.adminLogin),
          ),
        ],
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Reset Password',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Enter a new password for $_email',
            style: const TextStyle(color: Colors.black54),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'New Password',
              prefixIcon: const Icon(Icons.lock_outlined),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty)
                return 'Please enter a password';
              if (value.length < 6)
                return 'Password must be at least 6 characters';
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: 'Confirm Password',
              prefixIcon: const Icon(Icons.lock_reset_outlined),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility
                      : Icons.visibility_off,
                ),
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            validator: (value) {
              if (value != _passwordController.text)
                return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 32),
          CustomButton(
            text: 'Update Password',
            onPressed: _isLoading ? null : _handleReset,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
