import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/link.dart';
import 'package:url_launcher/url_launcher.dart';
import 'social_links_widget.dart';

/// Reusable Legal Links widget for Privacy Policy and Terms of Service.
class LegalLinksWidget extends StatelessWidget {
  final bool isAuthScreen;
  final bool isWebFooter;

  const LegalLinksWidget({
    super.key,
    this.isAuthScreen = false,
    this.isWebFooter = false,
  });

  static const String privacyPolicyUrl = "https://gospeedhub.com/privacy/";
  static const String termsOfServiceUrl =
      "https://gospeedhub.com/terms-of-service/";

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(
      uri,
      mode: LaunchMode.inAppBrowserView,
      webOnlyWindowName: '_blank',
    )) {
      debugPrint('Could not launch $url');
    }
  }

  Widget _buildLegalLink({
    required String label,
    required String url,
    required TextStyle style,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 8),
    bool useTextButton = true,
  }) {
    Widget buildAction(FollowLink? onTap) {
      if (!useTextButton) {
        return InkWell(
          onTap: onTap,
          child: Text(label, style: style),
        );
      }

      return TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: padding,
          minimumSize: Size.zero,
        ),
        child: Text(label, style: style),
      );
    }

    if (kIsWeb) {
      return Link(
        uri: Uri.parse(url),
        target: LinkTarget.blank,
        builder: (context, followLink) => buildAction(followLink),
      );
    }

    return buildAction(() => _launchUrl(url));
  }

  @override
  Widget build(BuildContext context) {
    if (isAuthScreen) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              "By continuing, you agree to our ",
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
              textAlign: TextAlign.center,
            ),
            _buildLegalLink(
              label: "Privacy Policy",
              url: privacyPolicyUrl,
              useTextButton: false,
              style: const TextStyle(
                color: Color(0xFF1E3A8A), // App Primary Blue
                fontSize: 13,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
            Text(
              " and ",
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
            _buildLegalLink(
              label: "Terms of Service",
              url: termsOfServiceUrl,
              useTextButton: false,
              style: const TextStyle(
                color: Color(0xFF1E3A8A),
                fontSize: 13,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
            Text(".", style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          ],
        ),
      );
    }

    // Default: Profile or Web Footer style (Clean Links)
    if (isWebFooter) {
      final isMobile = MediaQuery.of(context).size.width < 800;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        width: double.infinity,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Flex(
              direction: isMobile ? Axis.vertical : Axis.horizontal,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: isMobile
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: isMobile
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundImage: AssetImage('lib/assets/applogo/icon.png'),
                      backgroundColor: Colors.transparent,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Copyright © ${DateTime.now().year}. GoSpeed Hub. GoSpeed Hub is\na trade name for iFem Wireless, Inc. All Rights\nReserved.",
                      textAlign: isMobile ? TextAlign.center : TextAlign.left,
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildLegalLink(
                          label: "Privacy Policy",
                          url: privacyPolicyUrl,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        Text(
                          " • ",
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        _buildLegalLink(
                          label: "Terms of Service",
                          url: termsOfServiceUrl,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (isMobile) const SizedBox(height: 32),
                const SocialLinksWidget(isNav: false),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildLegalLink(
            label: "Privacy Policy",
            url: privacyPolicyUrl,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
          Text(
            " • ",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
          _buildLegalLink(
            label: "Terms of Service",
            url: termsOfServiceUrl,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
    );
  }
}
