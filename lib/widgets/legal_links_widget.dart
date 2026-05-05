import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'social_links_widget.dart';

/// Reusable Legal Links widget for Privacy Policy and Terms of Service.
class LegalLinksWidget extends StatelessWidget {
  final bool isAuthScreen;
  final bool isWebFooter;

  const LegalLinksWidget({
    Key? key,
    this.isAuthScreen = false,
    this.isWebFooter = false,
  }) : super(key: key);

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
            InkWell(
              onTap: () => _launchUrl(privacyPolicyUrl),
              child: const Text(
                "Privacy Policy",
                style: TextStyle(
                  color: Color(0xFF1E3A8A), // App Primary Blue
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Text(
              " and ",
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
            InkWell(
              onTap: () => _launchUrl(termsOfServiceUrl),
              child: const Text(
                "Terms of Service",
                style: TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                ),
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
                        ).colorScheme.onSurfaceVariant.withOpacity(0.7),
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _launchUrl(privacyPolicyUrl),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                          ),
                          child: Text(
                            "Privacy Policy",
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                            ),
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
                        TextButton(
                          onPressed: () => _launchUrl(termsOfServiceUrl),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                          ),
                          child: Text(
                            "Terms of Service",
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                            ),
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
          TextButton(
            onPressed: () => _launchUrl(privacyPolicyUrl),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
            ),
            child: Text(
              "Privacy Policy",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          Text(
            " • ",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
          TextButton(
            onPressed: () => _launchUrl(termsOfServiceUrl),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
            ),
            child: Text(
              "Terms of Service",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
