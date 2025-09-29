import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import '../../widgets/skeleton_widgets.dart';

class WeeklyMatchPredictionScreen extends StatefulWidget {
  final String? leagueId;
  final String? leagueName;
  final bool showAppBar;

  const WeeklyMatchPredictionScreen({
    Key? key,
    this.leagueId,
    this.leagueName,
    this.showAppBar = true,
  }) : super(key: key);

  @override
  State<WeeklyMatchPredictionScreen> createState() =>
      _WeeklyMatchPredictionScreenState();
}

class _WeeklyMatchPredictionScreenState
    extends State<WeeklyMatchPredictionScreen> {
  final PredictionController _predictionController =
      Get.find<PredictionController>();

  // Countdown timer
  Timer? _countdownTimer;
  final Map<String, Duration> _countdownTimers = {};

  // Form controllers
  final Map<String, TextEditingController> _homeScoreControllers = {};
  final Map<String, TextEditingController> _awayScoreControllers = {};
  final Map<String, String> _selectedResults = {};
  final Map<String, bool> _predictScoreFlags = {};

  // Prediction options state
  final Map<String, Map<String, dynamic>> _predictionOptions = {};
  final Map<String, Map<String, int>> _predictionConfidence = {};
  final Map<String, bool> _showMoreOptions = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadData();
      _startCountdownTimers();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (final controller in _homeScoreControllers.values) {
      controller.dispose();
    }
    for (final controller in _awayScoreControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      await _predictionController.getUpcomingMatchesForPrediction();
      await _predictionController.getWeeklyMatchPredictionsByLeague();
    } catch (e) {
      debugPrint('[ERROR] Error loading data: $e');
      if (mounted) {
        Get.snackbar(
          'Error',
          'Failed to load prediction data: $e',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Theme.of(context).colorScheme.error,
          colorText: Theme.of(context).colorScheme.onError,
        );
      }
    }
  }

  void _startCountdownTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _updateCountdownTimers(),
    );
  }

  void _updateCountdownTimers() {
    if (!mounted) return;
    final next = <String, Duration>{};
    for (final match in _predictionController.upcomingMatches) {
      final String id = (match['matchId'] ?? '').toString();
      if (id.isEmpty) continue;
      final Duration d = _predictionController.timeUntilLock(match);
      next[id] = d.isNegative ? Duration.zero : d;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _countdownTimers
          ..clear()
          ..addAll(next);
      });
    });
  }

  DateTime _parseKickoff(dynamic raw) {
    if (raw == null) return DateTime.now();
    try {
      return DateTime.parse(raw.toString());
    } catch (_) {
      return DateTime.now();
    }
  }

  String _formatKickoffTime(dynamic raw) {
    try {
      final dt = _parseKickoff(raw);
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return raw?.toString() ?? '—';
    }
  }

  bool _isMatchLocked(Map<String, dynamic> match) =>
      _predictionController.isPredictionLocked(match);

  String _formatCountdown(Duration d) {
    if (d <= Duration.zero) return '0m';
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
    if (d.inMinutes > 0) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }

  String _formatDateForGrouping(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final yesterday = today.subtract(const Duration(days: 1));
    final matchDate = DateTime(date.year, date.month, date.day);

    if (matchDate == today) {
      return 'Today';
    } else if (matchDate == tomorrow) {
      return 'Tomorrow';
    } else if (matchDate == yesterday) {
      return 'Yesterday';
    } else {
      final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
    }
  }

  Map<String, List<Map<String, dynamic>>> _groupMatchesByDate(
    List<Map<String, dynamic>> matches,
  ) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (final match in matches) {
      final kickoffTime = _parseKickoff(match['kickoff']);
      final dateKey = _formatDateForGrouping(kickoffTime);

      if (!grouped.containsKey(dateKey)) {
        grouped[dateKey] = [];
      }
      grouped[dateKey]!.add(match);
    }

    for (final dayMatches in grouped.values) {
      dayMatches.sort((a, b) {
        final aTime = _parseKickoff(a['kickoff']);
        final bTime = _parseKickoff(b['kickoff']);
        return aTime.compareTo(bTime);
      });
    }

    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: widget.showAppBar
          ? AppBar(
              title: Text(
                'Match Predictions',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              centerTitle: true,
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              iconTheme: const IconThemeData(color: Colors.white),
            )
          : null,
      body: Obx(() {
        if (_predictionController.isLoading.value) {
          return const TeamListSkeleton();
        }

        return RefreshIndicator(
          onRefresh: _loadData,
          color: AppTheme.primaryColor,
          backgroundColor: Theme.of(context).colorScheme.surface,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(children: [_buildMatchesList()]),
          ),
        );
      }),
    );
  }

  Widget _buildMatchesList() {
    // Filter out matches that have already been predicted
    final predictedMatchIds = _predictionController.weeklyPredictions
        .map((prediction) => prediction.matchId)
        .toSet();

    final filteredMatches = _predictionController.upcomingMatches.where((
      match,
    ) {
      final matchId = (match['matchId'] ?? '').toString();
      return !predictedMatchIds.contains(matchId);
    }).toList();

    final groupedMatches = _groupMatchesByDate(filteredMatches);

    if (groupedMatches.isEmpty) {
      return Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              Icons.sports_soccer_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No upcoming matches',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check back later for new matches',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: groupedMatches.entries.map((entry) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                entry.key,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            ...entry.value.map((match) => _buildMatchCard(match)),
            const SizedBox(height: 8),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildMatchCard(Map<String, dynamic> match) {
    final isLocked = _isMatchLocked(match);
    final matchId = (match['matchId'] ?? '').toString();
    final countdown = _countdownTimers[matchId] ?? Duration.zero;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isLocked
              ? Colors.red.withOpacity(0.5)
              : Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Match Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isLocked
                  ? Colors.red.withOpacity(0.05)
                  : Theme.of(context).brightness == Brightness.dark
                  ? Colors.grey.withOpacity(0.1)
                  : AppTheme.surfaceSoft,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${match['homeTeamName']} vs ${match['awayTeamName']}',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 14,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatKickoffTime(match['kickoff']),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (!isLocked) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _formatCountdown(countdown),
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (isLocked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'LOCKED',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Prediction Options
          if (!isLocked) _buildPredictionOptions(match),
        ],
      ),
    );
  }

  Widget _buildPredictionOptions(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();
    final showMoreOptions = _showMoreOptions[matchId] ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Match Result Prediction
          _buildMatchResultPrediction(match),
          const SizedBox(height: 16),

          // More Options Toggle Button
          _buildMoreOptionsToggle(match),

          // More Options (conditionally shown)
          if (showMoreOptions) ...[
            const SizedBox(height: 12),
            _buildMorePredictionOptions(match),
          ],

          const SizedBox(height: 16),

          // Submit Button
          _buildSubmitButton(match),
        ],
      ),
    );
  }

  Widget _buildMatchResultPrediction(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();
    final selectedResult = _selectedResults[matchId] ?? '';
    final predictScore = _predictScoreFlags[matchId] ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Match Result',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildPredictionButton(
                'Home',
                selectedResult == 'HOME_WIN',
                () => setState(
                  () => _selectedResults[matchId] = selectedResult == 'HOME_WIN'
                      ? ''
                      : 'HOME_WIN',
                ),
                Colors.green,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildPredictionButton(
                'Draw',
                selectedResult == 'DRAW',
                () => setState(
                  () => _selectedResults[matchId] = selectedResult == 'DRAW'
                      ? ''
                      : 'DRAW',
                ),
                Colors.green,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildPredictionButton(
                'Away',
                selectedResult == 'AWAY_WIN',
                () => setState(
                  () => _selectedResults[matchId] = selectedResult == 'AWAY_WIN'
                      ? ''
                      : 'AWAY_WIN',
                ),
                Colors.green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Correct Score Prediction Toggle
        GestureDetector(
          onTap: () {
            setState(() {
              _predictScoreFlags[matchId] = !predictScore;
              if (!predictScore) {
                // Initialize score controllers if not already done
                _homeScoreControllers[matchId] ??= TextEditingController();
                _awayScoreControllers[matchId] ??= TextEditingController();
              }
            });
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  predictScore
                      ? 'Hide Score Prediction'
                      : 'Predict Correct Score',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  predictScore
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 16,
                ),
              ],
            ),
          ),
        ),

        if (predictScore) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Home Score',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _homeScoreControllers[matchId],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: '0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFFE0E0E0),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFFE0E0E0),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.primaryColor),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'vs',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Away Score',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _awayScoreControllers[matchId],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: '0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFFE0E0E0),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xFFE0E0E0),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: AppTheme.primaryColor),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMoreOptionsToggle(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();
    final showMoreOptions = _showMoreOptions[matchId] ?? false;

    return GestureDetector(
      onTap: () {
        setState(() {
          _showMoreOptions[matchId] = !showMoreOptions;
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Text(
              showMoreOptions ? 'Less Options' : 'More Options',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              showMoreOptions
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down,
              color: Theme.of(context).colorScheme.onSurface,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMorePredictionOptions(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Total Goals
        _buildAdvancedPredictionSection(
          'Total Goals',
          [
            {'option': 'Over 1.5'},
            {'option': 'Over 2.5'},
            {'option': 'Over 3.5'},
            {'option': 'Under 1.5'},
            {'option': 'Under 2.5'},
            {'option': 'Under 3.5'},
          ],
          'totalGoals',
          matchId,
        ),

        const SizedBox(height: 12),

        // Both Teams to Score
        _buildAdvancedPredictionSection(
          'Both Teams to Score',
          [
            {'option': 'Yes'},
            {'option': 'No'},
          ],
          'bothTeamsToScore',
          matchId,
        ),

        const SizedBox(height: 12),

        // Corners
        _buildAdvancedPredictionSection(
          'Total Corners',
          [
            {'option': 'Over 8.5'},
            {'option': 'Over 10.5'},
            {'option': 'Over 12.5'},
            {'option': 'Under 8.5'},
            {'option': 'Under 10.5'},
            {'option': 'Under 12.5'},
          ],
          'corners',
          matchId,
        ),
      ],
    );
  }

  Widget _buildAdvancedPredictionSection(
    String title,
    List<Map<String, dynamic>> options,
    String type,
    String matchId,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((option) {
            final isSelected =
                _predictionOptions[matchId]?[type] == option['option'];
            return _buildPredictionOptionButton(
              option['option'],
              isSelected,
              () => setState(() {
                _predictionOptions[matchId] ??= {};
                if (isSelected) {
                  // Unselect by removing the option
                  _predictionOptions[matchId]!.remove(type);
                  if (_predictionOptions[matchId]!.isEmpty) {
                    _predictionOptions.remove(matchId);
                  }
                } else {
                  // Select the option
                  _predictionOptions[matchId]![type] = option['option'];
                  _predictionConfidence[matchId] ??= {};
                  _predictionConfidence[matchId]![type] =
                      5; // Default confidence
                }
              }),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPredictionButton(
    String text,
    bool isSelected,
    VoidCallback onTap,
    Color color,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Theme.of(context).colorScheme.outline,
            width: 1,
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildPredictionOptionButton(
    String option,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.green
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? Colors.green
                : Theme.of(context).colorScheme.outline,
            width: 1,
          ),
        ),
        child: Text(
          option,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildSubmitButton(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();
    final hasBasicPrediction = _selectedResults[matchId]?.isNotEmpty == true;
    final hasScorePrediction = _predictScoreFlags[matchId] == true;
    final hasAdditionalOptions =
        _predictionOptions[matchId]?.isNotEmpty == true;
    final canSubmit =
        hasBasicPrediction || hasScorePrediction || hasAdditionalOptions;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: canSubmit ? () => _submitPrediction(match) : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: canSubmit
              ? Colors.green
              : Theme.of(context).colorScheme.onSurfaceVariant,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
        child: Obx(() {
          if (_predictionController.isCreatingPrediction.value) {
            return const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            );
          }
          return Text(
            'Submit Prediction',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          );
        }),
      ),
    );
  }

  Future<void> _submitPrediction(Map<String, dynamic> match) async {
    final matchId = (match['matchId'] ?? '').toString();
    final selectedResult = _selectedResults[matchId];
    final predictScore = _predictScoreFlags[matchId] ?? false;
    final homeScoreText = _homeScoreControllers[matchId]?.text ?? '';
    final awayScoreText = _awayScoreControllers[matchId]?.text ?? '';
    final predictionOptions = _predictionOptions[matchId] ?? {};
    final confidence = _predictionConfidence[matchId] ?? {};

    // Validate predictions
    if (selectedResult == null && !predictScore && predictionOptions.isEmpty) {
      Get.snackbar(
        'Error',
        'Please make at least one prediction',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
      return;
    }

    // If only additional prediction options are selected, require a match result
    if (selectedResult == null &&
        !predictScore &&
        predictionOptions.isNotEmpty) {
      Get.snackbar(
        'Error',
        'Please select a match result (Home Win, Draw, or Away Win) when making additional predictions',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
      return;
    }

    // Validate score prediction
    if (predictScore && (homeScoreText.isEmpty || awayScoreText.isEmpty)) {
      Get.snackbar(
        'Error',
        'Please enter both home and away scores',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
      return;
    }

    try {
      // Create unified prediction with all options
      if (selectedResult != null ||
          predictScore ||
          predictionOptions.isNotEmpty) {
        int? predictedHomeScore;
        int? predictedAwayScore;

        if (predictScore) {
          predictedHomeScore = int.tryParse(homeScoreText);
          predictedAwayScore = int.tryParse(awayScoreText);

          if (predictedHomeScore == null || predictedAwayScore == null) {
            Get.snackbar(
              'Error',
              'Please enter valid scores',
              snackPosition: SnackPosition.BOTTOM,
              backgroundColor: Theme.of(context).colorScheme.error,
              colorText: Theme.of(context).colorScheme.onError,
            );
            return;
          }
        }

        // If we have additional prediction options, use the advanced prediction endpoint
        if (predictionOptions.isNotEmpty) {
          await _predictionController.createAdvancedPrediction(
            matchId: matchId,
            homeTeamId: match['homeTeamId']?.toString() ?? '',
            homeTeamName: match['homeTeamName']?.toString() ?? '',
            awayTeamId: match['awayTeamId']?.toString() ?? '',
            awayTeamName: match['awayTeamName']?.toString() ?? '',
            matchKickoff: _parseKickoff(match['kickoff']),
            predictedResult: selectedResult ?? 'DRAW',
            predictedHomeScore: predictedHomeScore,
            predictedAwayScore: predictedAwayScore,
            advancedPredictions: predictionOptions,
            confidence: confidence,
          );
        } else {
          // Use basic prediction endpoint for match result only
          await _predictionController.createWeeklyMatchPrediction(
            matchId: matchId,
            homeTeamId: match['homeTeamId']?.toString() ?? '',
            homeTeamName: match['homeTeamName']?.toString() ?? '',
            awayTeamId: match['awayTeamId']?.toString() ?? '',
            awayTeamName: match['awayTeamName']?.toString() ?? '',
            predictedResult: selectedResult ?? 'DRAW',
            predictedHomeScore: predictedHomeScore,
            predictedAwayScore: predictedAwayScore,
            matchKickoff: _parseKickoff(match['kickoff']),
          );
        }
      }

      // Clear form
      setState(() {
        _selectedResults.remove(matchId);
        _predictScoreFlags.remove(matchId);
        _predictionOptions.remove(matchId);
        _predictionConfidence.remove(matchId);
        _showMoreOptions.remove(matchId);
        _homeScoreControllers[matchId]?.clear();
        _awayScoreControllers[matchId]?.clear();
      });

      // Show success message
      Get.snackbar(
        'Success',
        'Prediction submitted successfully!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );

      // Remove the predicted match from the local list instead of full refresh
      setState(() {
        _predictionController.upcomingMatches.removeWhere(
          (match) => (match['matchId'] ?? '').toString() == matchId,
        );
      });
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to submit prediction: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
    }
  }
}
