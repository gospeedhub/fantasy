import 'package:flutter/material.dart';

import '../../models/account_restriction_details.dart';
import '../../widgets/account_restriction_panel.dart';

/// Full-screen account restriction (mobile); same content as the web dialog.
class AccountRestrictionScreen extends StatelessWidget {
  const AccountRestrictionScreen({
    super.key,
    required this.details,
    required this.onBackToLogin,
  });

  final AccountRestrictionDetails details;
  final VoidCallback onBackToLogin;

  @override
  Widget build(BuildContext context) {
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          onBackToLogin();
        }
      },
      child: Scaffold(
        backgroundColor: scaffoldBg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AccountRestrictionPanel(
                  details: details,
                  onBackToLogin: onBackToLogin,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
