import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import 'package:shimmer/shimmer.dart';
import '../../utils/network_config.dart';
import '../../utils/responsive.dart';
import '../../routes/app_router.dart';

class LiveMatchUpdatesScreen extends StatefulWidget {
  const LiveMatchUpdatesScreen({Key? key}) : super(key: key);

  @override
  State<LiveMatchUpdatesScreen> createState() => _LiveMatchUpdatesScreenState();
}

class _LiveMatchUpdatesScreenState extends State<LiveMatchUpdatesScreen> {
  final PredictionController _predictionController =
      Get.find<PredictionController>();
  StreamSubscription? _pulseSubscription;
  DateTime? _lastPulseTimestamp; // Track to avoid loops

  String _resolveFallbackRoute() {
    final from = Uri.base.queryParameters['from'];
    switch (from) {
      case 'home':
        return AppRoutes.home;
      case 'predictionDashboard':
      default:
        return AppRoutes.predictionDashboard;
    }
  }

  @override
  void initState() {
    super.initState();
    _predictionController.isLiveMode.value = true;

    // Use post frame callback to avoid "setState during build" error
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _predictionController.updateLiveMatches();
      // Also ensure teams are loaded for logo lookup if needed
      if (_predictionController.teams.isEmpty) {
        _predictionController.getPremierLeagueTeams();
      }
      _initPulseListener();
    });
  }

  void _initPulseListener() {
    // Listen to dedicated live pulsar to avoid global prediction hub reloads
    _pulseSubscription = FirebaseFirestore.instance
        .collection('systemConfig')
        .doc('livePulse')
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists) {
            final data = snapshot.data();
            if (data != null && data['lastLiveAt'] != null) {
              final Timestamp timestamp = data['lastLiveAt'];
              final DateTime dateTime = timestamp.toDate();

              // Only trigger if the actual data-sync timestamp changed
              if (_lastPulseTimestamp == null ||
                  dateTime.isAfter(_lastPulseTimestamp!)) {
                _lastPulseTimestamp = dateTime;
                print(
                  "[PULSE] Live data updated in Firestore. Refreshing UI...",
                );
                _predictionController.updateLiveMatches();
              }
            }
          }
        });
  }

  @override
  void dispose() {
    _predictionController.isLiveMode.value = false;
    _pulseSubscription?.cancel();
    super.dispose();
  }

  // --- Helpers ---

  String _formatKickoffTime(String? kickoffString) {
    if (kickoffString == null) return '--:--';
    try {
      final kickoff = DateTime.parse(kickoffString).toLocal();
      return '${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '--:--';
    }
  }

  Map<String, Map<String, dynamic>> _groupMatchesByLeague(
    List<Map<String, dynamic>> matches,
  ) {
    final groups = <String, Map<String, dynamic>>{};
    for (final match in matches) {
      final leagueName = match['leagueName'] as String? ?? 'Premier League';
      if (!groups.containsKey(leagueName)) {
        groups[leagueName] = {
          'name': leagueName,
          'logo': match['leagueLogo'],
          'matches': <Map<String, dynamic>>[],
        };
      }
      (groups[leagueName]!['matches'] as List<Map<String, dynamic>>).add(match);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fallbackRoute = _resolveFallbackRoute();

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0F111A)
          : const Color(0xFFF8F9FE),
      appBar: MainAppBar(
        title: 'Live Updates',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: fallbackRoute,
      ),
      body: Obx(() {
        final liveMatches = _predictionController.liveMatches;
        final isLoading = _predictionController.isLoading.value;

        return _buildMainContent(liveMatches, isLoading);
      }),
    );
  }

  Widget _buildMainContent(
    List<Map<String, dynamic>> liveMatches,
    bool isLoading,
  ) {
    // Show shimmer while loading if no data yet
    if (isLoading && liveMatches.isEmpty) {
      return _buildLoadingShimmer();
    }

    final groupedMatches = _groupMatchesByLeague(liveMatches);
    final leagueNames = groupedMatches.keys.toList();

    return RefreshIndicator(
      onRefresh: () async {
        await _predictionController.updateLiveMatches();
      },
      child: Responsive.centeredContainer(
        context: context,
        child: Column(
          children: [
            _buildTopHeader(isLoading),
            Expanded(
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: leagueNames.isEmpty ? 1 : leagueNames.length,
                itemBuilder: (context, index) {
                  if (!isLoading && leagueNames.isEmpty) {
                    return SizedBox(
                      height: MediaQuery.of(context).size.height * 0.6,
                      child: _buildEmptyState(),
                    );
                  }

                  if (leagueNames.isNotEmpty) {
                    final leagueKey = leagueNames[index];
                    final leagueData = groupedMatches[leagueKey]!;
                    final leagueName = leagueData['name'] as String;
                    final matches = leagueData['matches'] as List<Map<String, dynamic>>;
                    final leagueLogo = leagueData['logo'] as String?;
                    return _buildLeagueSection(leagueName, matches, leagueLogo);
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader(bool isLoading) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: Responsive.responsivePadding(
            context,
          ).copyWith(bottom: 24, top: 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161B2E) : Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                offset: const Offset(0, 2),
                blurRadius: 8,
              ),
            ],
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'LIVE MATCHES',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.accentColor,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (isLoading)
          const LinearProgressIndicator(
            minHeight: 2,
            backgroundColor: Colors.transparent,
            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.accentColor),
          )
        else
          const SizedBox(height: 2),
      ],
    );
  }

  Widget _buildLeagueSection(
    String leagueName,
    List<Map<String, dynamic>> matches,
    String? leagueLogo,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // League Header
        Container(
          width: double.infinity,
          padding: Responsive.responsivePadding(
            context,
          ).copyWith(bottom: 12, top: 12),
          color: isDark ? const Color(0xFF1C2235) : Colors.white,
          child: Row(
            children: [
              if (leagueLogo != null && leagueLogo.isNotEmpty)
                Image.network(
                  leagueLogo,
                  width: 28,
                  height: 28,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.emoji_events,
                    size: 20,
                    color: AppTheme.accentColor,
                  ),
                )
              else
                Icon(
                  Icons.emoji_events,
                  size: 20,
                  color: AppTheme.accentColor,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  leagueName,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Matches under this league
        Container(
          color: isDark ? const Color(0xFF161B2E) : Colors.white,
          child: Column(
            children: matches.map((match) => _buildMatchRow(match)).toList(),
          ),
        ),
        const SizedBox(height: 12), // Space between leagues
      ],
    );
  }

  Widget _buildMatchRow(Map<String, dynamic> match) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String homeName = match['homeTeamName'] ?? 'Home';
    final String awayName = match['awayTeamName'] ?? 'Away';
    final int homeScore = match['homeScore'] ?? 0;
    final int awayScore = match['awayScore'] ?? 0;
    final String time =
        match['minute']?.toString() ?? _formatKickoffTime(match['kickoff']);
    final bool isLive =
        match['status'] == 'live' ||
        match['status'] == 'in_play' ||
        match['minute'] != null;

    return Container(
      padding: Responsive.responsivePadding(
        context,
      ).copyWith(bottom: 16, top: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.05)
                : Colors.black.withOpacity(0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          // Time Component
          SizedBox(
            width: 50,
            child: Text(
              match['status'] == 'halftime'
                  ? "HT"
                  : (match['minute'] != null ? "${match['minute']}'" : time),
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: match['status'] == 'halftime'
                    ? Colors.black
                    : (isLive
                          ? AppTheme.accentColor
                          : (isDark ? Colors.white54 : Colors.black54)),
              ),
            ),
          ),

          // Selection Indicator Bar on left of team section
          Container(
            width: 3,
            height: 40,
            decoration: BoxDecoration(
              color: isLive ? AppTheme.accentColor : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),

          const SizedBox(width: 12),

          // Teams Section
          Expanded(
            child: Column(
              children: [
                _buildTeamRow(homeName, homeScore, isDark, match['homeTeam']),
                const SizedBox(height: 8),
                _buildTeamRow(awayName, awayScore, isDark, match['awayTeam']),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamRow(
    String name,
    int score,
    bool isDark,
    Map<String, dynamic>? teamData,
  ) {
    return Row(
      children: [
        // Team Icon (Dynamic logo)
        Container(
          width: 20,
          height: 20,
          child: ClipRRect(child: _buildTeamLogo(teamData)),
        ),
        const SizedBox(width: 12),
        // Team Name
        Expanded(
          child: Text(
            name,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w500,
              fontSize: 15,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ),
        // Score
        Text(
          score.toString(),
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildTeamLogo(Map<String, dynamic>? teamData) {
    if (teamData == null) {
      return const Icon(Icons.sports_soccer, size: 14, color: Colors.grey);
    }

    final logoUrl =
        teamData['logoUrl'] ?? teamData['logo_url'] ?? teamData['badge'] ?? '';

    if (logoUrl.isEmpty) {
      return const Icon(Icons.sports_soccer, size: 14, color: Colors.grey);
    }

    // Resolve URL (Similar to PremierLeagueTeam model logic)
    String url = logoUrl;
    if (url.startsWith('http')) {
      // already full
    } else if (url.startsWith('images/')) {
      final parts = url.split('/');
      if (parts.length >= 3) {
        final type = parts[1];
        final filename = parts[2];
        url = '${NetworkConfig.mockImagesApiUrl}/$type/$filename';
      } else {
        url = '${NetworkConfig.staticFilesUrl}/$url';
      }
    } else if (url.startsWith('/static/')) {
      url = '${NetworkConfig.imageBaseUrl}$url';
    }

    final sanitizedUrl = NetworkConfig.sanitizeUrl(url);

    return Image.network(
      sanitizedUrl,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const Icon(Icons.sports_soccer, size: 14, color: Colors.grey);
      },
    );
  }

  Widget _buildLoadingShimmer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.white10 : Colors.black.withOpacity(0.05);
    final highlightColor = isDark
        ? Colors.white24
        : Colors.black.withOpacity(0.1);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Responsive.centeredContainer(
        context: context,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: 5,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Container(
                height: 60,
                margin: const EdgeInsets.only(bottom: 16),
                color: Colors.white,
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Column(
                children: [
                  Container(
                    height: 40,
                    width: double.infinity,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 2),
                  Container(
                    height: 100,
                    width: double.infinity,
                    color: Colors.white,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sports_soccer,
            size: 64,
            color: Colors.grey.withOpacity(0.5),
          ),
          const SizedBox(height: 20),
          Text(
            'No live matches currently',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Check back later',
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
