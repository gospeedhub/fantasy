import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/account_restriction_details.dart';
import '../theme/theme.dart';

const _supportEmail = 'gospeedhub@gmail.com';

/// Rich card UI for banned vs suspended accounts (mockup-aligned).
class AccountRestrictionPanel extends StatelessWidget {
  const AccountRestrictionPanel({
    super.key,
    required this.details,
    required this.onBackToLogin,
  });

  final AccountRestrictionDetails details;
  final VoidCallback onBackToLogin;

  Future<void> _launchMailto() async {
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      queryParameters: const {'subject': 'Account Access Support'},
    );
    final ok = await launchUrl(uri);
    if (!ok) {
      debugPrint('AccountRestrictionPanel: could not launch mailto');
    }
  }

  List<InlineSpan> _buildSupportInlineSpans({
    required BuildContext context,
    required String message,
    required TextStyle baseStyle,
    required Color accentLink,
  }) {
    final index = message.indexOf(_supportEmail);
    if (index < 0) {
      return [TextSpan(text: message)];
    }

    final before = message.substring(0, index);
    final after = message.substring(index + _supportEmail.length);

    return [
      TextSpan(text: before),
      TextSpan(
        text: _supportEmail,
        style: baseStyle.copyWith(
          color: accentLink,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
        ),
        recognizer: TapGestureRecognizer()..onTap = _launchMailto,
      ),
      TextSpan(text: after),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isBanned = details.isBanned;

    final chipBg =
        isBanned ? cs.errorContainer : const Color(0xFFFFF3CD);
    final chipFg =
        isBanned ? cs.onErrorContainer : const Color(0xFF856404);
    final warningRed = cs.error;
    final iconBg = warningRed.withValues(
      alpha: isBanned
          ? (isDark ? 0.24 : 0.14)
          : (isDark ? 0.18 : 0.1),
    );
    final iconBorder = warningRed.withValues(
      alpha: isBanned
          ? (isDark ? 0.65 : 0.55)
          : (isDark ? 0.45 : 0.4),
    );
    final onIcon = warningRed;
    final cardBg = AppTheme.getSurfaceColor(context);
    final borderColor = isDark ? cs.outline : const Color(0xFFE0E0E0);
    final titleColor = AppTheme.getOnSurfaceColor(context);
    final bodyColor = AppTheme.getOnSurfaceVariantColor(context);
    final accentLink = isDark ? AppTheme.darkAccentColor : AppTheme.accentColor;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor.withValues(alpha: isDark ? 0.9 : 1)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isBanned ? 'Blocked' : 'Suspended — temporary',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: chipFg,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: iconBorder, width: 1.5),
                ),
                child: Icon(
                  isBanned ? Icons.block : Icons.priority_high_rounded,
                  color: onIcon,
                  size: 34,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                isBanned
                    ? 'Account blocked'
                    : 'Account suspended',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText.rich(
                TextSpan(
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: bodyColor,
                    height: 1.45,
                  ),
                  children: _buildSupportInlineSpans(
                    context: context,
                    message: details.summaryMessage,
                    baseStyle: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: bodyColor,
                      height: 1.45,
                    ),
                    accentLink: accentLink,
                  ),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _MetaBlock(details: details),
              const SizedBox(height: 18),
              TextButton(
                onPressed: onBackToLogin,
                child: Text(
                  '← Back to login',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: accentLink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaBlock extends StatelessWidget {
  const _MetaBlock({required this.details});

  final AccountRestrictionDetails details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final metaBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : AppTheme.surfaceSoft;
    final dividerColor =
        theme.dividerTheme.color ??
        (isDark ? const Color(0xFF424242) : const Color(0xFFE0E0E0));
    final labelColor = AppTheme.getOnSurfaceVariantColor(context);
    final valueColor = AppTheme.getOnSurfaceColor(context);

    final rows = <MapEntry<String, String>>[];

    if (details.isSuspended) {
      if (details.suspendedOnDisplay != null) {
        rows.add(MapEntry('Suspended on', details.suspendedOnDisplay!));
      }
      if (details.liftsOnDisplay != null) {
        rows.add(MapEntry('Lifts on', details.liftsOnDisplay!));
      }
    } else {
      if (details.bannedOnDisplay != null) {
        rows.add(MapEntry('Blocked on', details.bannedOnDisplay!));
      }
    }

    if (details.reason != null && details.reason!.isNotEmpty) {
      rows.add(MapEntry('Reason', details.reason!));
    }

    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: metaBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dividerColor.withValues(alpha: isDark ? 0.5 : 0.65),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: dividerColor,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      rows[i].key,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: labelColor,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      rows[i].value,
                      textAlign: TextAlign.right,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: valueColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
