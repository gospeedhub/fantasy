import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/firebase_standings_controller.dart';
import '../utils/network_config.dart';
import '../utils/responsive.dart';

/// Animated standings table row with original design
class AnimatedStandingsRow extends StatefulWidget {
  final TeamStanding standing;
  final int index;

  const AnimatedStandingsRow({
    Key? key,
    required this.standing,
    required this.index,
  }) : super(key: key);

  @override
  State<AnimatedStandingsRow> createState() => _AnimatedStandingsRowState();
}

class _AnimatedStandingsRowState extends State<AnimatedStandingsRow>
    with TickerProviderStateMixin {
  late AnimationController _positionAnimationController;
  late AnimationController _highlightAnimationController;
  late Animation<double> _positionAnimation;
  late Animation<Color?> _highlightAnimation;

  bool _wasPositionChanged = false;
  bool _wasPointsChanged = false;
  bool _wasGoalsChanged = false;

  @override
  void initState() {
    super.initState();

    _positionAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _highlightAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _positionAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _positionAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    _highlightAnimation =
        ColorTween(
          begin: Colors.transparent,
          end: Colors.green.withOpacity(0.3),
        ).animate(
          CurvedAnimation(
            parent: _highlightAnimationController,
            curve: Curves.easeInOut,
          ),
        );
  }

  @override
  void didUpdateWidget(AnimatedStandingsRow oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Check for changes
    _wasPositionChanged = widget.standing.positionChanged;
    _wasPointsChanged = widget.standing.pointsChanged;
    _wasGoalsChanged = widget.standing.goalsChanged;

    // Trigger animations based on changes
    if (_wasPositionChanged) {
      _positionAnimationController.forward().then((_) {
        _positionAnimationController.reverse();
      });
    }

    if (_wasPointsChanged || _wasGoalsChanged) {
      _highlightAnimationController.forward().then((_) {
        _highlightAnimationController.reverse();
      });
    }
  }

  @override
  void dispose() {
    _positionAnimationController.dispose();
    _highlightAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEven = widget.index % 2 == 0;
    final positionColor = _getPositionColor(widget.standing.position);

    return AnimatedBuilder(
      animation: Listenable.merge([_positionAnimation, _highlightAnimation]),
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            color:
                _highlightAnimation.value ??
                (isEven
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context).colorScheme.surface),
            border: Border(
              bottom: BorderSide(
                color: Theme.of(context).colorScheme.outline,
                width: 0.5,
              ),
            ),
          ),
          child: Transform.translate(
            offset: Offset(
              _wasPositionChanged ? (_positionAnimation.value - 0.5) * 10 : 0,
              0,
            ),
            child: _buildRowContent(positionColor),
          ),
        );
      },
    );
  }

  Widget _buildRowContent(Color positionColor) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: Responsive.isTablet(context) ? 8 : 12,
      ),
      child: Row(
        children: [
          // Position with change indicator
          SizedBox(
            width: 50,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: positionColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: positionColor.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${widget.standing.position}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: positionColor,
                    ),
                  ),
                  if (_wasPositionChanged) ...[
                    const SizedBox(width: 2),
                    Icon(
                      widget.standing.position <
                              widget.standing.previousPosition
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 12,
                      color:
                          widget.standing.position <
                              widget.standing.previousPosition
                          ? Colors.green
                          : Colors.red,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Team
          SizedBox(
            width: 200,
            child: Row(
              children: [
                // Team logo
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surface.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: widget.standing.teamLogoUrl.isNotEmpty
                        ? Image.network(
                            '${NetworkConfig.backendUrl}${widget.standing.teamLogoUrl}',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.sports_soccer,
                                size: 16,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              );
                            },
                          )
                        : Icon(
                            Icons.sports_soccer,
                            size: 16,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                  ),
                ),
                const SizedBox(width: 8),

                // Team name
                Expanded(
                  child: Text(
                    widget.standing.teamName,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Stats
          SizedBox(
            width: 30,
            child: _buildStatText('${widget.standing.played}'),
          ),
          SizedBox(width: 30, child: _buildStatText('${widget.standing.won}')),
          SizedBox(
            width: 30,
            child: _buildStatText('${widget.standing.drawn}'),
          ),
          SizedBox(width: 30, child: _buildStatText('${widget.standing.lost}')),
          SizedBox(
            width: 35,
            child: _buildStatText('${widget.standing.goalsFor}'),
          ),
          SizedBox(
            width: 35,
            child: _buildStatText('${widget.standing.goalsAgainst}'),
          ),
          SizedBox(
            width: 40,
            child: _buildStatText(
              '${widget.standing.goalDifference >= 0 ? '+' : ''}${widget.standing.goalDifference}',
            ),
          ),
          SizedBox(
            width: 40,
            child: _buildStatText('${widget.standing.points}', isPoints: true),
          ),

          // Form
          SizedBox(width: 110, child: _buildFormDisplay(widget.standing.form)),
        ],
      ),
    );
  }

  Widget _buildStatText(String text, {bool isPoints = false}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: isPoints ? FontWeight.bold : FontWeight.normal,
        color: isPoints
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.onSurface,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildFormDisplay(String form) {
    if (form.isEmpty) {
      return Text(
        '-',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[400]
              : Colors.grey,
        ),
        textAlign: TextAlign.center,
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: form.split('').map((char) {
        final color = _getFormColor(char);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Text(
            char,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        );
      }).toList(),
    );
  }

  Color _getPositionColor(int position) {
    if (position <= 4) {
      return Colors.blue; // Champions League
    } else if (position <= 6) {
      return Colors.purple; // Europa League
    } else if (position == 7) {
      return Colors.teal; // Conference League
    } else if (position >= 18) {
      return Colors.red; // Relegation zone
    } else {
      return Colors.grey; // Mid-table
    }
  }

  Color _getFormColor(String formChar) {
    switch (formChar) {
      case 'W':
        return Colors.green;
      case 'D':
        return Colors.orange;
      case 'L':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

/// Real-time standings table with original design
class RealTimeStandingsTable extends StatelessWidget {
  const RealTimeStandingsTable({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<FirebaseStandingsController>();

    return Obx(() {
      if (!controller.isInitialized) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.standings.isEmpty) {
        return const Center(child: Text('No standings data available'));
      }

      return _buildTable(controller.standings);
    });
  }

  Widget _buildTable(List<TeamStanding> standings) {
    return Builder(
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 750, // Fixed width to ensure all columns are visible
                child: Column(
                  children: [
                    _buildTableHeader(),
                    // Remove Expanded to allow the list to take its natural height
                    // This enables the table to be part of a larger scrollable page
                    ListView.builder(
                      shrinkWrap: true, // efficient for ~20 items
                      physics:
                          const NeverScrollableScrollPhysics(), // defer scrolling to parent
                      itemCount: standings.length,
                      itemBuilder: (context, index) {
                        final standing = standings[index];
                        return AnimatedStandingsRow(
                          key: ValueKey(
                            '${standing.teamId}_${standing.position}',
                          ),
                          standing: standing,
                          index: index,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            // Scroll indicator
            Positioned(
              right: 8,
              top: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[700]!.withOpacity(0.8)
                      : Colors.grey[600]!.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.swipe_left, color: Colors.white, size: 12),
                    SizedBox(width: 4),
                    Text(
                      'Swipe',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return Builder(
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[800]
              : Colors.grey[50],
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
          ),
          border: Border(
            bottom: BorderSide(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey[600]!
                  : Colors.grey[200]!,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: Responsive.isTablet(context) ? 8 : 12,
          ),
          child: Row(
            children: [
              SizedBox(width: 50, child: _buildHeaderText('Pos')),
              const SizedBox(width: 8),
              SizedBox(width: 200, child: _buildHeaderText('Team')),
              const SizedBox(width: 8),
              SizedBox(width: 30, child: _buildHeaderText('P')),
              SizedBox(width: 30, child: _buildHeaderText('W')),
              SizedBox(width: 30, child: _buildHeaderText('D')),
              SizedBox(width: 30, child: _buildHeaderText('L')),
              SizedBox(width: 35, child: _buildHeaderText('GF')),
              SizedBox(width: 35, child: _buildHeaderText('GA')),
              SizedBox(width: 40, child: _buildHeaderText('GD')),
              SizedBox(width: 40, child: _buildHeaderText('Pts')),
              SizedBox(width: 110, child: _buildHeaderText('Form')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderText(String text) {
    return Builder(
      builder: (context) => Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey[400]
              : Colors.grey,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Connection status indicator
class ConnectionStatusIndicator extends StatelessWidget {
  const ConnectionStatusIndicator({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<FirebaseStandingsController>();

    return Obx(() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: controller.isConnected
              ? Colors.green.shade100
              : Colors.red.shade100,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: controller.isConnected ? Colors.green : Colors.red,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: controller.isConnected ? Colors.green : Colors.red,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              controller.getConnectionStatus(),
              style: TextStyle(
                fontSize: 12,
                color: controller.isConnected
                    ? Colors.green.shade700
                    : Colors.red.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (controller.isConnected) ...[
              const SizedBox(width: 8),
              Text(
                'Updated ${controller.getFormattedLastUpdate()}',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
            ],
          ],
        ),
      );
    });
  }
}

/// Recent changes indicator
class RecentChangesIndicator extends StatelessWidget {
  const RecentChangesIndicator({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<FirebaseStandingsController>();

    return Obx(() {
      if (controller.recentChanges.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Changes',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade700,
              ),
            ),
            const SizedBox(height: 4),
            ...controller.recentChanges.take(3).map((change) {
              final standing = controller.getTeamStanding(change.teamId);
              return Text(
                '${standing?.teamName ?? 'Team ${change.teamId}'} moved ${change.changeType} to position ${change.newPosition}',
                style: TextStyle(fontSize: 10, color: Colors.blue.shade600),
              );
            }).toList(),
          ],
        ),
      );
    });
  }
}
