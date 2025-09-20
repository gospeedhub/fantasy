import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/team_controller.dart';
import '../models/premier_league_player_model.dart';
import '../models/formation_model.dart';

/// External widget for displaying a custom drawn football pitch with players
class FootballPitchWidget extends StatelessWidget {
  final List<PremierLeaguePlayer> players;
  final Formation? formation;
  final Function(PremierLeaguePlayer)? onPlayerTap;
  final Function(PremierLeaguePlayer)? onPlayerSubstitute;
  final bool showFormationLines;
  final bool interactive;
  final double? height;
  final double? width;

  const FootballPitchWidget({
    super.key,
    required this.players,
    this.formation,
    this.onPlayerTap,
    this.onPlayerSubstitute,
    this.showFormationLines = true,
    this.interactive = true,
    this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate pitch dimensions from constraints or use provided values
        // Add fallback dimensions to prevent zero-size issues
        final screenWidth = MediaQuery.of(context).size.width;
        final fallbackWidth = screenWidth - 32; // Account for padding
        final fallbackHeight = 450.0;

        final pitchWidth =
            width ??
            (constraints.maxWidth > 0 ? constraints.maxWidth : fallbackWidth);
        final pitchHeight =
            height ??
            (constraints.maxHeight > 0
                ? constraints.maxHeight
                : fallbackHeight);

        // Ensure minimum dimensions
        final finalWidth = pitchWidth > 0 ? pitchWidth : fallbackWidth;
        final finalHeight = pitchHeight > 0 ? pitchHeight : fallbackHeight;

        return SizedBox(
          width: finalWidth,
          height: finalHeight,
          child: CustomPaint(
            size: Size(finalWidth, finalHeight),
            painter: PitchPainter(),
            child: Stack(
              children: [
                // Players positioned on pitch using the same coordinate system as drawings
                ..._getPositionedPlayers(finalWidth, finalHeight),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _getPositionedPlayers(double pitchWidth, double pitchHeight) {
    if (players.isEmpty) return [];

    final positionedPlayers = <Widget>[];
    const double playerSize = 75.0; // Player circle size
    const double playerOffset =
        playerSize / 2; // Half the player size for centering

    // Get formation from parameter or team controller
    Formation? currentFormation = formation;
    if (currentFormation == null) {
      try {
        final teamController = Get.find<TeamController>();
        currentFormation = teamController.selectedFormation.value;
      } catch (e) {
        // Fallback to default formation
        currentFormation = Formation(
          id: 'default',
          name: '4-4-2',
          positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
          description: 'Default formation',
        );
      }
    }

    // Get formation positions
    final formationPositions = FormationConfig.getFormationPositions(
      currentFormation?.name ?? '4-4-2',
    );

    // Group players by position
    final gkPlayers = players.where((p) => p.position == 'GK').toList();
    final defPlayers = players.where((p) => p.position == 'DEF').toList();
    final midPlayers = players.where((p) => p.position == 'MID').toList();
    final fwdPlayers = players.where((p) => p.position == 'FWD').toList();

    // Use role-based positioning instead of sequential filling
    for (final formationPos in formationPositions) {
      PremierLeaguePlayer? playerToPlace;

      // Find the appropriate player for this formation position
      switch (formationPos.position) {
        case 'GK':
          if (gkPlayers.isNotEmpty) {
            playerToPlace = gkPlayers.first;
          }
          break;
        case 'LB':
        case 'CB':
        case 'RB':
          // For any defender role, use the next available defender
          if (defPlayers.isNotEmpty) {
            playerToPlace = defPlayers.first;
            defPlayers.removeAt(0); // Remove to avoid duplicate placement
          }
          break;
        case 'LWB':
        case 'RWB':
        case 'LM':
        case 'CM':
        case 'RM':
        case 'CDM':
        case 'CAM':
          // For any midfielder role (including wing-backs), use the next available midfielder
          if (midPlayers.isNotEmpty) {
            playerToPlace = midPlayers.first;
            midPlayers.removeAt(0); // Remove to avoid duplicate placement
          }
          break;
        case 'LW':
        case 'ST':
        case 'RW':
        case 'CF':
          // For any forward role, use the next available forward
          if (fwdPlayers.isNotEmpty) {
            playerToPlace = fwdPlayers.first;
            fwdPlayers.removeAt(0); // Remove to avoid duplicate placement
          }
          break;
      }

      // Only place a player if we found one for this position
      if (playerToPlace != null) {
        positionedPlayers.add(
          Positioned(
            left: formationPos.x * pitchWidth - playerOffset,
            top: formationPos.y * pitchHeight - playerOffset,
            child: SizedBox(
              width: playerSize,
              height: playerSize,
              child: PlayerOnPitchWidget(
                player: playerToPlace,
                onTap: interactive ? onPlayerTap : null,
                onSubstitute: interactive ? onPlayerSubstitute : null,
              ),
            ),
          ),
        );
      }
    }

    return positionedPlayers;
  }
}

/// Custom painter for drawing the football pitch
class PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Draw background
    final backgroundPaint = Paint()
      ..color = Colors.green[700]!
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      backgroundPaint,
    );

    // Draw striped background
    final stripePaint = Paint()
      ..color = Colors.green[600]!
      ..style = PaintingStyle.fill;

    final stripeWidth = size.width / 20;
    for (var i = 0; i < 20; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(i * stripeWidth, 0, stripeWidth, size.height),
        stripePaint,
      );
    }

    // Draw border
    final borderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), borderPaint);

    // Center line
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      borderPaint,
    );

    // Center circle (larger)
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width * 0.15,
      borderPaint,
    );

    // Center dot
    final centerDotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      3,
      centerDotPaint,
    );

    // Penalty areas
    // Top penalty area
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.2, 0, size.width * 0.6, size.height * 0.15),
      borderPaint,
    );

    // Bottom penalty area
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.2,
        size.height * 0.85,
        size.width * 0.6,
        size.height * 0.15,
      ),
      borderPaint,
    );

    // Goal areas
    // Top goal area
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.35, 0, size.width * 0.3, size.height * 0.05),
      borderPaint,
    );

    // Bottom goal area
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.35,
        size.height * 0.95,
        size.width * 0.3,
        size.height * 0.05,
      ),
      borderPaint,
    );

    // Penalty arcs
    final topArcRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.15),
      width: size.width * 0.2,
      height: size.width * 0.2,
    );
    canvas.drawArc(topArcRect, 0, 3.14159, false, borderPaint);

    final bottomArcRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.85),
      width: size.width * 0.2,
      height: size.width * 0.2,
    );
    canvas.drawArc(bottomArcRect, 0, -3.14159, false, borderPaint);

    // Corner arcs
    final cornerRadius = size.width * 0.05;
    // Top left corner
    canvas.drawArc(
      Rect.fromLTWH(
        -cornerRadius,
        -cornerRadius,
        cornerRadius * 2,
        cornerRadius * 2,
      ),
      0,
      3.14159 / 2,
      false,
      borderPaint,
    );
    // Top right corner
    canvas.drawArc(
      Rect.fromLTWH(
        size.width - cornerRadius,
        -cornerRadius,
        cornerRadius * 2,
        cornerRadius * 2,
      ),
      3.14159 / 2,
      3.14159 / 2,
      false,
      borderPaint,
    );
    // Bottom left corner
    canvas.drawArc(
      Rect.fromLTWH(
        -cornerRadius,
        size.height - cornerRadius,
        cornerRadius * 2,
        cornerRadius * 2,
      ),
      -3.14159 / 2,
      3.14159 / 2,
      false,
      borderPaint,
    );
    // Bottom right corner
    canvas.drawArc(
      Rect.fromLTWH(
        size.width - cornerRadius,
        size.height - cornerRadius,
        cornerRadius * 2,
        cornerRadius * 2,
      ),
      3.14159,
      3.14159 / 2,
      false,
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Widget for individual players positioned on the pitch
class PlayerOnPitchWidget extends StatelessWidget {
  final PremierLeaguePlayer player;
  final Function(PremierLeaguePlayer)? onTap;
  final Function(PremierLeaguePlayer)? onSubstitute;

  const PlayerOnPitchWidget({
    super.key,
    required this.player,
    this.onTap,
    this.onSubstitute,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _handlePlayerTap(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Player circle with initials
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: _getPositionColor(player.position),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: const Offset(2, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                player.name.split(' ').map((n) => n[0]).join(''),
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Player name below the circle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              player.name,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Color _getPositionColor(String position) {
    switch (position) {
      case 'GK':
        return Colors.orange;
      case 'DEF':
        return Colors.blue;
      case 'MID':
        return Colors.green;
      case 'FWD':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _handlePlayerTap(BuildContext context) {
    if (onTap != null) {
      onTap!(player);
    } else {
      _showPlayerDetails(context);
    }
  }

  void _showPlayerDetails(BuildContext context) {
    Get.dialog(
      AlertDialog(
        title: Text(player.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Position: ${player.positionDisplay}'),
            Text('Team: ${player.teamName}'),
            Text('Age: ${player.age}'),
            Text('Price: \$${player.price.toStringAsFixed(0)}'),
            Text('Cost: ${player.points} points'),
            Text('Form: ${player.formDisplay}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
          // Substitute button
          ElevatedButton(
            onPressed: () {
              // First dismiss the dialog
              Get.back();
              // Then show substitution dialog
              _showSubstitutionDialog(context, player);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Substitute'),
          ),
          // Remove from team button
          ElevatedButton(
            onPressed: () {
              // First dismiss the dialog
              Get.back();
              // Then remove the player
              Get.find<TeamController>().removePlayer(player.id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showSubstitutionDialog(
    BuildContext context,
    PremierLeaguePlayer startingXIPlayer,
  ) {
    final teamController = Get.find<TeamController>();
    final availableSubstitutes = teamController.substitutes
        .where((sub) => sub.position == startingXIPlayer.position)
        .toList();

    if (availableSubstitutes.isEmpty) {
      Get.snackbar(
        'No Substitutes Available',
        'No substitute players available for position ${startingXIPlayer.position}.',
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    Get.dialog(
      AlertDialog(
        title: Text(
          'Substitute ${startingXIPlayer.name}',
          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose a substitute for position ${startingXIPlayer.position}:',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            ...availableSubstitutes.map(
              (sub) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: _getPositionColor(
                    sub.position,
                  ).withOpacity(0.1),
                  child: Text(
                    sub.name.split(' ').map((n) => n[0]).join(''),
                    style: GoogleFonts.poppins(
                      color: _getPositionColor(sub.position),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                title: Text(sub.name),
                subtitle: Text('${sub.teamShortName} • ${sub.pointsDisplay}'),
                trailing: Text(
                  '${sub.totalPoints} pts',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                onTap: () {
                  Get.back();
                  teamController.performSubstitution(
                    startingXIPlayer.id,
                    sub.id,
                  );
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
        ],
      ),
    );
  }
}

/// Configuration class for formation positions
class FormationConfig {
  static List<PlayerPosition> getFormationPositions(String formationName) {
    switch (formationName) {
      case '4-4-2':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders
          PlayerPosition('LB', 0.15, 0.7),
          PlayerPosition('CB', 0.35, 0.72),
          PlayerPosition('CB', 0.65, 0.72),
          PlayerPosition('RB', 0.85, 0.7),
          // Midfielders
          PlayerPosition('LM', 0.15, 0.45),
          PlayerPosition('CM', 0.35, 0.47),
          PlayerPosition('CM', 0.65, 0.47),
          PlayerPosition('RM', 0.85, 0.45),
          // Forwards
          PlayerPosition('ST', 0.35, 0.2),
          PlayerPosition('ST', 0.65, 0.2),
        ];
      case '4-3-3':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders
          PlayerPosition('LB', 0.15, 0.7),
          PlayerPosition('CB', 0.35, 0.72),
          PlayerPosition('CB', 0.65, 0.72),
          PlayerPosition('RB', 0.85, 0.7),
          // Midfielders
          PlayerPosition('CM', 0.3, 0.5),
          PlayerPosition('CM', 0.5, 0.48),
          PlayerPosition('CM', 0.7, 0.5),
          // Forwards
          PlayerPosition('LW', 0.2, 0.25),
          PlayerPosition('ST', 0.5, 0.2),
          PlayerPosition('RW', 0.8, 0.25),
        ];
      case '3-5-2':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders (3 center backs)
          PlayerPosition('CB', 0.25, 0.72),
          PlayerPosition('CB', 0.5, 0.7),
          PlayerPosition('CB', 0.75, 0.72),
          // Midfielders (5 midfielders: LM, RM, CM, CM, CM)
          PlayerPosition('LM', 0.15, 0.5),
          PlayerPosition('CM', 0.3, 0.48),
          PlayerPosition('CM', 0.5, 0.5),
          PlayerPosition('CM', 0.7, 0.48),
          PlayerPosition('RM', 0.85, 0.5),
          // Forwards (2 strikers)
          PlayerPosition('ST', 0.35, 0.2),
          PlayerPosition('ST', 0.65, 0.2),
        ];
      case '4-2-3-1':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders
          PlayerPosition('LB', 0.15, 0.7),
          PlayerPosition('CB', 0.35, 0.72),
          PlayerPosition('CB', 0.65, 0.72),
          PlayerPosition('RB', 0.85, 0.7),
          // Defensive Midfielders
          PlayerPosition('CDM', 0.35, 0.55),
          PlayerPosition('CDM', 0.65, 0.55),
          // Attacking Midfielders
          PlayerPosition('LM', 0.2, 0.35),
          PlayerPosition('CAM', 0.5, 0.35),
          PlayerPosition('RM', 0.8, 0.35),
          // Forward
          PlayerPosition('ST', 0.5, 0.15),
        ];
      case '5-3-2':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders
          PlayerPosition('LWB', 0.1, 0.65),
          PlayerPosition('CB', 0.3, 0.72),
          PlayerPosition('CB', 0.5, 0.7),
          PlayerPosition('CB', 0.7, 0.72),
          PlayerPosition('RWB', 0.9, 0.65),
          // Midfielders
          PlayerPosition('CM', 0.25, 0.45),
          PlayerPosition('CM', 0.5, 0.47),
          PlayerPosition('CM', 0.75, 0.45),
          // Forwards
          PlayerPosition('ST', 0.35, 0.2),
          PlayerPosition('ST', 0.65, 0.2),
        ];
      case '3-4-3':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders (3 center backs)
          PlayerPosition('CB', 0.25, 0.72),
          PlayerPosition('CB', 0.5, 0.7),
          PlayerPosition('CB', 0.75, 0.72),
          // Midfielders (4 midfielders)
          PlayerPosition('LM', 0.15, 0.45),
          PlayerPosition('CM', 0.35, 0.47),
          PlayerPosition('CM', 0.65, 0.47),
          PlayerPosition('RM', 0.85, 0.45),
          // Forwards (3 forwards)
          PlayerPosition('LW', 0.2, 0.2),
          PlayerPosition('ST', 0.5, 0.15),
          PlayerPosition('RW', 0.8, 0.2),
        ];
      case '4-5-1':
        return [
          // Goalkeeper
          PlayerPosition('GK', 0.5, 0.9),
          // Defenders (4 defenders)
          PlayerPosition('LB', 0.15, 0.7),
          PlayerPosition('CB', 0.35, 0.72),
          PlayerPosition('CB', 0.65, 0.72),
          PlayerPosition('RB', 0.85, 0.7),
          // Midfielders (5 midfielders: LM, CM, CM, CM, RM)
          PlayerPosition('LM', 0.15, 0.5),
          PlayerPosition('CM', 0.3, 0.48),
          PlayerPosition('CM', 0.5, 0.5),
          PlayerPosition('CM', 0.7, 0.48),
          PlayerPosition('RM', 0.85, 0.5),
          // Forward (1 striker)
          PlayerPosition('ST', 0.5, 0.2),
        ];
      default:
        // Default to 4-4-2
        return getFormationPositions('4-4-2');
    }
  }
}

/// Data class for player positions
class PlayerPosition {
  final String position;
  final double x; // 0.0 to 1.0
  final double y; // 0.0 to 1.0

  PlayerPosition(this.position, this.x, this.y);
}
