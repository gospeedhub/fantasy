import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/prediction_controller.dart';
import '../../models/prediction_model.dart';
import '../../theme/theme.dart';

class WeeklyMatchPredictionScreen extends StatefulWidget {
  final String leagueId;
  final String leagueName;

  const WeeklyMatchPredictionScreen({
    Key? key,
    required this.leagueId,
    required this.leagueName,
  }) : super(key: key);

  @override
  State<WeeklyMatchPredictionScreen> createState() => _WeeklyMatchPredictionScreenState();
}

class _WeeklyMatchPredictionScreenState extends State<WeeklyMatchPredictionScreen> {
  final PredictionController _predictionController = Get.find<PredictionController>();
  
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _homeScoreController = TextEditingController();
  final TextEditingController _awayScoreController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  
  String _selectedResult = 'HOME_WIN';
  Map<String, dynamic>? _selectedMatch;
  bool _includeScorePrediction = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await _predictionController.getUpcomingMatchesForPrediction(widget.leagueId);
    await _predictionController.getWeeklyMatchPredictionsByLeague(widget.leagueId);
  }

  Future<void> _submitPrediction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMatch == null) {
      Get.snackbar(
        'Error',
        'Please select a match',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    final success = await _predictionController.createWeeklyMatchPrediction(
      leagueId: widget.leagueId,
      matchId: _selectedMatch!['matchId'],
      homeTeamId: _selectedMatch!['homeTeamId'],
      homeTeamName: _selectedMatch!['homeTeamName'] ?? 'Home Team',
      awayTeamId: _selectedMatch!['awayTeamId'],
      awayTeamName: _selectedMatch!['awayTeamName'] ?? 'Away Team',
      predictedResult: _selectedResult,
      predictedHomeScore: _includeScorePrediction && _homeScoreController.text.isNotEmpty
          ? int.tryParse(_homeScoreController.text)
          : null,
      predictedAwayScore: _includeScorePrediction && _awayScoreController.text.isNotEmpty
          ? int.tryParse(_awayScoreController.text)
          : null,
      reason: _reasonController.text.trim(),
      matchKickoff: DateTime.parse(_selectedMatch!['kickoff']),
    );

    if (success) {
      Get.snackbar(
        'Success',
        'Match prediction submitted successfully!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
      Get.back();
    } else {
      Get.snackbar(
        'Error',
        _predictionController.errorMessage.value,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  String _formatKickoffTime(String kickoffString) {
    try {
      final kickoff = DateTime.parse(kickoffString);
      return '${kickoff.day}/${kickoff.month}/${kickoff.year} at ${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return kickoffString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Match Predictions'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Obx(() {
        if (_predictionController.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final upcomingMatches = _predictionController.upcomingMatches;
        final unpredictedMatches = _predictionController.getUnpredictedUpcomingMatches();
        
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
                    colors: [AppTheme.primaryColor, AppTheme.primaryColor.withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.leagueName,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Predict match outcomes and earn points',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Match Selection
              const Text(
                'Select Match',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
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
                      Icon(
                        Icons.info_outline,
                        color: Colors.orange,
                        size: 48,
                      ),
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
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Match List
                ...unpredictedMatches.map((match) {
                  final isSelected = _selectedMatch?['matchId'] == match['matchId'];
                  final kickoffTime = _formatKickoffTime(match['kickoff']);
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      color: isSelected ? AppTheme.primaryColor.withOpacity(0.05) : Colors.white,
                    ),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedMatch = match;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    match['homeTeamName'] ?? 'Home Team',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Text(
                                    'VS',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    match['awayTeamName'] ?? 'Away Team',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Kickoff: $kickoffTime',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            if (match['gameweek'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Gameweek ${match['gameweek']}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ],
              
              const SizedBox(height: 24),
              
              // Prediction Form
              if (_selectedMatch != null) ...[
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Match Prediction',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Result Selection
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonFormField<String>(
                          value: _selectedResult,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            hintText: 'Select result',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'HOME_WIN',
                              child: Text('Home Win'),
                            ),
                            DropdownMenuItem(
                              value: 'AWAY_WIN',
                              child: Text('Away Win'),
                            ),
                            DropdownMenuItem(
                              value: 'DRAW',
                              child: Text('Draw'),
                            ),
                          ],
                          onChanged: (String? value) {
                            setState(() {
                              _selectedResult = value!;
                            });
                          },
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Score Prediction Toggle
                      Row(
                        children: [
                          Checkbox(
                            value: _includeScorePrediction,
                            onChanged: (bool? value) {
                              setState(() {
                                _includeScorePrediction = value ?? false;
                              });
                            },
                          ),
                          const Text(
                            'Include score prediction (bonus points)',
                            style: TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
                      
                      if (_includeScorePrediction) ...[
                        const SizedBox(height: 16),
                        
                        // Score Prediction Fields
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _homeScoreController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Home Score',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                validator: (value) {
                                  if (_includeScorePrediction && (value == null || value.isEmpty)) {
                                    return 'Required';
                                  }
                                  if (value != null && value.isNotEmpty) {
                                    final score = int.tryParse(value);
                                    if (score == null || score < 0) {
                                      return 'Invalid score';
                                    }
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            const Text(
                              '-',
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _awayScoreController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Away Score',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                validator: (value) {
                                  if (_includeScorePrediction && (value == null || value.isEmpty)) {
                                    return 'Required';
                                  }
                                  if (value != null && value.isNotEmpty) {
                                    final score = int.tryParse(value);
                                    if (score == null || score < 0) {
                                      return 'Invalid score';
                                    }
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                      
                      const SizedBox(height: 24),
                      
                      const Text(
                        'Reason for Prediction',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      TextFormField(
                        controller: _reasonController,
                        maxLines: 4,
                        maxLength: 500,
                        decoration: InputDecoration(
                          hintText: 'Explain your prediction...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: AppTheme.primaryColor),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please provide a reason for your prediction';
                          }
                          if (value.trim().length < 10) {
                            return 'Reason must be at least 10 characters long';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 32),
                      
                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: Obx(() {
                          return ElevatedButton(
                            onPressed: _predictionController.isCreatingPrediction.value
                                ? null
                                : _submitPrediction,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: _predictionController.isCreatingPrediction.value
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Submit Prediction',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _homeScoreController.dispose();
    _awayScoreController.dispose();
    super.dispose();
  }
}
