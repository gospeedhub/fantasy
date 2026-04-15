import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../controllers/prediction_controller.dart';
import '../../services/toast_service.dart';
import '../../theme/theme.dart';
import '../../utils/network_config.dart';
import '../../widgets/skeleton_widgets.dart';
import '../../routes/app_router.dart';

class SeasonWinnerPredictionScreen extends StatefulWidget {
  final bool showAppBar;

  const SeasonWinnerPredictionScreen({Key? key, this.showAppBar = true})
    : super(key: key);

  @override
  State<SeasonWinnerPredictionScreen> createState() =>
      _SeasonWinnerPredictionScreenState();
}

class _SeasonWinnerPredictionScreenState
    extends State<SeasonWinnerPredictionScreen>
    with AutomaticKeepAliveClientMixin {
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
  bool get wantKeepAlive => true;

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

  /// Raw logo path from [PredictionController.teams] (`logo` or `logoUrl`).
  String? _rawLogoUrlForTeamId(String teamId) {
    for (final t in _predictionController.teams) {
      if (t['id']?.toString() == teamId) {
        final logo = t['logo']?.toString() ?? t['logoUrl']?.toString();
        if (logo != null && logo.isNotEmpty) return logo;
      }
    }
    return null;
  }

  Widget _buildPredictedTeamBadge(BuildContext context, String teamId) {
    final resolved = NetworkConfig.resolveTeamLogoUrl(
      _rawLogoUrlForTeamId(teamId),
    );
    final size = Responsive.isMobile(context)
        ? 36.0
        : Responsive.isTablet(context)
        ? 40.0
        : 44.0;
    final iconSize = Responsive.isMobile(context)
        ? 20.0
        : Responsive.isTablet(context)
        ? 22.0
        : 24.0;
    if (resolved != null && resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          resolved,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              Icon(Icons.sports_soccer, color: Colors.blue, size: iconSize),
        ),
      );
    }
    return Icon(Icons.sports_soccer, color: Colors.blue, size: iconSize);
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
      ToastService.showError('Please select a team.');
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
      ToastService.showSuccess('Season prediction submitted successfully!');
      setState(() {
        _isEditing = false;
      });
      // Refresh the data
      await _predictionController.getSeasonWinnerPrediction();
    } else {
      ToastService.showError(
        _predictionController.errorMessage.value.isNotEmpty
            ? _predictionController.errorMessage.value
            : 'Failed to submit prediction. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    return Obx(() {
      if (_predictionController.showBootstrapSkeleton) {
        return const TeamListSkeleton();
      }
      if (_predictionController.showPredictionBootstrapError) {
        return _buildPredictionErrorState();
      }

      final prediction = _predictionController.currentSeasonPrediction.value;
      final isRefreshing =
          _predictionController.isPredictionBackgroundRefreshing;

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: widget.showAppBar
            ? const MainAppBar(
                title: 'Season Winner',
                showSearch: false,
                showBackWhenNoStack: true,
                fallbackBackRoute: AppRoutes.predictions,
              )
            : null,
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: () => _predictionController.loadAllPredictionData(
                forceRefresh: true,
              ),
              color: AppTheme.primaryColor,
              backgroundColor: Theme.of(context).colorScheme.surface,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: Responsive.responsivePadding(context),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: Responsive.maxContentWidth(context),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header card
                        Container(
                          width: double.infinity,
                          padding: Responsive.responsivePadding(context),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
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
                                padding: EdgeInsets.all(
                                  Responsive.isMobile(context)
                                      ? 10.0
                                      : Responsive.isTablet(context)
                                      ? 12.0
                                      : 14.0,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.blue.withOpacity(0.2)
                                      : Colors.blue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.emoji_events,
                                  color: Colors.blue,
                                  size: Responsive.isMobile(context)
                                      ? 24.0
                                      : Responsive.isTablet(context)
                                      ? 26.0
                                      : 28.0,
                                ),
                              ),
                              SizedBox(
                                width: Responsive.isMobile(context)
                                    ? 12.0
                                    : Responsive.isTablet(context)
                                    ? 16.0
                                    : 20.0,
                              ),
                              Expanded(
                                child: Text(
                                  'Your Season Winner Prediction',
                                  style: GoogleFonts.poppins(
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 18,
                                      tablet: 20,
                                      desktop: 22,
                                    ),
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: Responsive.isMobile(context)
                                    ? 8.0
                                    : Responsive.isTablet(context)
                                    ? 10.0
                                    : 12.0,
                              ),
                              if (prediction == null)
                                TextButton.icon(
                                  onPressed: _isEditing
                                      ? null
                                      : () {
                                          _startEditing();
                                        },
                                  icon: Icon(
                                    Icons.edit,
                                    size: Responsive.isMobile(context)
                                        ? 16.0
                                        : Responsive.isTablet(context)
                                        ? 18.0
                                        : 20.0,
                                  ),
                                  label: Text(
                                    _isEditing
                                        ? 'Editing...'
                                        : 'Make Prediction',
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 12,
                                        tablet: 13,
                                        desktop: 14,
                                      ),
                                      color: Colors.white,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    backgroundColor: _isEditing
                                        ? Colors.black87
                                        : Colors.blue,
                                    foregroundColor: Colors.white,
                                    disabledForegroundColor: Colors.white,
                                    disabledBackgroundColor: Colors.black87,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: Responsive.isMobile(context)
                                          ? 8.0
                                          : Responsive.isTablet(context)
                                          ? 12.0
                                          : 16.0,
                                      vertical: Responsive.isMobile(context)
                                          ? 4.0
                                          : Responsive.isTablet(context)
                                          ? 6.0
                                          : 8.0,
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: Responsive.isMobile(context)
                                        ? 10.0
                                        : Responsive.isTablet(context)
                                        ? 12.0
                                        : 14.0,
                                    vertical: Responsive.isMobile(context)
                                        ? 6.0
                                        : Responsive.isTablet(context)
                                        ? 8.0
                                        : 10.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.lock_outline,
                                        size: Responsive.isMobile(context)
                                            ? 16.0
                                            : Responsive.isTablet(context)
                                            ? 18.0
                                            : 20.0,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                      SizedBox(
                                        width: Responsive.isMobile(context)
                                            ? 6.0
                                            : 8.0,
                                      ),
                                      Text(
                                        'Locked',
                                        style: GoogleFonts.poppins(
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 12,
                                                tablet: 13,
                                                desktop: 14,
                                              ),
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),

                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 16.0
                              : Responsive.isTablet(context)
                              ? 20.0
                              : 24.0,
                        ),

                        // Body
                        _isEditing
                            ? _buildEditingForm()
                            : prediction == null
                            ? Center(
                                child: Padding(
                                  padding: Responsive.responsivePadding(
                                    context,
                                  ),
                                  child: Text(
                                    'No season prediction yet.\nTap "Make Prediction" to add one.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 14,
                                        tablet: 15,
                                        desktop: 16,
                                      ),
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                width: double.infinity,
                                padding: Responsive.responsivePadding(context),
                                decoration: BoxDecoration(
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.blue.withOpacity(0.1)
                                      : Colors.blue.withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.blue.withOpacity(0.3)
                                        : Colors.blue.withOpacity(0.2),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        _buildPredictedTeamBadge(
                                          context,
                                          prediction.predictedTeamId,
                                        ),
                                        SizedBox(
                                          width: Responsive.isMobile(context)
                                              ? 8.0
                                              : Responsive.isTablet(context)
                                              ? 10.0
                                              : 12.0,
                                        ),
                                        Expanded(
                                          child: Text(
                                            prediction.predictedTeamName,
                                            maxLines: 2,
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.bold,
                                              fontSize:
                                                  Responsive.responsiveFontSize(
                                                    context,
                                                    mobile: 16,
                                                    tablet: 17,
                                                    desktop: 18,
                                                  ),
                                              color: Colors.blue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(
                                      height: Responsive.isMobile(context)
                                          ? 8.0
                                          : Responsive.isTablet(context)
                                          ? 10.0
                                          : 12.0,
                                    ),
                                    if (prediction.predictedGoals != null)
                                      Text(
                                        'Predicted Goals: ${prediction.predictedGoals}',
                                        style: GoogleFonts.poppins(
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 14,
                                                tablet: 15,
                                                desktop: 16,
                                              ),
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    if (prediction.topScorer != null) ...[
                                      SizedBox(
                                        height: Responsive.isMobile(context)
                                            ? 4.0
                                            : Responsive.isTablet(context)
                                            ? 6.0
                                            : 8.0,
                                      ),
                                      Text(
                                        'Top Scorer: ${prediction.topScorer}',
                                        style: GoogleFonts.poppins(
                                          fontSize:
                                              Responsive.responsiveFontSize(
                                                context,
                                                mobile: 14,
                                                tablet: 15,
                                                desktop: 16,
                                              ),
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (isRefreshing)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildPredictionErrorState() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 56, color: Colors.orange),
            const SizedBox(height: 12),
            Text(
              _predictionController.predictionBootstrapError.value,
              textAlign: TextAlign.center,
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
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _predictionController.loadAllPredictionData(
                forceRefresh: true,
              ),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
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
              padding: EdgeInsets.all(
                Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 24.0
                    : 28.0,
              ),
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
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 20,
                        tablet: 22,
                        desktop: 24,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 32.0,
                  ),

                  // Team Selection
                  Text(
                    'Select Champion Team',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),

                  Obx(() {
                    final teams = _predictionController.teams;
                    final isLoading = _predictionController.isLoading.value;

                    if (isLoading) {
                      return Container(
                        height: Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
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
                              SizedBox(
                                width: Responsive.isMobile(context)
                                    ? 20.0
                                    : Responsive.isTablet(context)
                                    ? 22.0
                                    : 24.0,
                                height: Responsive.isMobile(context)
                                    ? 20.0
                                    : Responsive.isTablet(context)
                                    ? 22.0
                                    : 24.0,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(
                                width: Responsive.isMobile(context)
                                    ? 12.0
                                    : Responsive.isTablet(context)
                                    ? 16.0
                                    : 20.0,
                              ),
                              Text(
                                'Loading teams...',
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 14,
                                    tablet: 15,
                                    desktop: 16,
                                  ),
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
                        height: Responsive.isMobile(context)
                            ? 100.0
                            : Responsive.isTablet(context)
                            ? 120.0
                            : 140.0,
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
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 14,
                                    tablet: 15,
                                    desktop: 16,
                                  ),
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              SizedBox(
                                height: Responsive.isMobile(context)
                                    ? 8.0
                                    : Responsive.isTablet(context)
                                    ? 12.0
                                    : 16.0,
                              ),
                              ElevatedButton(
                                onPressed: _retryLoadingTeams,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.error,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onError,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: Responsive.isMobile(context)
                                        ? 16.0
                                        : Responsive.isTablet(context)
                                        ? 20.0
                                        : 24.0,
                                    vertical: Responsive.isMobile(context)
                                        ? 8.0
                                        : Responsive.isTablet(context)
                                        ? 10.0
                                        : 12.0,
                                  ),
                                ),
                                child: Text(
                                  'Retry',
                                  style: GoogleFonts.poppins(
                                    fontSize: Responsive.responsiveFontSize(
                                      context,
                                      mobile: 12,
                                      tablet: 13,
                                      desktop: 14,
                                    ),
                                  ),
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

                    return Align(
                      alignment: Alignment.centerLeft,
                      child: IntrinsicWidth(
                        child: DropdownButtonFormField<String>(
                          isExpanded:
                              false, // Menu width will match content size
                          value: _selectedTeamId,
                          decoration: InputDecoration(
                            labelText: 'Choose Team',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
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
                                  ? 14.0
                                  : 16.0,
                            ),
                          ),

                          // MENU ITEMS: compact widgets (NO Expanded/Flexible)
                          items: validTeams.map((team) {
                            final id = team['id'].toString();
                            final name = team['name']?.toString() ?? 'Pending';
                            final logo =
                                team['logo']?.toString() ??
                                team['logoUrl']?.toString();

                            return DropdownMenuItem<String>(
                              value: id,
                              child: Row(
                                mainAxisSize: MainAxisSize
                                    .min, // important: compact for unbounded width pass
                                children: [
                                  if (logo != null && logo.isNotEmpty)
                                    Image.network(
                                      logo,
                                      width: Responsive.isMobile(context)
                                          ? 24.0
                                          : Responsive.isTablet(context)
                                          ? 28.0
                                          : 32.0,
                                      height: Responsive.isMobile(context)
                                          ? 24.0
                                          : Responsive.isTablet(context)
                                          ? 28.0
                                          : 32.0,
                                      errorBuilder:
                                          (context, error, stackTrace) => Icon(
                                            Icons.sports_soccer,
                                            size: Responsive.isMobile(context)
                                                ? 20.0
                                                : Responsive.isTablet(context)
                                                ? 24.0
                                                : 28.0,
                                          ),
                                    ),
                                  if (logo != null && logo.isNotEmpty)
                                    SizedBox(
                                      width: Responsive.isMobile(context)
                                          ? 8.0
                                          : Responsive.isTablet(context)
                                          ? 10.0
                                          : 12.0,
                                    ),
                                  // plain Text is fine here; no Expanded/Flexible
                                  // plain Text is fine here
                                  Text(
                                    name,
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 14,
                                        tablet: 15,
                                        desktop: 16,
                                      ),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            );
                          }).toList(),

                          // SELECTED DISPLAY: can be richer (field width is bounded)
                          selectedItemBuilder: (context) {
                            return validTeams.map((team) {
                              final name =
                                  team['name']?.toString() ?? 'Pending';
                              final logo =
                                  team['logo']?.toString() ??
                                  team['logoUrl']?.toString();
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (logo != null && logo.isNotEmpty)
                                    Image.network(
                                      logo,
                                      width: Responsive.isMobile(context)
                                          ? 22.0
                                          : Responsive.isTablet(context)
                                          ? 26.0
                                          : 30.0,
                                      height: Responsive.isMobile(context)
                                          ? 22.0
                                          : Responsive.isTablet(context)
                                          ? 26.0
                                          : 30.0,
                                      errorBuilder:
                                          (context, error, stackTrace) => Icon(
                                            Icons.sports_soccer,
                                            size: Responsive.isMobile(context)
                                                ? 20.0
                                                : Responsive.isTablet(context)
                                                ? 24.0
                                                : 28.0,
                                          ),
                                    ),
                                  if (logo != null && logo.isNotEmpty)
                                    SizedBox(
                                      width: Responsive.isMobile(context)
                                          ? 8.0
                                          : Responsive.isTablet(context)
                                          ? 10.0
                                          : 12.0,
                                    ),
                                  Text(
                                    name,
                                    maxLines: 2,
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 14,
                                        tablet: 15,
                                        desktop: 16,
                                      ),
                                    ),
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
                        ),
                      ),
                    );
                  }),

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 32.0,
                  ),

                  // Predicted Goals
                  Text(
                    'Predicted Goals (Optional)',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                  TextFormField(
                    controller: _goalsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'How many goals will they score?',
                      hintText: 'e.g., 85',
                      labelStyle: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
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

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 32.0,
                  ),

                  // Top Scorer
                  Text(
                    'Top Scorer (Optional)',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                  TextFormField(
                    controller: _topScorerController,
                    decoration: InputDecoration(
                      labelText: 'Who will be their top scorer?',
                      hintText: 'e.g., Harry Kane',
                      labelStyle: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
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
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 32.0,
                  ),

                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 30.0
                        : Responsive.isTablet(context)
                        ? 40.0
                        : 50.0,
                  ),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _cancelEditing,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              vertical: Responsive.isMobile(context)
                                  ? 16.0
                                  : Responsive.isTablet(context)
                                  ? 18.0
                                  : 20.0,
                            ),
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 17,
                                desktop: 18,
                              ),
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 20.0
                            : 24.0,
                      ),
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
