import 'package:fantasy_league/theme/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/knockout_bracket_controller.dart';
import '../../models/knockout_match_model.dart';
import '../../models/knockout_team_model.dart';
import '../../widgets/main_app_bar.dart';

enum TeamStatus { normal, predicted, officialWinner, wrong }

class FifaBracketScreen extends GetView<KnockoutBracketController> {
  final ScrollController _headerController = ScrollController();
  final ScrollController _bracketController = ScrollController();

  // Dynamic Dimensions (can be adjusted by LayoutBuilder)
  static const double cardWidth = 160.0;
  static const double cardHeight = 75.0;
  static const double gapWidth = 40.0;
  static const double centerGap = 80.0;
  static const double baseHeight = 900.0; // Reduced for better fit
  static const double verticalOffset = 20.0;

  FifaBracketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Block access for iOS review compliance
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tournament Bracket')),
        body: const Center(
          child: Text('Coming soon.'),
        ),
      );
    }

    // Trigger data refresh whenever screen is built (navigation entry)
    // We use a small delay to avoid state updates during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!controller.isLoading.value) {
        controller.loadBracketData();
      }
    });

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        
        if (controller.hasUnsavedChanges) {
          final shouldPop = await _showUnsavedChangesDialog(context);
          if (shouldPop == true) {
            Navigator.of(context).pop();
          }
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: MainAppBar(
          title: "${'FI'}${'FA'} WORLD CUP 2026 BRACKET",
          onWillNavigate: () async {
            if (controller.hasUnsavedChanges) {
              final shouldPop = await _showUnsavedChangesDialog(context);
              return shouldPop == true;
            }
            return true;
          },
          actions: [
            Obx(
              () => IconButton(
                onPressed: controller.isSaving.value
                    ? null
                    : () => controller.savePredictions(),
                icon: controller.isSaving.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                color: AppTheme.accentColor,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            // Use screen height if it's larger than our baseHeight, otherwise stick to baseHeight
            final double dynamicHeight = constraints.maxHeight > baseHeight
                ? constraints.maxHeight
                : baseHeight;
  
            return Obx(() {
              if (controller.isLoading.value) {
                return const Center(child: CircularProgressIndicator());
              }
  
              return Column(
                children: [
                  _buildInfoBanner(context),
  
                  // 70% Width Constraint Area (Centered)
                  Expanded(
                    child: Center(
                      child: SizedBox(
                        width: constraints.maxWidth * (constraints.maxWidth < 600 ? 0.98 : 0.7),
                        child: Column(
                          children: [
                            _buildNavigationHeader(context),
  
                            // Sticky Headers
                            SingleChildScrollView(
                              controller: _headerController,
                              scrollDirection: Axis.horizontal,
                              physics: const NeverScrollableScrollPhysics(),
                              child: Container(
                                width:
                                    (cardWidth * 9) +
                                    (gapWidth * 8) +
                                    (centerGap * 2) +
                                    200,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 40,
                                ),
                                child: Stack(children: _buildAllLabels(context)),
                              ),
                            ),
  
                            // Main Scrollable Bracket
                            Expanded(
                              child: NotificationListener<ScrollNotification>(
                                onNotification: (notification) {
                                  if (notification is ScrollUpdateNotification) {
                                    _headerController.jumpTo(
                                      _bracketController.offset,
                                    );
                                  }
                                  return false;
                                },
                                child: SingleChildScrollView(
                                  controller: _bracketController,
                                  scrollDirection: Axis.horizontal,
                                  physics: const NeverScrollableScrollPhysics(),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    child: Container(
                                      width:
                                          (cardWidth * 9) +
                                          (gapWidth * 8) +
                                          (centerGap * 2) +
                                          200,
                                      height: dynamicHeight,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 40,
                                        vertical: verticalOffset,
                                      ),
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          // 1. Connection Lines Layer
                                          Positioned.fill(
                                            child: CustomPaint(
                                              painter: DynamicBracketPainter(
                                                color: isDark
                                                    ? Colors.white38
                                                    : Colors.black45,
                                                totalHeight:
                                                    dynamicHeight -
                                                    (verticalOffset * 2),
                                                cardWidth: cardWidth,
                                                gapWidth: gapWidth,
                                                centerGap: centerGap,
                                              ),
                                            ),
                                          ),
                                          // 2. Interactive Match Cards Layer
                                          Positioned.fill(
                                            child: Obx(
                                              () => Stack(
                                                clipBehavior: Clip.none,
                                                children: _buildAllMatches(
                                                  context,
                                                  dynamicHeight -
                                                      (verticalOffset * 2),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            });
          },
        ),
      ),
    );
  }

  Future<bool?> _showUnsavedChangesDialog(BuildContext context) {
    return Get.dialog<bool>(
      AlertDialog(
        title: const Text('Unsaved Predictions'),
        content: const Text(
          'You have unsaved bracket predictions. Are you sure you want to leave? Your changes will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('STAY'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('LEAVE'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBanner(BuildContext context) {
    final theme = Theme.of(context);
    return Obx(() {
      final bannerMsg = controller.predictionWindowBannerMessage.value;
      final isClosed = !controller.isPredictionWindowOpen.value;
      
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        color: isClosed ? Colors.red.withOpacity(0.1) : AppTheme.accentColor.withOpacity(0.05),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isClosed ? Icons.lock : Icons.info_outline, 
              size: 14, 
              color: isClosed ? Colors.red : AppTheme.accentColor
            ),
            const SizedBox(width: 8),
            Text(
              bannerMsg.isNotEmpty ? bannerMsg.toUpperCase() : 'DRAG TEAMS TO THE NEXT STAGE TO PREDICT',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: isClosed ? Colors.red : AppTheme.accentColor,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildNavigationHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildNavButton(
                context,
                icon: Icons.arrow_back_ios_new,
                onPressed: () => _animateScroll(-1),
              ),
              _buildNavButton(
                context,
                icon: Icons.arrow_forward_ios,
                onPressed: () => _animateScroll(1),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Mode Toggle
          Obx(
            () => Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildModeToggle(
                    context,
                    'OFFICIAL BRACKETS',
                    !controller.isPredictionsMode.value,
                  ),
                  _buildModeToggle(
                    context,
                    'PREDICTIONS',
                    controller.isPredictionsMode.value,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeToggle(BuildContext context, String label, bool isSelected) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => controller.isPredictionsMode.value = label == 'PREDICTIONS',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.accentColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: isSelected
                ? Colors.white
                : theme.colorScheme.onSurface.withOpacity(0.6),
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }

  Widget _buildNavButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: AppTheme.accentColor.withOpacity(0.1),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 16),
        color: AppTheme.accentColor,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: EdgeInsets.zero,
      ),
    );
  }

  void _animateScroll(int direction) {
    if (!_bracketController.hasClients) return;
    final target =
        (_bracketController.offset + direction * (cardWidth + gapWidth)).clamp(
          0.0,
          _bracketController.position.maxScrollExtent,
        );
    _bracketController.animateTo(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  List<Widget> _buildAllLabels(BuildContext context) {
    List<Widget> widgets = [];
    final rounds = [
      (BracketRound.r32, 'R32', true, 0),
      (BracketRound.r16, 'R16', true, 1),
      (BracketRound.qf, 'QF', true, 2),
      (BracketRound.sf, 'SF', true, 3),
      (BracketRound.finalMatch, 'FINAL', null, -1), // isCenter logic
      (BracketRound.sf, 'SF', false, 3),
      (BracketRound.qf, 'QF', false, 2),
      (BracketRound.r16, 'R16', false, 1),
      (BracketRound.r32, 'R32', false, 0),
    ];

    double totalWidth = 9 * cardWidth + 8 * gapWidth + 2 * centerGap;

    for (var r in rounds) {
      double xPos;
      bool isCenter = r.$3 == null;
      bool isLeft = r.$3 ?? true;
      int colIndex = r.$4;

      if (isCenter) {
        xPos = 4 * (cardWidth + gapWidth) + centerGap;
      } else if (isLeft) {
        xPos = colIndex * (cardWidth + gapWidth);
      } else {
        xPos = totalWidth - (colIndex + 1) * cardWidth - colIndex * gapWidth;
      }

      widgets.add(
        SizedBox(
          width: totalWidth,
          height: 50,
          child: Stack(
            children: [
              Positioned(
                left: xPos,
                top: 10,
                child: Container(
                  width: cardWidth,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    r.$2,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                      letterSpacing: 1.0,
                      color: AppTheme.accentColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _buildAllMatches(BuildContext context, double currentHeight) {
    List<Widget> widgets = [];

    // Left Side Rounds
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.r32,
        8,
        isLeft: true,
        colIndex: 0,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.r16,
        4,
        isLeft: true,
        colIndex: 1,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.qf,
        2,
        isLeft: true,
        colIndex: 2,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.sf,
        1,
        isLeft: true,
        colIndex: 3,
        currentHeight: currentHeight,
      ),
    );

    // Center Final
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.finalMatch,
        1,
        isCenter: true,
        currentHeight: currentHeight,
      ),
    );

    // Right Side Rounds
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.sf,
        1,
        isLeft: false,
        colIndex: 3,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.qf,
        2,
        isLeft: false,
        colIndex: 2,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.r16,
        4,
        isLeft: false,
        colIndex: 1,
        currentHeight: currentHeight,
      ),
    );
    widgets.addAll(
      _buildRoundPositioned(
        context,
        BracketRound.r32,
        8,
        isLeft: false,
        colIndex: 0,
        currentHeight: currentHeight,
      ),
    );

    return widgets;
  }

  List<Widget> _buildRoundPositioned(
    BuildContext context,
    BracketRound round,
    int count, {
    bool isLeft = true,
    bool isCenter = false,
    int colIndex = 0,
    required double currentHeight,
  }) {
    final allMatches = controller.matches
        .where((m) => m.round == round)
        .toList();
    List<KnockoutMatch> roundMatches;

    if (isCenter) {
      roundMatches = allMatches;
    } else {
      int half = allMatches.length ~/ 2;
      roundMatches = isLeft
          ? allMatches.take(half).toList()
          : allMatches.skip(half).toList();
    }

    // Calculate X position
    double xPos;
    double totalWidth = 9 * cardWidth + 8 * gapWidth + 2 * centerGap;

    if (isCenter) {
      xPos = 4 * (cardWidth + gapWidth) + centerGap;
    } else if (isLeft) {
      xPos = colIndex * (cardWidth + gapWidth);
    } else {
      xPos = totalWidth - (colIndex + 1) * cardWidth - colIndex * gapWidth;
    }

    return List.generate(count, (index) {
      final match = roundMatches.length > index ? roundMatches[index] : null;
      double yPos =
          _calculateMatchY(index, count, currentHeight) - (cardHeight / 2);

      return Positioned(
        left: xPos,
        top: yPos,
        child: _buildMatchCard(context, match),
      );
    });
  }

  Widget _buildMatchCard(BuildContext context, KnockoutMatch? match) {
    if (match == null)
      return const SizedBox(width: cardWidth, height: cardHeight);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white24 : Colors.black12,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildTeamSlot(context, _getResolvedTeam(match, 1), match, 1),
          Divider(
            height: 1,
            thickness: 1,
            color: isDark ? Colors.white10 : Colors.black12,
          ),
          _buildTeamSlot(context, _getResolvedTeam(match, 2), match, 2),
        ],
      ),
    );
  }

  KnockoutTeam? _getResolvedTeam(KnockoutMatch match, int slotNum) {
    final bool isPredictions = controller.isPredictionsMode.value;

    // 1. Official team from the server
    if (slotNum == 1 && match.team1 != null) return match.team1;
    if (slotNum == 2 && match.team2 != null) return match.team2;

    if (!isPredictions) return null;

    // 2. User prediction from previous round (Only in Predictions mode)
    final sourceId = _getSourceMatchId(match.id, slotNum);
    if (sourceId == null) return null;

    final winnerId = controller.userPredictions[sourceId];
    if (winnerId == null) return null;

    return controller.findTeamById(winnerId);
  }

  String? _getSourceMatchId(String matchId, int slotNum) {
    final parts = matchId.split('_');
    if (parts.length != 2) return null;

    final round = parts[0];
    // Strip 'm' prefix if it exists before parsing the index
    final indexStr = parts[1].startsWith('m') ? parts[1].substring(1) : parts[1];
    final index = int.tryParse(indexStr) ?? 0;

    String prevRound;
    if (round == 'r16')
      prevRound = 'r32';
    else if (round == 'qf')
      prevRound = 'r16';
    else if (round == 'sf')
      prevRound = 'qf';
    else if (round == 'final')
      prevRound = 'sf';
    else
      return null;

    final sourceIndex = (index - 1) * 2 + slotNum;
    return '${prevRound}_m$sourceIndex';
  }

  Widget _buildTeamSlot(
    BuildContext context,
    KnockoutTeam? team,
    KnockoutMatch match,
    int slotNum,
  ) {
    final bool isPredictionsMode = controller.isPredictionsMode.value;

    return Expanded(
      child: DragTarget<BracketDragData>(
        onWillAccept: (data) {
          if (!isPredictionsMode || !controller.isPredictionWindowOpen.value || data == null) return false;
          
          final sourceId = _getSourceMatchId(match.id, slotNum);
          
          // LOCK CHECK: If this slot's source match is already saved, it's locked
          if (sourceId != null && controller.savedMatchIds.contains(sourceId)) {
            return false;
          }

          // Only allow dropping if the team is coming from the specific match that feeds this slot
          return data.sourceMatchId == sourceId;
        },
        onAccept: (data) {
          final sourceId = _getSourceMatchId(match.id, slotNum);
          if (sourceId != null) {
            controller.updatePrediction(sourceId, data.team.id);
          }
        },
        builder: (context, _, __) {
          final widget = Obx(() {
            final String? predictedWinnerId =
                controller.userPredictions[match.id];
            final String? officialWinnerId = match.winnerId;
            final bool isPredictionsMode = controller.isPredictionsMode.value;

            // 1. Prediction for THIS match (Peach highlight / winner selection)
            final bool isPredictedWinner = predictedWinnerId != null && predictedWinnerId == team?.id;
            final bool isOfficialWinner = officialWinnerId != null && officialWinnerId == team?.id;
            
            // 2. Prediction for SOURCE match (How this team got into this slot)
            final sourceId = _getSourceMatchId(match.id, slotNum);
            final bool isPredictedParticipant = sourceId != null && controller.userPredictions[sourceId] == team?.id;

            // Determine status
            TeamStatus status = TeamStatus.normal;
            if (officialWinnerId != null) {
              if (isOfficialWinner) {
                status = TeamStatus.officialWinner;
              } else if (isPredictedWinner && isPredictionsMode) {
                status = TeamStatus.wrong;
              }
            } else if (isPredictedWinner && isPredictionsMode) {
              status = TeamStatus.predicted;
            }

            // Determine which prediction to clear when clicking "X"
            VoidCallback? onClear;
            bool isLocked = false;
            
            if (isPredictionsMode) {
              if (isPredictedWinner) {
                if (controller.savedMatchIds.contains(match.id)) {
                  isLocked = true;
                } else {
                  onClear = () => controller.clearPrediction(match.id);
                }
              } else if (isPredictedParticipant && team != null && 
                        (team.id != match.team1?.id && team.id != match.team2?.id)) {
                if (sourceId != null && controller.savedMatchIds.contains(sourceId)) {
                  isLocked = true;
                } else {
                  onClear = () => controller.clearPrediction(sourceId!);
                }
              }
            }

            return _buildTeamItem(
              context,
              team,
              status: status,
              isPredicted: isPredictedWinner && isPredictionsMode,
              isOfficial:
                  team != null &&
                  (team.id == match.team1?.id || team.id == match.team2?.id),
              onClear: onClear,
              isLocked: isLocked,
            );
          });

          // Determine if this match is locked
          final bool isLocked = controller.savedMatchIds.contains(match.id);

          if (!isPredictionsMode || !controller.isPredictionWindowOpen.value || team == null || isLocked) return widget;
  
          return Draggable<BracketDragData>(
            data: BracketDragData(team: team, sourceMatchId: match.id),
            feedback: SizedBox(
              width: cardWidth,
              child: _buildTeamItem(context, team, isFeedback: true),
            ),
            childWhenDragging: Opacity(
              opacity: 0.5,
              child: _buildTeamItem(context, team),
            ),
            child: widget,
          );
        },
      ),
    );
  }

  Widget _buildTeamItem(
    BuildContext context,
    KnockoutTeam? team, {
    bool isFeedback = false,
    bool isPredicted = false,
    bool isOfficial = true,
    TeamStatus status = TeamStatus.normal,
    VoidCallback? onClear,
    bool isLocked = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Color bgColor = Colors.transparent;
    Color textColor = isDark ? Colors.white : Colors.black87;

    switch (status) {
      case TeamStatus.officialWinner:
        bgColor = Colors.green.withOpacity(0.2);
        textColor = Colors.green;
        break;
      case TeamStatus.wrong:
        bgColor = Colors.red.withOpacity(0.2);
        textColor = Colors.red;
        break;
      case TeamStatus.predicted:
        bgColor = AppTheme.accentColor.withOpacity(0.15);
        textColor = AppTheme.accentColor;
        break;
      case TeamStatus.normal:
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          if (team != null) ...[
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? Colors.white38 : Colors.black26,
                  width: 1,
                ),
              ),
              child: ClipOval(
                child: Image.network(
                  team.flagUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.shield, size: 14, color: Colors.grey),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                team.name.toUpperCase(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  fontStyle: !isOfficial ? FontStyle.italic : FontStyle.normal,
                  color: textColor.withOpacity(!isOfficial ? 0.7 : 1.0),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: Container(
                  margin: const EdgeInsets.only(left: 4),
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 10),
                ),
              ),
            if (status == TeamStatus.wrong)
              const Icon(Icons.close, color: Colors.red, size: 14),
            if (status == TeamStatus.officialWinner && isPredicted)
              const Icon(Icons.check_circle, color: Colors.green, size: 14),
            
            // Visual Lock Indicator
            if (isLocked && !isFeedback)
              Icon(
                Icons.lock_outline,
                color: textColor.withOpacity(0.4),
                size: 12,
              ),
          ] else ...[
            Icon(
              Icons.help_outline,
              size: 18,
              color: isDark ? Colors.white24 : Colors.black26,
            ),
            const SizedBox(width: 10),
            Text(
              'TBD',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white24 : Colors.black26,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static double _calculateMatchY(int index, int totalCount, double height) {
    double spacing = height / (totalCount + 1);
    return (index + 1) * spacing;
  }
}

class DynamicBracketPainter extends CustomPainter {
  final Color color;
  final double totalHeight;
  final double cardWidth;
  final double gapWidth;
  final double centerGap;

  DynamicBracketPainter({
    required this.color,
    required this.totalHeight,
    required this.cardWidth,
    required this.gapWidth,
    required this.centerGap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // LEFT SIDE
    _drawSymmetricalConnections(canvas, paint, 0, 8, isLeft: true);
    _drawSymmetricalConnections(canvas, paint, 1, 4, isLeft: true);
    _drawSymmetricalConnections(canvas, paint, 2, 2, isLeft: true);
    _drawCenterConnection(canvas, paint, 3, 1, isLeft: true);

    // RIGHT SIDE
    _drawSymmetricalConnections(canvas, paint, 0, 8, isLeft: false);
    _drawSymmetricalConnections(canvas, paint, 1, 4, isLeft: false);
    _drawSymmetricalConnections(canvas, paint, 2, 2, isLeft: false);
    _drawCenterConnection(canvas, paint, 3, 1, isLeft: false);
  }

  void _drawSymmetricalConnections(
    Canvas canvas,
    Paint paint,
    int colIndex,
    int matchCount, {
    required bool isLeft,
  }) {
    double xStart;
    double xEnd;
    double totalWidth = 9 * cardWidth + 8 * gapWidth + 2 * centerGap;

    if (isLeft) {
      xStart = (colIndex + 1) * cardWidth + colIndex * gapWidth;
      xEnd = xStart + gapWidth;
    } else {
      xStart = totalWidth - (colIndex + 1) * cardWidth - colIndex * gapWidth;
      xEnd = xStart - gapWidth;
    }

    double midX = (xStart + xEnd) / 2;

    for (int i = 0; i < matchCount; i += 2) {
      double y1 = FifaBracketScreen._calculateMatchY(
        i,
        matchCount,
        totalHeight,
      );
      double y2 = FifaBracketScreen._calculateMatchY(
        i + 1,
        matchCount,
        totalHeight,
      );
      double yNext = FifaBracketScreen._calculateMatchY(
        i ~/ 2,
        matchCount ~/ 2,
        totalHeight,
      );

      final path = Path()
        ..moveTo(xStart, y1)
        ..lineTo(midX, y1)
        ..lineTo(midX, y2)
        ..moveTo(xStart, y2)
        ..lineTo(midX, y2)
        ..moveTo(midX, yNext)
        ..lineTo(xEnd, yNext);

      canvas.drawPath(path, paint);
      _drawArrowHead(canvas, paint, Offset(xEnd, yNext), isLeft ? 1 : -1);
    }
  }

  void _drawCenterConnection(
    Canvas canvas,
    Paint paint,
    int colIndex,
    int matchCount, {
    required bool isLeft,
  }) {
    double xStart;
    double xEnd;
    double totalWidth = 9 * cardWidth + 8 * gapWidth + 2 * centerGap;

    if (isLeft) {
      xStart = (colIndex + 1) * cardWidth + colIndex * gapWidth;
      xEnd = xStart + centerGap;
    } else {
      xStart = totalWidth - (colIndex + 1) * cardWidth - colIndex * gapWidth;
      xEnd = xStart - centerGap;
    }

    double yStart = FifaBracketScreen._calculateMatchY(
      0,
      matchCount,
      totalHeight,
    );
    double yFinal = FifaBracketScreen._calculateMatchY(0, 1, totalHeight);
    double midX = (xStart + xEnd) / 2;

    final path = Path()
      ..moveTo(xStart, yStart)
      ..lineTo(midX, yStart)
      ..lineTo(midX, yFinal)
      ..lineTo(xEnd, yFinal);

    canvas.drawPath(path, paint);
    _drawArrowHead(canvas, paint, Offset(xEnd, yFinal), isLeft ? 1 : -1);
  }

  void _drawArrowHead(
    Canvas canvas,
    Paint paint,
    Offset tip,
    double direction,
  ) {
    const size = 6.0;
    final path = Path()
      ..moveTo(tip.dx - direction * size, tip.dy - size)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - direction * size, tip.dy + size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}

class BracketDragData {
  final KnockoutTeam team;
  final String sourceMatchId;

  BracketDragData({
    required this.team,
    required this.sourceMatchId,
  });
}
