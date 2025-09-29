import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import '../../widgets/skeleton_widgets.dart';

class SeasonWinnerPredictionScreen extends StatefulWidget {
  final bool showAppBar;

  const SeasonWinnerPredictionScreen({Key? key, this.showAppBar = true})
    : super(key: key);

  @override
  State<SeasonWinnerPredictionScreen> createState() =>
      _SeasonWinnerPredictionScreenState();
}

class _SeasonWinnerPredictionScreenState
    extends State<SeasonWinnerPredictionScreen> {
  final PredictionController _predictionController =
      Get.find<PredictionController>();

  // Form controllers
  final TextEditingController _goalsController = TextEditingController();
  final TextEditingController _topScorerController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Form state
  bool _isEditing = false;
  String? _selectedTeamId;
  String? _selectedTeamName;

  @override
  void initState() {
    super.initState();
    // Defer loading to the end of first frame to avoid build-time Obx updates.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await Future.wait([
          _predictionController.getSeasonWinnerPrediction(),
          _predictionController.getPremierLeagueTeams(),
        ]);
      } catch (e) {
        debugPrint('[ERROR] SeasonWinner: load error: $e');
      }
    });
  }

  @override
  void dispose() {
    _goalsController.dispose();
    _topScorerController.dispose();
    super.dispose();
  }

  void _startEditing() {
    final prediction = _predictionController.currentSeasonPrediction.value;
    if (prediction != null) {
      _selectedTeamId = prediction.predictedTeamId;
      _selectedTeamName = prediction.predictedTeamName;
      _goalsController.text = prediction.predictedGoals?.toString() ?? '';
      _topScorerController.text = prediction.topScorer ?? '';
    }
    setState(() {
      _isEditing = true;
    });
  }

  Future<void> _retryLoadingTeams() async {
    try {
      await _predictionController.getPremierLeagueTeams();
    } catch (e) {
      debugPrint('[ERROR] Error retrying team load: $e');
    }
  }

  void _cancelEditing() {
    setState(() {
      _isEditing = false;
    });
    _goalsController.clear();
    _topScorerController.clear();
    _selectedTeamId = null;
    _selectedTeamName = null;
  }

  Future<void> _submitPrediction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTeamId == null) {
      Get.snackbar(
        'Error',
        'Please select a team',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
      return;
    }

    final success = await _predictionController.createSeasonWinnerPrediction(
      predictedTeamId: _selectedTeamId!,
      predictedTeamName: _selectedTeamName!,
      predictedGoals: _goalsController.text.isNotEmpty
          ? int.tryParse(_goalsController.text)
          : null,
      topScorer: _topScorerController.text.isNotEmpty
          ? _topScorerController.text.trim()
          : null,
    );

    if (success) {
      Get.snackbar(
        'Success',
        'Season prediction submitted successfully!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
      setState(() {
        _isEditing = false;
      });
      // Refresh the data
      await _predictionController.getSeasonWinnerPrediction();
    } else {
      Get.snackbar(
        'Error',
        _predictionController.errorMessage.value,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_predictionController.isLoading.value) {
        return const TeamListSkeleton();
      }

      final prediction = _predictionController.currentSeasonPrediction.value;

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: widget.showAppBar
            ? AppBar(
                title: Text(
                  'Season Winner',
                  style: GoogleFonts.poppins(
                    fontSize: 23,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                iconTheme: const IconThemeData(color: Colors.white),
                elevation: 0,
                centerTitle: true,
                iconTheme: const IconThemeData(color: Colors.white),
              )
            : null,
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.black.withOpacity(0.3)
                          : Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.blue.withOpacity(0.2)
                            : Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.emoji_events, color: Colors.blue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your Season Winner Prediction',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: _isEditing
                          ? null
                          : () {
                              _startEditing();
                            },
                      icon: const Icon(Icons.edit, size: 16),
                      label: Text(
                        _isEditing
                            ? 'Editing...'
                            : (prediction == null
                                  ? 'Make Prediction'
                                  : 'Edit Prediction'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: _isEditing
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Body
              Expanded(
                child: _isEditing
                    ? _buildEditingForm()
                    : prediction == null
                    ? Center(
                        child: Text(
                          'No season prediction yet.\nTap "Make Prediction" to add one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.blue.withOpacity(0.1)
                              : Colors.blue.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.blue.withOpacity(0.3)
                                : Colors.blue.withOpacity(0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.sports_soccer,
                                  color: Colors.blue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    prediction.predictedTeamName,
                                    maxLines: 2,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.blue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const SizedBox(height: 8),
                            if (prediction.predictedGoals != null)
                              Text(
                                'Predicted Goals: ${prediction.predictedGoals}',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            if (prediction.topScorer != null)
                              Text(
                                'Top Scorer: ${prediction.topScorer}',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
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
    });
  }

  // =========================
  // Editing Form
  // =========================
  Widget _buildEditingForm() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.black.withOpacity(0.3)
                        : Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Season Winner Prediction',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Team Selection
                  Text(
                    'Select Champion Team',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Obx(() {
                    final teams = _predictionController.teams;
                    final isLoading = _predictionController.isLoading.value;

                    if (isLoading) {
                      return Container(
                        height: 60,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Loading teams...',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (teams.isEmpty) {
                      return Container(
                        height: 100,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.error,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'No teams available',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton(
                                onPressed: _retryLoadingTeams,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.error,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onError,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                                child: const Text(
                                  'Retry',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    // Filter out teams without an ID to prevent null cast issues
                    final validTeams = teams
                        .where((t) => t['id'] != null)
                        .toList();

                    return DropdownButtonFormField<String>(
                      isExpanded: true, // field can use full width safely
                      value: _selectedTeamId,
                      decoration: InputDecoration(
                        labelText: 'Choose Team',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),

                      // MENU ITEMS: compact widgets (NO Expanded/Flexible)
                      items: validTeams.map((team) {
                        final id = team['id'].toString();
                        final name = team['name']?.toString() ?? 'Unknown Team';
                        final logo = team['logoUrl']?.toString();

                        return DropdownMenuItem<String>(
                          value: id,
                          child: Row(
                            mainAxisSize: MainAxisSize
                                .min, // important: compact for unbounded width pass
                            children: [
                              if (logo != null && logo.isNotEmpty)
                                Image.network(
                                  logo,
                                  width: 24,
                                  height: 24,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(Icons.sports_soccer, size: 20),
                                ),
                              if (logo != null && logo.isNotEmpty)
                                const SizedBox(width: 8),
                              // plain Text is fine here; no Expanded/Flexible
                              Text(name),
                            ],
                          ),
                        );
                      }).toList(),

                      // SELECTED DISPLAY: can be richer (field width is bounded)
                      selectedItemBuilder: (context) {
                        return validTeams.map((team) {
                          final name =
                              team['name']?.toString() ?? 'Unknown Team';
                          final logo = team['logoUrl']?.toString();
                          return Row(
                            children: [
                              if (logo != null && logo.isNotEmpty)
                                Image.network(
                                  logo,
                                  width: 22,
                                  height: 22,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(Icons.sports_soccer, size: 20),
                                ),
                              if (logo != null && logo.isNotEmpty)
                                const SizedBox(width: 8),
                              Expanded(
                                // safe here (bounded by field width)
                                child: Text(name, maxLines: 2),
                              ),
                            ],
                          );
                        }).toList();
                      },

                      onChanged: (value) {
                        setState(() {
                          _selectedTeamId = value;
                          final found = validTeams.firstWhereOrNull(
                            (team) => team['id']?.toString() == value,
                          );
                          _selectedTeamName = found?['name']?.toString();
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty)
                          return 'Please select a team';
                        return null;
                      },
                    );
                  }),

                  const SizedBox(height: 20),

                  // Predicted Goals
                  Text(
                    'Predicted Goals (Optional)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _goalsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'How many goals will they score?',
                      hintText: 'e.g., 85',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    validator: (value) {
                      if (value != null && value.isNotEmpty) {
                        final goals = int.tryParse(value);
                        if (goals == null || goals < 0) {
                          return 'Please enter a valid number';
                        }
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 20),

                  // Top Scorer
                  Text(
                    'Top Scorer (Optional)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _topScorerController,
                    decoration: InputDecoration(
                      labelText: 'Who will be their top scorer?',
                      hintText: 'e.g., Harry Kane',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  const SizedBox(height: 30),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _cancelEditing,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 16,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Obx(() {
                          final creating =
                              _predictionController.isCreatingPrediction.value;
                          return ElevatedButton(
                            onPressed: creating ? null : _submitPrediction,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: creating
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
