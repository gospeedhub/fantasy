import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../theme/theme.dart';

class SocialLinksWidget extends StatelessWidget {
  final bool isNav;

  const SocialLinksWidget({Key? key, this.isNav = false}) : super(key: key);

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    )) {
      debugPrint('Could not launch $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SocialIconBtn(
          icon: FontAwesomeIcons.facebookF,
          url: AppConfig.facebookUrl,
          onTap: () => _launchUrl(AppConfig.facebookUrl),
          isNav: isNav,
        ),
        const SizedBox(width: 8),
        _SocialIconBtn(
          icon: FontAwesomeIcons.xTwitter,
          url: AppConfig.twitterUrl,
          onTap: () => _launchUrl(AppConfig.twitterUrl),
          isNav: isNav,
        ),
        const SizedBox(width: 8),
        _SocialIconBtn(
          icon: FontAwesomeIcons.instagram,
          url: AppConfig.instagramUrl,
          onTap: () => _launchUrl(AppConfig.instagramUrl),
          isNav: isNav,
        ),
        const SizedBox(width: 8),
        _SocialIconBtn(
          icon: FontAwesomeIcons.youtube,
          url: AppConfig.youtubeUrl,
          onTap: () => _launchUrl(AppConfig.youtubeUrl),
          isNav: isNav,
        ),
        const SizedBox(width: 8),
        _SocialIconBtn(
          icon: FontAwesomeIcons.linkedinIn,
          url: AppConfig.linkedinUrl,
          onTap: () => _launchUrl(AppConfig.linkedinUrl),
          isNav: isNav,
        ),
        const SizedBox(width: 8),
        _SocialIconBtn(
          icon: FontAwesomeIcons.tiktok,
          url: AppConfig.tiktokUrl,
          onTap: () => _launchUrl(AppConfig.tiktokUrl),
          isNav: isNav,
        ),
      ],
    );
  }
}

class _SocialIconBtn extends StatefulWidget {
  final IconData icon;
  final String url;
  final VoidCallback onTap;
  final bool isNav;

  const _SocialIconBtn({
    required this.icon,
    required this.url,
    required this.onTap,
    required this.isNav,
  });

  @override
  State<_SocialIconBtn> createState() => _SocialIconBtnState();
}

class _SocialIconBtnState extends State<_SocialIconBtn> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _isHovered 
        ? AppTheme.accentColor 
        : Theme.of(context).colorScheme.onSurface.withOpacity(widget.isNav ? 0.8 : 0.6);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(8),
          transform: Matrix4.translationValues(0, _isHovered ? -2 : 0, 0),
          child: FaIcon(
            widget.icon,
            size: widget.isNav ? 16 : 18,
            color: color,
          ),
        ),
      ),
    );
  }
}
