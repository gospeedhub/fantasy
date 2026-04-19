import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../utils/network_config.dart';
import '../../controllers/prediction_controller.dart';
import '../../services/toast_service.dart';
import '../../widgets/main_app_bar.dart';
import '../../theme/theme.dart';
import '../../widgets/skeleton_widgets.dart';
import '../../widgets/predictions/prediction_countdown_banner.dart';
import '../../routes/app_router.dart';
import 'ad_video_screen.dart';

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
    extends State<WeeklyMatchPredictionScreen>
    with AutomaticKeepAliveClientMixin {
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

  // Bulk submission state
  final Set<String> _dirtyMatchIds = {};

  // Track if data has been loaded to prevent reloads on tab switches

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
      return DateTime.parse(raw.toString()).toLocal();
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

  /// Raw logo path from flat match keys or nested `homeTeam` / `awayTeam` maps.
  String? _rawTeamLogoFromMatch(
    Map<String, dynamic> match, {
    required bool home,
  }) {
    final flatKey = home ? 'homeTeamLogo' : 'awayTeamLogo';
    final flat = match[flatKey]?.toString();
    if (flat != null && flat.isNotEmpty) return flat;

    final teamKey = home ? 'homeTeam' : 'awayTeam';
    final dynamic team = match[teamKey];
    if (team is Map) {
      final m = Map<String, dynamic>.from(team);
      for (final k in ['logoUrl', 'crestUrl', 'badge', 'logo']) {
        final v = m[k]?.toString();
        if (v != null && v.isNotEmpty) return v;
      }
    }
    return null;
  }

  /// Resolve badge URL for network images (aligned with home fixture / team model rules).
  String? _resolveTeamBadgeUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim();
    if (s.startsWith('http')) return NetworkConfig.sanitizeUrl(s);
    if (s.startsWith('images/')) {
      final parts = s.split('/');
      if (parts.length >= 3) {
        final type = parts[1];
        final filename = parts[2];
        return NetworkConfig.sanitizeUrl(
          '${NetworkConfig.mockImagesApiUrl}/$type/$filename',
        );
      }
      return NetworkConfig.sanitizeUrl('${NetworkConfig.staticFilesUrl}/$s');
    }
    if (s.startsWith('/static/')) {
      return NetworkConfig.sanitizeUrl('${NetworkConfig.imageBaseUrl}$s');
    }
    return NetworkConfig.sanitizeUrl('${NetworkConfig.backendUrl}$s');
  }

  double _matchHeaderCrestSize(BuildContext context) {
    if (Responsive.isMobile(context)) return 48;
    if (Responsive.isTablet(context)) return 54;
    return 60;
  }

  Widget _buildMatchHeaderTeamSide(
    BuildContext context,
    Map<String, dynamic> match, {
    required bool home,
  }) {
    final name =
        (home ? match['homeTeamName'] : match['awayTeamName'])?.toString() ??
        (home ? 'Home' : 'Away');
    final resolved = _resolveTeamBadgeUrl(
      _rawTeamLogoFromMatch(match, home: home),
    );
    final crest = _matchHeaderCrestSize(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: crest,
          height: crest,
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.grey[800]
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: resolved != null
                ? Image.network(
                    resolved,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.sports_soccer,
                      size: crest * 0.45,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  )
                : Icon(
                    Icons.sports_soccer,
                    size: crest * 0.45,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
        SizedBox(height: Responsive.isMobile(context) ? 6 : 8),
        Text(
          name,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildMatchHeaderCenter(
    BuildContext context,
    Map<String, dynamic> match, {
    required bool isLocked,
    required Duration countdown,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'VS',
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 16,
              desktop: 18,
            ),
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: Responsive.isMobile(context) ? 6 : 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.access_time,
              size: Responsive.isMobile(context)
                  ? 14.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 18.0,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: Responsive.isMobile(context) ? 4.0 : 6.0),
            Flexible(
              child: Text(
                _formatKickoffTime(match['kickoff']),
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (!isLocked) ...[
          SizedBox(height: Responsive.isMobile(context) ? 6 : 8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: Responsive.isMobile(context) ? 6.0 : 8.0,
              vertical: Responsive.isMobile(context) ? 2.0 : 4.0,
            ),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _formatCountdown(countdown),
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 10,
                  tablet: 11,
                  desktop: 12,
                ),
                fontWeight: FontWeight.w500,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
        ],
      ],
    );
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
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: widget.showAppBar
          ? const MainAppBar(
              title: 'Match Predictions',
              showSearch: false,
              showBackWhenNoStack: true,
              fallbackBackRoute: AppRoutes.predictions,
            )
          : null,
      body: Obx(() {
        if (_predictionController.showBootstrapSkeleton) {
          return const TeamListSkeleton();
        }
        if (_predictionController.showPredictionBootstrapError) {
          return _buildPredictionErrorState();
        }

        // Check if prediction window is open (Controlled by status and backend automation)
        final isWindowOpen = _predictionController.isPredictionWindowOpen();
        final isRefreshing =
            _predictionController.isPredictionBackgroundRefreshing;

        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () => _predictionController.loadAllPredictionData(
                forceRefresh: true,
              ),
              color: AppTheme.primaryColor,
              backgroundColor: Theme.of(context).colorScheme.surface,
              child: isRefreshing
                  ? const SizedBox.expand(
                      child: SingleChildScrollView(
                        physics: AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          height: 500,
                        ), // Ensures pull-to-refresh still works
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: Responsive.maxContentWidth(context),
                          ),
                          child: Column(
                            children: [
                              // Prediction countdown banner (shows countdown or "window opens in X" message)
                              const PredictionCountdownBanner(
                                showOnPredictionsScreen: true,
                              ),
                              SizedBox(
                                height: Responsive.isMobile(context)
                                    ? 16.0
                                    : Responsive.isTablet(context)
                                    ? 20.0
                                    : 24.0,
                              ),
                              // Only show matches when window is open
                              if (isWindowOpen)
                                _buildMatchesList()
                              else
                                _buildWindowClosedMessage(),
                              if (_dirtyMatchIds.isNotEmpty)
                                const SizedBox(height: 100)
                              else
                                SizedBox(height: MediaQuery.of(context).padding.bottom + 24.0),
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
            if (_dirtyMatchIds.isNotEmpty) _buildStickyBottomBar(),
          ],
        );
      }),
    );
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

  Widget _buildWindowClosedMessage() {
    final String status = _predictionController.predictionStatus.value;

    // If status is forced_closed, it means admin manually locked it.
    final bool isForcedClosed = status == 'forced_closed';

    // Differentiate between future scheduled and passed scheduled
    final bool isScheduledFuture =
        status == 'scheduled' &&
        _predictionController.predictionOpeningTime.value != null &&
        _predictionController.predictionOpeningTime.value!.isAfter(
          DateTime.now(),
        );

    return Container(
      margin: Responsive.responsivePadding(context),
      padding: EdgeInsets.all(
        Responsive.isMobile(context)
            ? 32.0
            : Responsive.isTablet(context)
            ? 40.0
            : 48.0,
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
                : Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            isForcedClosed ? Icons.lock_outline : Icons.schedule_outlined,
            size: Responsive.isMobile(context)
                ? 64.0
                : Responsive.isTablet(context)
                ? 72.0
                : 80.0,
            color: isForcedClosed
                ? Colors.red.shade600
                : Colors.orange.shade600,
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          // First heading
          Text(
            isForcedClosed
                ? 'Predictions currently closed'
                : (status == 'scheduled'
                      ? (isScheduledFuture
                            ? 'Prediction window not open yet'
                            : 'Predictions closed for this round')
                      : 'Prediction window not open yet'),
            textAlign: TextAlign.center,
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
                ? 12.0
                : 16.0,
          ),
          Padding(
            padding: Responsive.responsiveHorizontalPadding(context),
            child: Text(
              isForcedClosed
                  ? 'Predictions are locked for this round. New picks will open soon. Stay ready.'
                  : (status == 'scheduled'
                        ? (isScheduledFuture
                              ? 'The prediction window will open soon. Check the banner for the opening time.'
                              : 'Predictions for this round are now closed. Stay tuned for the next round.')
                        : 'Predictions become available 24 hours before kickoff. Take a look at the banner above to see when it opens.'),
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
          ),
        ],
      ),
    );
  }

  Widget _buildMatchesList() {
    // Filter out matches that have already been predicted
    final predictedMatchIds = _predictionController.weeklyPredictions
        .map((prediction) => prediction.matchId)
        .toSet();

    final filteredMatches = _predictionController.filteredMatchesForPrediction
        .where((match) {
          final matchId = (match['matchId'] ?? '').toString();
          return !predictedMatchIds.contains(matchId);
        })
        .toList();

    final groupedMatches = _groupMatchesByDate(filteredMatches);

    if (groupedMatches.isEmpty) {
      return Container(
        margin: Responsive.responsivePadding(context),
        padding: EdgeInsets.all(
          Responsive.isMobile(context)
              ? 32.0
              : Responsive.isTablet(context)
              ? 40.0
              : 48.0,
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
              'No more matches to predict',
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
                  ? 12.0
                  : 16.0,
            ),
            Padding(
              padding: Responsive.responsiveHorizontalPadding(context),
              child: Text(
                'Check back later for new matches',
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
              padding: Responsive.responsiveHorizontalPadding(context).copyWith(
                top: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
                bottom: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
              ),
              child: Text(
                entry.key,
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 18,
                    desktop: 20,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            ...entry.value.map((match) => _buildMatchCard(match)),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 12.0
                  : 16.0,
            ),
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
      margin: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 4.0
            : Responsive.isTablet(context)
            ? 6.0
            : 8.0,
      ),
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
            padding: Responsive.responsivePadding(context),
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
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _buildMatchHeaderTeamSide(
                          context,
                          match,
                          home: true,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _buildMatchHeaderCenter(
                          context,
                          match,
                          isLocked: isLocked,
                          countdown: countdown,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _buildMatchHeaderTeamSide(
                          context,
                          match,
                          home: false,
                        ),
                      ),
                    ),
                  ],
                ),
                if (isLocked)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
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
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'LOCKED',
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 10,
                            tablet: 11,
                            desktop: 12,
                          ),
                          fontWeight: FontWeight.w600,
                          color: Colors.red,
                        ),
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
      padding: Responsive.responsivePadding(context),
      child: Column(
        children: [
          // Match Result Prediction
          _buildMatchResultPrediction(match),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),

          // More Options Toggle Button
          _buildMoreOptionsToggle(match),

          // More Options (conditionally shown)
          if (showMoreOptions) ...[
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 16.0
                  : 20.0,
            ),
            _buildMorePredictionOptions(match),
          ],

          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),

          // Submit Button
          // Individual Submit Button removed for Bulk Submission flow
          // _buildSubmitButton(match),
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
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
        Row(
          children: [
            Expanded(
              child: _buildPredictionButton(
                'Home',
                selectedResult == 'HOME_WIN',
                () {
                  setState(
                    () => _selectedResults[matchId] =
                        selectedResult == 'HOME_WIN' ? '' : 'HOME_WIN',
                  );
                  _onPredictionChanged(matchId);
                },
                Colors.green,
              ),
            ),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Expanded(
              child: _buildPredictionButton(
                'Draw',
                selectedResult == 'DRAW',
                () {
                  setState(
                    () => _selectedResults[matchId] = selectedResult == 'DRAW'
                        ? ''
                        : 'DRAW',
                  );
                  _onPredictionChanged(matchId);
                },
                Colors.green,
              ),
            ),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
            ),
            Expanded(
              child: _buildPredictionButton(
                'Away',
                selectedResult == 'AWAY_WIN',
                () {
                  setState(
                    () => _selectedResults[matchId] =
                        selectedResult == 'AWAY_WIN' ? '' : 'AWAY_WIN',
                  );
                  _onPredictionChanged(matchId);
                },
                Colors.green,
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
            _onPredictionChanged(matchId);
          },
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              vertical: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
              horizontal: 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  predictScore
                      ? 'Hide Score Prediction'
                      : 'Predict Correct Score',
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
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 4.0
                      : Responsive.isTablet(context)
                      ? 6.0
                      : 8.0,
                ),
                Icon(
                  predictScore
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: Responsive.isMobile(context)
                      ? 16.0
                      : Responsive.isTablet(context)
                      ? 18.0
                      : 20.0,
                ),
              ],
            ),
          ),
        ),

        if (predictScore) ...[
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Home Score',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                        fontWeight: FontWeight.w500,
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
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 12.0
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 20.0,
                          vertical: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 8.0
                              : 12.0,
                        ),
                      ),
                      onChanged: (value) => _onPredictionChanged(matchId),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
              ),
              Text(
                'vs',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 18,
                    desktop: 20,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Away Score',
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                        fontWeight: FontWeight.w500,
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
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: Responsive.isMobile(context)
                              ? 12.0
                              : Responsive.isTablet(context)
                              ? 16.0
                              : 20.0,
                          vertical: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 8.0
                              : 12.0,
                        ),
                      ),
                      onChanged: (value) => _onPredictionChanged(matchId),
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
        padding: EdgeInsets.symmetric(
          vertical: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
          horizontal: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Text(
              showMoreOptions ? 'Less Options' : 'More Options',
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
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 4.0
                  : Responsive.isTablet(context)
                  ? 6.0
                  : 8.0,
            ),
            Icon(
              showMoreOptions
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down,
              color: Theme.of(context).colorScheme.onSurface,
              size: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 18.0
                  : 20.0,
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

        SizedBox(
          height: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
        ),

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

        SizedBox(
          height: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
        ),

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
          spacing: Responsive.isMobile(context)
              ? 6.0
              : Responsive.isTablet(context)
              ? 8.0
              : 10.0,
          runSpacing: Responsive.isMobile(context)
              ? 6.0
              : Responsive.isTablet(context)
              ? 8.0
              : 10.0,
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
                _onPredictionChanged(matchId);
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
        padding: EdgeInsets.symmetric(
          vertical: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 14.0
              : 16.0,
        ),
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  // Update dirty matches tracking
  void _onPredictionChanged(String matchId) {
    if (!mounted) return;
    setState(() {
      _dirtyMatchIds.add(matchId);
    });
  }

  Widget _buildPredictionOptionButton(
    String option,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 12.0
              : Responsive.isTablet(context)
              ? 16.0
              : 20.0,
          vertical: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
        ),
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
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildStickyBottomBar() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                          _predictionController.isCreatingPrediction.value
                          ? null
                          : _submitBulkPredictions,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 4,
                      ),
                      child: Obx(() {
                        if (_predictionController.isCreatingPrediction.value) {
                          return const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          );
                        }
                        return Text(
                          'Submit ${_dirtyMatchIds.length} ${_dirtyMatchIds.length == 1 ? 'Prediction' : 'Predictions'}',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitBulkPredictions() async {
    if (_predictionController.isCreatingPrediction.value) return;

    final List<Map<String, dynamic>> batch = [];

    // Filter matches that are actually dirty and still valid
    final List<String> matchIdsToSubmit = _dirtyMatchIds.toList();

    for (final matchId in matchIdsToSubmit) {
      // Find the match data from filteredMatchesForPrediction
      final match = _predictionController.filteredMatchesForPrediction
          .firstWhere(
            (m) => (m['matchId'] ?? '').toString() == matchId,
            orElse: () => {},
          );

      if (match.isEmpty) continue;

      final selectedResult = _selectedResults[matchId];
      final predictScore = _predictScoreFlags[matchId] ?? false;
      final homeScoreText = _homeScoreControllers[matchId]?.text ?? '';
      final awayScoreText = _awayScoreControllers[matchId]?.text ?? '';
      final predictionOptions = _predictionOptions[matchId] ?? {};

      // Basic validation: user must have selected at least a result
      if (selectedResult == null || selectedResult.isEmpty) {
        continue;
      }

      int? predictedHomeScore;
      int? predictedAwayScore;

      if (predictScore) {
        if (homeScoreText.isEmpty || awayScoreText.isEmpty) {
          ToastService.showError(
            'Please enter valid scores for ${match['homeTeamName']} vs ${match['awayTeamName']}',
          );
          return;
        }

        predictedHomeScore = int.tryParse(homeScoreText);
        predictedAwayScore = int.tryParse(awayScoreText);

        if (predictedHomeScore == null || predictedAwayScore == null) {
          ToastService.showError(
            'Scores must be valid numbers for ${match['homeTeamName']} vs ${match['awayTeamName']}',
          );
          return;
        }
      }

      batch.add({
        'matchId': matchId,
        'homeTeamId': match['homeTeamId']?.toString() ?? '',
        'homeTeamName': match['homeTeamName']?.toString() ?? '',
        'awayTeamId': match['awayTeamId']?.toString() ?? '',
        'awayTeamName': match['awayTeamName']?.toString() ?? '',
        'matchKickoff': _parseKickoff(match['kickoff']).toIso8601String(),
        'predictedResult': selectedResult,
        'predictedHomeScore': predictedHomeScore,
        'predictedAwayScore': predictedAwayScore,
        'moreOptions': predictionOptions,
      });
    }

    if (batch.isEmpty) {
      ToastService.showError('Please select a result for at least one match.');
      return;
    }

    // Show ad video before submission (Only once per batch!)
    // Hybrid Navigation: Material 3 'Fade-Through' Zoom Transition
    final adVideoWatched = await Get.to<bool>(
      () => const AdVideoScreen(),
      routeName: '/ad',
      transition: Transition.zoom,
      duration: const Duration(milliseconds: 500),
      curve: Curves.fastOutSlowIn,
    );

    if (adVideoWatched != true) {
      return;
    }

    try {
      final result = await _predictionController.createBulkPredictions(batch);

      if (result != null) {
        final successCount = result['successCount'] ?? 0;
        final failedCount = result['failedCount'] ?? 0;

        if (successCount > 0) {
          ToastService.showSuccess(
            'Successfully submitted $successCount predictions!',
          );

          setState(() {
            // Clear dirty flags for matches that were in the batch
            for (final p in batch) {
              final mid = p['matchId'].toString();
              _dirtyMatchIds.remove(mid);
              _selectedResults.remove(mid);
              _predictScoreFlags.remove(mid);
              _predictionOptions.remove(mid);
              _predictionConfidence.remove(mid);
              _showMoreOptions.remove(mid);
              _homeScoreControllers[mid]?.clear();
              _awayScoreControllers[mid]?.clear();
            }
          });
        }

        if (failedCount > 0) {
          final failedResults = result['results']?['failed'] as List?;
          final firstError = failedResults?.isNotEmpty == true
              ? failedResults![0]['error']
              : 'Some predictions failed.';
          ToastService.showError(
            'Notice: $failedCount predictions could not be saved. $firstError',
          );
        }
      }
    } catch (e) {
      print('[ERROR] Error submitting bulk predictions: $e');
      ToastService.showError('Failed to submit predictions. Please try again.');
    }
  }
}
