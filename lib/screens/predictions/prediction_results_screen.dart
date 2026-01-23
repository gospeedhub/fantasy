import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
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
      appBar: const MainAppBar(title: 'Prediction Results', showSearch: false),
      body: Column(
        children: [
          _buildTabSection(),
          _buildSearchAndFilterSection(),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading) {
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: Responsive.maxContentWidth(context),
                    ),
                    child: const TeamListSkeleton(),
                  ),
                );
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
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: TabBar(
            controller: _tabController,
            indicatorColor: Theme.of(context).colorScheme.primary,
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Theme.of(
              context,
            ).colorScheme.onSurfaceVariant,
            indicatorWeight: 3,
            labelStyle: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
              fontWeight: FontWeight.w400,
            ),
            tabs: const [
              Tab(text: 'All'),
              Tab(text: 'Weekly'),
              Tab(text: 'Season'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndFilterSection() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          padding: Responsive.responsivePadding(context),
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
                  hintStyle: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    size: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 22.0
                        : 24.0,
                  ),
                  suffixIcon: _controller.filter.searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            size: Responsive.isMobile(context)
                                ? 20.0
                                : Responsive.isTablet(context)
                                ? 22.0
                                : 24.0,
                          ),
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
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 16.0
                        : Responsive.isTablet(context)
                        ? 20.0
                        : 24.0,
                    vertical: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                ),
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 12.0
                    : Responsive.isTablet(context)
                    ? 16.0
                    : 20.0,
              ),
              // Filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('all', 'All'),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    _buildFilterChip('correct', 'Correct'),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    _buildFilterChip('incorrect', 'Incorrect'),
                    SizedBox(
                      width: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    _buildFilterChip('pending', 'Pending'),
                  ],
                ),
              ),
            ],
          ),
        ),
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
        labelStyle: GoogleFonts.poppins(
          fontSize: Responsive.responsiveFontSize(
            context,
            mobile: 12,
            tablet: 13,
            desktop: 14,
          ),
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
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.maxContentWidth(context),
            ),
            child: ListView.builder(
              padding: Responsive.responsivePadding(context),
              itemCount: predictions.length,
              itemBuilder: (context, index) {
                final prediction = predictions[index];
                return _buildPredictionCard(prediction);
              },
            ),
          ),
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
      margin: EdgeInsets.only(
        bottom: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
      ),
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
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(
                    Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 10.0
                        : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: predictionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    predictionIcon,
                    color: predictionColor,
                    size: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 22.0
                        : 24.0,
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 14.0
                      : 16.0,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prediction.title,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 16,
                            tablet: 17,
                            desktop: 18,
                          ),
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 2.0
                            : Responsive.isTablet(context)
                            ? 4.0
                            : 6.0,
                      ),
                      Text(
                        prediction.subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),

            // Prediction details by category
            _buildPredictionDetailsByCategory(prediction),

            // Points and date row
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            Row(
              children: [
                if (prediction.pointsAwarded > 0) ...[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.isMobile(context)
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                      vertical: Responsive.isMobile(context)
                          ? 4.0
                          : Responsive.isTablet(context)
                          ? 6.0
                          : 8.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.stars,
                          color: Colors.green,
                          size: Responsive.isMobile(context)
                              ? 16.0
                              : Responsive.isTablet(context)
                              ? 18.0
                              : 20.0,
                        ),
                        SizedBox(
                          width: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 6.0
                              : 8.0,
                        ),
                        Text(
                          '+${prediction.pointsAwarded} pts',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            fontWeight: FontWeight.w600,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 14.0
                        : 16.0,
                  ),
                ],
                Expanded(
                  child: Text(
                    _controller.formatDate(prediction.createdAt),
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 12,
                        tablet: 13,
                        desktop: 14,
                      ),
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
      padding: EdgeInsets.all(
        Responsive.isMobile(context)
            ? 12.0
            : Responsive.isTablet(context)
            ? 16.0
            : 20.0,
      ),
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
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            _buildCorrectScorePrediction(prediction),
          ],

          // More Options Results (if available)
          if (prediction.moreOptions != null &&
              prediction.moreOptions!.isNotEmpty) ...[
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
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
      padding: EdgeInsets.all(
        Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 10.0
            : 12.0,
      ),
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
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 4.0
                      : Responsive.isTablet(context)
                      ? 6.0
                      : 8.0,
                ),
                Text(
                  predictedValue,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (actualValue != null) ...[
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Results:',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 12,
                        tablet: 13,
                        desktop: 14,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 4.0
                        : Responsive.isTablet(context)
                        ? 6.0
                        : 8.0,
                  ),
                  Text(
                    actualValue,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      fontWeight: FontWeight.w500,
                      color: isCorrect ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(
            width: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
          ),
          Icon(
            isCorrect ? Icons.check_circle : Icons.cancel,
            size: Responsive.isMobile(context)
                ? 20.0
                : Responsive.isTablet(context)
                ? 22.0
                : 24.0,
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
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
        ),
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
            margin: EdgeInsets.only(
              bottom: Responsive.isMobile(context)
                  ? 6.0
                  : Responsive.isTablet(context)
                  ? 8.0
                  : 10.0,
            ),
            padding: EdgeInsets.all(
              Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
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
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 12,
                            tablet: 13,
                            desktop: 14,
                          ),
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 4.0
                            : Responsive.isTablet(context)
                            ? 6.0
                            : 8.0,
                      ),
                      Text(
                        predictedValue,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (actualValue != null) ...[
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 10.0
                        : 12.0,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Results:',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 6.0
                              : 8.0,
                        ),
                        Text(
                          _formatActualValue(key, actualValue),
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
                            color: isCorrect ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 10.0
                        : 12.0,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Results:',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 6.0
                              : 8.0,
                        ),
                        Text(
                          'Pending',
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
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
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                Icon(
                  isCorrect ? Icons.check_circle : Icons.cancel,
                  size: Responsive.isMobile(context)
                      ? 20.0
                      : Responsive.isTablet(context)
                      ? 22.0
                      : 24.0,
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
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.analytics_outlined,
              size: Responsive.isMobile(context)
                  ? 64.0
                  : Responsive.isTablet(context)
                  ? 72.0
                  : 80.0,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'No predictions found',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Text(
              'Start making predictions to see your results here',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: Responsive.isMobile(context)
                  ? 64.0
                  : Responsive.isTablet(context)
                  ? 72.0
                  : 80.0,
              color: Theme.of(context).colorScheme.error,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'Error Loading Results',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Text(
              _controller.errorMessage,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            ElevatedButton(
              onPressed: _controller.refreshPredictionResults,
              style: ElevatedButton.styleFrom(
                padding: Responsive.responsivePadding(context),
              ),
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
