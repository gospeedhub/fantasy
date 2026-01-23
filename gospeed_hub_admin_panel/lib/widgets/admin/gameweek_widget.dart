import 'package:flutter/material.dart';
import '../../models/admin/analytics_model.dart';
import '../../utils/responsive.dart';

/// Widget displaying current gameweek information
class GameweekWidget extends StatelessWidget {
  final GameweekInfo gameweekInfo;

  const GameweekWidget({
    super.key,
    required this.gameweekInfo,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(gameweekInfo.status);
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current Gameweek',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        'GW ${gameweekInfo.gameweek}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        gameweekInfo.season,
                        style: TextStyle(
                          fontSize: 20,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  gameweekInfo.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final spacing = Responsive.isMobile(context) ? 8.0 : 16.0;
              return Row(
                children: [
                  Expanded(
                    child: _buildStatItem(
                      context,
                      'Teams',
                      gameweekInfo.totalTeams > 0 
                          ? gameweekInfo.totalTeams.toString() 
                          : '0',
                      Icons.people,
                    ),
                  ),
                  SizedBox(width: spacing),
                  Expanded(
                    child: _buildStatItem(
                      context,
                      'Avg Points',
                      gameweekInfo.averagePoints.toStringAsFixed(1),
                      Icons.trending_up,
                    ),
                  ),
                  SizedBox(width: spacing),
                  Expanded(
                    child: _buildStatItem(
                      context,
                      'Participation',
                      '${gameweekInfo.participationRate}%',
                      Icons.person_add,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value, IconData icon) {
    final labelFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 14,
      tablet: 16,
      desktop: 18,
    );
    final valueFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 18,
      tablet: 20,
      desktop: 24,
    );
    final iconSize = Responsive.isMobile(context) ? 16.0 : 20.0;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: iconSize, color: Colors.grey[600]),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: labelFontSize,
                  color: Colors.grey[600],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: valueFontSize,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'completed':
        return Colors.blue;
      case 'upcoming':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }
}

