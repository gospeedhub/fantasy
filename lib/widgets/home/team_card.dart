import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () => _handleButtonPress(action),
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              buttonText,
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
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
