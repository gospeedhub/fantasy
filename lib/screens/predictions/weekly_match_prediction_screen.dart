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
  final Map<String, TextEditingController> _reasonControllers = {};
  final Map<String, GlobalKey<FormState>> _formKeys = {};
  final Map<String, String> _selectedResults = {};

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
    for (final controller in _reasonControllers.values) {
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
      return '${dt.day}/${dt.month}/${dt.year} at $h:$m';
    } catch (_) {
      return raw?.toString() ?? '—';
    }
  }

  String _formatCountdown(Duration d) {
    if (d <= Duration.zero) return '0m';
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
    if (d.inMinutes > 0) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }

  bool _isMatchLocked(Map<String, dynamic> match) =>
      _predictionController.isPredictionLocked(match);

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

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.leagueName ?? 'Premier League 2025/2026',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Predict match outcomes and earn points',
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Select Match',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            if (unpredictedMatches.isEmpty) ...[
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
              ...unpredictedMatches.map((match) {
                final kickoffTime = _formatKickoffTime(match['kickoff']);
                final isLocked = _isMatchLocked(match);
                final countdown =
                    _countdownTimers[(match['matchId'] ?? '').toString()] ??
                    Duration.zero;
                final matchId = (match['matchId'] ?? '').toString();

                // Check if this match already has a prediction
                final existingPrediction = _predictionController
                    .weeklyPredictions
                    .where((p) => p.matchId == matchId)
                    .isNotEmpty;

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: isLocked ? Colors.red : Colors.grey.shade200,
                      width: isLocked ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Match Header
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: isLocked
                              ? Colors.red.withOpacity(0.05)
                              : AppTheme.primaryColor.withOpacity(0.05),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (match['homeTeamName'] ?? 'Home Team')
                                            .toString(),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Home Team',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isLocked
                                        ? Colors.red
                                        : AppTheme.primaryColor,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    isLocked ? 'LOCKED' : 'VS',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        (match['awayTeamName'] ?? 'Away Team')
                                            .toString(),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Away Team',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kickoff: $kickoffTime',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      if (match['gameweek'] != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Gameweek ${match['gameweek']}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (isLocked)
                                  const Text(
                                    'Prediction Locked',
                                    style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  )
                                else
                                  Text(
                                    'Lock in: ${_formatCountdown(countdown)}',
                                    style: const TextStyle(
                                      color: Colors.orange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                              ],
                            ),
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

            const SizedBox(height: 24),
          ],
        ),
      );
    });
  }

  Widget _buildSimplePredictionForm(Map<String, dynamic> match) {
    final matchId = (match['matchId'] ?? '').toString();

    // Get or create controllers for this specific match
    if (!_reasonControllers.containsKey(matchId)) {
      _reasonControllers[matchId] = TextEditingController();
      _formKeys[matchId] = GlobalKey<FormState>();
      _selectedResults[matchId] = 'HOME_WIN';
    }

    final reasonController = _reasonControllers[matchId]!;
    final formKey = _formKeys[matchId]!;
    final selectedResult = _selectedResults[matchId]!;

    return Container(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Make Your Prediction',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            // Result Selection
            DropdownButtonFormField<String>(
              value: selectedResult,
              decoration: InputDecoration(
                labelText: 'Predicted Result',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'HOME_WIN', child: Text('Home Win')),
                DropdownMenuItem(value: 'AWAY_WIN', child: Text('Away Win')),
                DropdownMenuItem(value: 'DRAW', child: Text('Draw')),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedResults[matchId] = value ?? 'HOME_WIN';
                });
              },
            ),

            const SizedBox(height: 16),

            // Reason
            TextFormField(
              controller: reasonController,
              maxLines: 3,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: 'Reason for Prediction',
                hintText: 'Explain your prediction...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                final v = value?.trim() ?? '';
                if (v.isEmpty) return 'Please provide a reason';
                if (v.length < 10)
                  return 'Reason must be at least 10 characters';
                return null;
              },
            ),

            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;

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
                        predictedHomeScore: null,
                        predictedAwayScore: null,
                        reason: reasonController.text.trim(),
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
                    // Refresh the data to show the new prediction
                    await _predictionController
                        .getWeeklyMatchPredictionsByLeague();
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
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.05),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Prediction Submitted',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Result: ${prediction.predictedResult.replaceAll('_', ' ')}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(
            'Reason: ${prediction.reason}',
            style: const TextStyle(fontSize: 14, color: Colors.grey),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
