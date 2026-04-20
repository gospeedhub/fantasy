import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Reusable Legal Links widget for Privacy Policy and Terms of Service.
class LegalLinksWidget extends StatelessWidget {
  final bool isAuthScreen;
  final bool isWebFooter;

  const LegalLinksWidget({
    Key? key,
    this.isAuthScreen = false,
    this.isWebFooter = false,
  }) : super(key: key);

  static const String privacyPolicyUrl =
      "https://gospeedhub.com/blogs/privacy/";
  static const String termsOfServiceUrl =
      "https://gospeedhub.com/blogs/terms-of-service/";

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
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isWebFooter ? 24.0 : 16.0),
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
