import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';

/// Team card widget that shows different states based on team status
class TeamCard extends StatelessWidget {
  final Map<String, dynamic> teamConfig;
  final VoidCallback? onManageTeam;
  final VoidCallback? onContinueDraft;
  final VoidCallback? onStartDraft;

  const TeamCard({
    super.key,
    required this.teamConfig,
    this.onManageTeam,
    this.onContinueDraft,
    this.onStartDraft,
  });

  @override
  Widget build(BuildContext context) {
    // Don't show card if team is complete
    if (teamConfig['showCard'] == false) {
      return const SizedBox.shrink();
    }

    final color = _getColorFromString(
      teamConfig['color']?.toString() ?? 'purple',
    );
    final title = teamConfig['title']?.toString() ?? 'Team Management';
    final subtitle = teamConfig['subtitle']?.toString() ?? 'Manage your team';
    final icon = _getIconFromString(teamConfig['icon']?.toString() ?? 'edit');
    final buttonText = teamConfig['buttonText']?.toString() ?? 'Start';
    final action = teamConfig['action']?.toString() ?? 'start_draft';

    return Container(
      padding: Responsive.responsivePadding(context),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(
              Responsive.isMobile(context) ? 10.0 : Responsive.isTablet(context) ? 12.0 : 14.0,
            ),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 28.0 : 32.0,
            ),
          ),
          SizedBox(width: Responsive.isMobile(context) ? 14.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(context, mobile: 16, tablet: 17, desktop: 18),
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                SizedBox(height: Responsive.isMobile(context) ? 4.0 : Responsive.isTablet(context) ? 6.0 : 8.0),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: Responsive.isMobile(context) ? 10.0 : Responsive.isTablet(context) ? 12.0 : 16.0),
          ElevatedButton(
            onPressed: () => _handleButtonPress(action),
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              padding: EdgeInsets.symmetric(
                horizontal: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
                vertical: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 14.0 : 16.0,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              buttonText,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleButtonPress(String action) {
    switch (action) {
      case 'manage':
        onManageTeam?.call();
        break;
      case 'continue_draft':
        onContinueDraft?.call();
        break;
      case 'start_draft':
        onStartDraft?.call();
        break;
    }
  }

  Color _getColorFromString(String colorString) {
    switch (colorString.toLowerCase()) {
      case 'green':
        return Colors.green;
      case 'orange':
        return Colors.orange;
      case 'purple':
        return Colors.purple;
      case 'blue':
        return Colors.blue;
      case 'red':
        return Colors.red;
      case 'indigo':
        return Colors.indigo;
      case 'teal':
        return Colors.teal;
      case 'amber':
        return Colors.amber;
      default:
        return Colors.purple;
    }
  }

  IconData _getIconFromString(String iconString) {
    switch (iconString.toLowerCase()) {
      case 'settings':
        return Icons.settings;
      case 'edit':
        return Icons.edit;
      case 'sports_soccer':
        return Icons.sports_soccer;
      case 'analytics':
        return Icons.analytics;
      case 'live_tv':
        return Icons.live_tv;
      case 'table_chart':
        return Icons.table_chart;
      default:
        return Icons.edit;
    }
  }
}
