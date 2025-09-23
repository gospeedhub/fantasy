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
  // Use a plain Map + setState to avoid Obx scheduling during build.
  final Map<String, Duration> _countdownTimers = {};

  // Form controllers - moved to class level to persist across rebuilds
  final Map<String, TextEditingController> _homeScoreControllers = {};
  final Map<String, TextEditingController> _awayScoreControllers = {};
  final Map<String, GlobalKey<FormState>> _formKeys = {};
  final Map<String, String> _selectedResults = {};
  final Map<String, bool> _predictScoreFlags = {};

  @override
  void initState() {
    super.initState();
    // Defer data loading and timer startup to post-frame to avoid Obx/update during first build.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadData();
      _startCountdownTimers();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    // Dispose all controllers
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
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    }
  }

  void _startCountdownTimers() {
    // Start a simple periodic timer. Each tick will schedule UI updates post-frame.
    _countdownTimer?.cancel();
    // Update every 10 seconds instead of every second to reduce performance impact
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _updateCountdownTimers(),
    );
  }

  void _updateCountdownTimers() {
    if (!mounted) return;
    // Calculate new durations first
    final next = <String, Duration>{};
    for (final match in _predictionController.upcomingMatches) {
      final String id = (match['matchId'] ?? '').toString();
      if (id.isEmpty) continue;
      final Duration d = _predictionController.timeUntilLock(match);
      next[id] = d.isNegative ? Duration.zero : d;
    }
    // Apply changes in a post-frame callback to avoid marking needs build during build.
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

  /// Format date for day grouping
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
      // Format as "Mon, Jan 15" or similar
      final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 
                     'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
    }
  }

  /// Group matches by date
  Map<String, List<Map<String, dynamic>>> _groupMatchesByDate(List<Map<String, dynamic>> matches) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    
    for (final match in matches) {
      final kickoffTime = _parseKickoff(match['kickoff']);
      final dateKey = _formatDateForGrouping(kickoffTime);
      
      if (!grouped.containsKey(dateKey)) {
        grouped[dateKey] = [];
      }
      grouped[dateKey]!.add(match);
    }
    
    // Sort matches within each day by kickoff time
    for (final dayMatches in grouped.values) {
      dayMatches.sort((a, b) {
        final aTime = _parseKickoff(a['kickoff']);
        final bTime = _parseKickoff(b['kickoff']);
        return aTime.compareTo(bTime); // Earliest first within each day
      });
    }
    
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(
              title: Text(
                'Weekly Match Predictions',
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              centerTitle: true,
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    return Obx(() {
      if (_predictionController.isLoading.value) {
        return const TeamListSkeleton();
      }

      final unpredictedMatches = _predictionController
          .getUnpredictedUpcomingMatches();
      
      // Group matches by date
      final groupedMatches = _groupMatchesByDate(unpredictedMatches);

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Compact Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryColor.withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    widget.leagueName ?? 'Premier League 2025/2026',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Predict match outcomes and earn points',
                    style: TextStyle(fontSize: 14, color: Colors.white70),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            if (groupedMatches.isEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 48),
                    SizedBox(height: 12),
                    Text(
                      'No matches available for prediction',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'All upcoming matches have been predicted or have already started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ] else ...[
              ...groupedMatches.entries.map((entry) {
                final dayLabel = entry.key;
                final dayMatches = entry.value;
                
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Day Header
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                      child: Text(
                        dayLabel,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    
                    // Matches for this day
                    ...dayMatches.map((match) {
                final isLocked = _isMatchLocked(match);
                final matchId = (match['matchId'] ?? '').toString();

                // Check if this match already has a prediction
                final existingPrediction = _predictionController
                    .weeklyPredictions
                    .where((p) => p.matchId == matchId)
                    .isNotEmpty;

                return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                      ),
                    ],
                    border: Border.all(
                      color: isLocked ? Colors.red : Colors.grey.shade200,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            // Match Header with Lock Time
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isLocked
                                    ? Colors.red.withOpacity(0.05)
                                    : Colors.grey.shade50,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  topRight: Radius.circular(12),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      
                                      const SizedBox(height: 2),
                                      Text(
                                        isLocked ? 'LOCKED' : '',
                                        style: TextStyle(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w500,
                                          color: isLocked ? Colors.red : Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (!isLocked) ...[
                                    Text(
                                      'Lock in: ${_formatCountdown(_countdownTimers[matchId] ?? Duration.zero)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.orange,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                      // Prediction Form or Status
                      if (!isLocked && !existingPrediction) ...[
                        _buildSimplePredictionForm(match),
                      ] else if (existingPrediction) ...[
                        _buildExistingPredictionStatus(match),
                      ],
                    ],
                  ),
                      );
                    }).toList(),
                  ],
                );
              }).toList(),
            ],

            const SizedBox(height: 24),
          ],
        ),
      );
    });
  }

  Widget _buildSimplePredictionForm(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();

    // Get or create controllers for this specific match
    if (!_homeScoreControllers.containsKey(matchId)) {
      _homeScoreControllers[matchId] = TextEditingController();
      _awayScoreControllers[matchId] = TextEditingController();
      _formKeys[matchId] = GlobalKey<FormState>();
      _selectedResults[matchId] = 'HOME_WIN';
      _predictScoreFlags[matchId] = false;
    }

    final homeScoreController = _homeScoreControllers[matchId]!;
    final awayScoreController = _awayScoreControllers[matchId]!;
    final formKey = _formKeys[matchId]!;
    final selectedResult = _selectedResults[matchId]!;
    final predictScore = _predictScoreFlags[matchId]!;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: formKey,
        child: Column(
          children: [
            // Compact Match Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    (match['homeTeamName'] ?? 'Home Team').toString(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formatKickoffTime(match['kickoff']),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    (match['awayTeamName'] ?? 'Away Team').toString(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 16),

            // Horizontal Prediction Buttons
            Row(
              children: [
                Expanded(
                  child: _buildPredictionButton(
                    matchId: matchId,
                    result: 'HOME_WIN',
                    label: 'Home',
                    isSelected: selectedResult == 'HOME_WIN',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildPredictionButton(
                    matchId: matchId,
                    result: 'DRAW',
                    label: 'Draw',
                    isSelected: selectedResult == 'DRAW',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildPredictionButton(
                    matchId: matchId,
                    result: 'AWAY_WIN',
                    label: 'Away',
                    isSelected: selectedResult == 'AWAY_WIN',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Score Prediction Toggle
            Row(
              children: [
                Checkbox(
                  value: predictScore,
              onChanged: (value) {
                setState(() {
                      _predictScoreFlags[matchId] = value ?? false;
                      // Clear score fields when toggling off
                      if (!predictScore) {
                        homeScoreController.clear();
                        awayScoreController.clear();
                      }
                });
              },
                  activeColor: AppTheme.primaryColor,
                ),
                const Expanded(
                  child: Text(
                    'Predict exact score (optional)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),

            // Score Prediction Fields
            if (predictScore) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: homeScoreController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: '0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      validator: (value) {
                        if (predictScore) {
                          final score = int.tryParse(value ?? '');
                          if (score == null || score < 0) {
                            return 'Enter valid score';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '-',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: awayScoreController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: '0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      validator: (value) {
                        if (predictScore) {
                          final score = int.tryParse(value ?? '');
                          if (score == null || score < 0) {
                            return 'Enter valid score';
                          }
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ],


            const SizedBox(height: 12),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;

                  // Parse scores if prediction is enabled
                  int? homeScore;
                  int? awayScore;
                  if (predictScore) {
                    homeScore = int.tryParse(homeScoreController.text.trim());
                    awayScore = int.tryParse(awayScoreController.text.trim());
                  }

                  final success = await _predictionController
                      .createWeeklyMatchPrediction(
                        matchId: matchId,
                        homeTeamId: (match['homeTeamId'] ?? '').toString(),
                        homeTeamName: (match['homeTeamName'] ?? 'Home Team')
                            .toString(),
                        awayTeamId: (match['awayTeamId'] ?? '').toString(),
                        awayTeamName: (match['awayTeamName'] ?? 'Away Team')
                            .toString(),
                        predictedResult: _selectedResults[matchId]!,
                        predictedHomeScore: homeScore,
                        predictedAwayScore: awayScore,
                        matchKickoff: _parseKickoff(match['kickoff']),
                      );

                  if (success) {
                    Get.snackbar(
                      'Success',
                      'Prediction submitted successfully!',
                      snackPosition: SnackPosition.BOTTOM,
                      backgroundColor: Colors.green,
                      colorText: Colors.white,
                    );
                    
                    // Remove the match from the list without reloading
                    setState(() {
                      _homeScoreControllers.remove(matchId);
                      _awayScoreControllers.remove(matchId);
                      _formKeys.remove(matchId);
                      _selectedResults.remove(matchId);
                      _predictScoreFlags.remove(matchId);
                    });
                  } else {
                    Get.snackbar(
                      'Error',
                      _predictionController.errorMessage.value,
                      snackPosition: SnackPosition.BOTTOM,
                      backgroundColor: Colors.red,
                      colorText: Colors.white,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Submit Prediction',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionButton({
    required String matchId,
    required String result,
    required String label,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedResults[matchId] = result;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
            width: 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildExistingPredictionStatus(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();
    final prediction = _predictionController.weeklyPredictions
        .where((p) => p.matchId == matchId)
        .firstOrNull;

    if (prediction == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.05),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(12),
          bottomRight: Radius.circular(12),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 16),
          const SizedBox(width: 8),
          Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
              const Text(
                'Prediction Submitted',
                style: TextStyle(
                    fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
                const SizedBox(height: 4),
          Text(
                  'Result: ${prediction.predictedScoreDisplay}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
