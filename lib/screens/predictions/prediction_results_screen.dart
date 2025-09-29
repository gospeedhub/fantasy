import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../widgets/skeleton_widgets.dart';
import '../../controllers/prediction_result_controller.dart';
import '../../models/prediction_result_model.dart';

class PredictionResultsScreen extends StatefulWidget {
  const PredictionResultsScreen({Key? key}) : super(key: key);

  @override
  State<PredictionResultsScreen> createState() =>
      _PredictionResultsScreenState();
}

class _PredictionResultsScreenState extends State<PredictionResultsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  late PredictionResultController _controller;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _controller = Get.put(PredictionResultController());
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Prediction Results',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        // actions: [
        //   IconButton(
        //     onPressed: _controller.refreshPredictionResults,
        //     icon: const Icon(Icons.refresh),
        //     tooltip: 'Refresh',
        //   ),
        // ],
      ),
      body: Column(
        children: [
          _buildTabSection(),
          _buildSearchAndFilterSection(),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading) {
                return const TeamListSkeleton();
              }

              if (_controller.errorMessage.isNotEmpty) {
                return _buildErrorState();
              }

              return TabBarView(
                controller: _tabController,
                children: [
                  _buildPredictionsList(0), // All
                  _buildPredictionsList(1), // Weekly
                  _buildPredictionsList(2), // Season
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildTabSection() {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: TabBar(
        controller: _tabController,
        indicatorColor: Theme.of(context).colorScheme.primary,
        labelColor: Theme.of(context).colorScheme.primary,
        unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
        indicatorWeight: 3,
        tabs: const [
          Tab(text: 'All'),
          Tab(text: 'Weekly'),
          Tab(text: 'Season'),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilterSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Search bar
          TextField(
            controller: _searchController,
            onChanged: _controller.updateSearchQuery,
            decoration: InputDecoration(
              hintText: 'Search predictions...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _controller.filter.searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _controller.updateSearchQuery('');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.primaryColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('all', 'All'),
                const SizedBox(width: 8),
                _buildFilterChip('correct', 'Correct'),
                const SizedBox(width: 8),
                _buildFilterChip('incorrect', 'Incorrect'),
                const SizedBox(width: 8),
                _buildFilterChip('pending', 'Pending'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    return Obx(() {
      final isSelected = _controller.filter.statusFilter == value;
      return FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          _controller.updateStatusFilter(value);
        },
        selectedColor: AppTheme.primaryColor.withOpacity(0.2),
        checkmarkColor: AppTheme.primaryColor,
        labelStyle: TextStyle(
          color: isSelected
              ? AppTheme.primaryColor
              : Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      );
    });
  }

  Widget _buildPredictionsList(int tabIndex) {
    return Obx(() {
      final predictions = _controller.getFilteredPredictions(tabIndex);

      if (predictions.isEmpty) {
        return _buildEmptyState();
      }

      return RefreshIndicator(
        onRefresh: _controller.refreshPredictionResults,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: predictions.length,
          itemBuilder: (context, index) {
            final prediction = predictions[index];
            return _buildPredictionCard(prediction);
          },
        ),
      );
    });
  }

  Widget _buildPredictionCard(PredictionResult prediction) {
    final predictionIcon = _controller.getPredictionIcon(prediction.iconName);
    final predictionColor = _controller.getPredictionColor(
      prediction.colorName,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
                : Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: predictionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(predictionIcon, color: predictionColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prediction.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        prediction.subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Prediction details by category
            _buildPredictionDetailsByCategory(prediction),

            // Points and date row
            const SizedBox(height: 12),
            Row(
              children: [
                if (prediction.pointsAwarded > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.stars, color: Colors.green, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '+${prediction.pointsAwarded} pts',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    _controller.formatDate(prediction.createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionDetailsByCategory(PredictionResult prediction) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.withOpacity(0.1)
            : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Match Result Prediction
          _buildMatchResultPrediction(prediction),

          // Correct Score Prediction (if available)
          if (_hasCorrectScorePrediction(prediction)) ...[
            const SizedBox(height: 12),
            _buildCorrectScorePrediction(prediction),
          ],

          // More Options Results (if available)
          if (prediction.moreOptions != null &&
              prediction.moreOptions!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildMoreOptionsResults(prediction),
          ],
        ],
      ),
    );
  }

  Widget _buildMatchResultPrediction(PredictionResult prediction) {
    final predictedResult = _parseMatchResult(prediction.prediction);
    final actualResult = prediction.actualResult != null
        ? _parseMatchResult(prediction.actualResult!)
        : null;
    final isCorrect = actualResult != null && predictedResult == actualResult;

    return _buildPredictionCategory(
      title: 'Match Result',
      predictedValue: predictedResult,
      actualValue: actualResult,
      isCorrect: isCorrect,
    );
  }

  Widget _buildCorrectScorePrediction(PredictionResult prediction) {
    final predictedScore =
        '${prediction.predictedHomeScore} - ${prediction.predictedAwayScore}';
    final actualScore =
        prediction.actualHomeScore != null && prediction.actualAwayScore != null
        ? '${prediction.actualHomeScore} - ${prediction.actualAwayScore}'
        : null;
    final isCorrect =
        actualScore != null &&
        prediction.predictedHomeScore == prediction.actualHomeScore &&
        prediction.predictedAwayScore == prediction.actualAwayScore;

    return _buildPredictionCategory(
      title: 'Correct Score',
      predictedValue: predictedScore,
      actualValue: actualScore,
      isCorrect: isCorrect,
    );
  }

  Widget _buildPredictionCategory({
    required String title,
    required String predictedValue,
    required String? actualValue,
    required bool isCorrect,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isCorrect
            ? Colors.green.withOpacity(0.1)
            : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isCorrect
              ? Colors.green.withOpacity(0.3)
              : Colors.red.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  predictedValue,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (actualValue != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Results:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    actualValue,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: isCorrect ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 8),
          Icon(
            isCorrect ? Icons.check_circle : Icons.cancel,
            size: 20,
            color: isCorrect ? Colors.green : Colors.red,
          ),
        ],
      ),
    );
  }

  bool _hasCorrectScorePrediction(PredictionResult prediction) {
    // Check if both predicted scores are available
    return prediction.predictedHomeScore != null &&
        prediction.predictedAwayScore != null;
  }

  String _parseMatchResult(String result) {
    // Convert score format to match result
    if (result.contains('-')) {
      final parts = result.split('-');
      if (parts.length == 2) {
        final homeScore = int.tryParse(parts[0]);
        final awayScore = int.tryParse(parts[1]);

        if (homeScore != null && awayScore != null) {
          if (homeScore > awayScore) return 'Home Win';
          if (awayScore > homeScore) return 'Away Win';
          return 'Draw';
        }
      }
    }

    // Handle text results
    if (result.toUpperCase().contains('HOME')) return 'Home Win';
    if (result.toUpperCase().contains('AWAY')) return 'Away Win';
    if (result.toUpperCase().contains('DRAW')) return 'Draw';

    return result; // Return as-is if can't parse
  }

  Widget _buildMoreOptionsResults(PredictionResult prediction) {
    if (prediction.moreOptions == null || prediction.moreOptions!.isEmpty) {
      return const SizedBox.shrink();
    }

    // Filter out null/empty values
    final validOptions = prediction.moreOptions!.entries
        .where(
          (entry) => entry.value != null && entry.value.toString().isNotEmpty,
        )
        .toList();

    if (validOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'More Options:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        ...validOptions.map((entry) {
          final key = entry.key;
          final predictedValue = entry.value.toString();
          final actualValue = prediction.actualMoreOptions?[key];
          final isCorrect = _isMoreOptionCorrect(
            key,
            predictedValue,
            actualValue,
          );

          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isCorrect
                  ? Colors.green.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isCorrect
                    ? Colors.green.withOpacity(0.3)
                    : Colors.red.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatMoreOptionLabel(key),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        predictedValue,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (actualValue != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Results:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatActualValue(key, actualValue),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: isCorrect ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Results:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pending',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Icon(
                  isCorrect ? Icons.check_circle : Icons.cancel,
                  size: 20,
                  color: isCorrect ? Colors.green : Colors.red,
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }

  String _formatMoreOptionLabel(String key) {
    switch (key) {
      case 'totalGoals':
        return 'Total Goals';
      case 'bothTeamsToScore':
        return 'Both Teams Score';
      case 'corners':
        return 'Corners';
      case 'firstHalfGoals':
        return 'First Half Goals';
      case 'cards':
        return 'Cards';
      default:
        return key.replaceAll(RegExp(r'([A-Z])'), ' \$1').trim();
    }
  }

  String _formatActualValue(String key, dynamic actualValue) {
    switch (key) {
      case 'bothTeamsToScore':
        return actualValue ? 'Yes' : 'No';
      case 'totalGoals':
      case 'corners':
        return actualValue.toString();
      default:
        return actualValue.toString();
    }
  }

  bool _isMoreOptionCorrect(
    String key,
    dynamic predictedValue,
    dynamic actualValue,
  ) {
    if (actualValue == null) return false;

    switch (key) {
      case 'totalGoals':
        return _isOverUnderCorrect(predictedValue, actualValue);
      case 'corners':
        return _isOverUnderCorrect(predictedValue, actualValue);
      case 'bothTeamsToScore':
        return _isBothTeamsToScoreCorrect(predictedValue, actualValue);
      default:
        return predictedValue == actualValue;
    }
  }

  bool _isOverUnderCorrect(String predictedValue, int actualValue) {
    if (predictedValue.startsWith('Over')) {
      final threshold = double.parse(predictedValue.split(' ')[1]);
      return actualValue > threshold;
    } else if (predictedValue.startsWith('Under')) {
      final threshold = double.parse(predictedValue.split(' ')[1]);
      return actualValue < threshold;
    }
    return false;
  }

  bool _isBothTeamsToScoreCorrect(String predictedValue, bool actualValue) {
    final predictedBool = predictedValue.toLowerCase() == 'yes';
    return predictedBool == actualValue;
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.analytics_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No predictions found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start making predictions to see your results here',
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            'Error Loading Results',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _controller.errorMessage,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _controller.refreshPredictionResults,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
