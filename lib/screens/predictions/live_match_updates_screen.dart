import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/prediction_controller.dart';
import '../../theme/theme.dart';
import 'package:shimmer/shimmer.dart';
import '../../utils/network_config.dart';
import '../../utils/responsive.dart';

class LiveMatchUpdatesScreen extends StatefulWidget {
  const LiveMatchUpdatesScreen({Key? key}) : super(key: key);

  @override
  State<LiveMatchUpdatesScreen> createState() => _LiveMatchUpdatesScreenState();
}

class _LiveMatchUpdatesScreenState extends State<LiveMatchUpdatesScreen> {
  final PredictionController _predictionController =
      Get.find<PredictionController>();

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
    });
  }

  @override
  void dispose() {
    _predictionController.isLiveMode.value = false;
    super.dispose();
  }

  // --- Helpers ---

  String _formatKickoffTime(String? kickoffString) {
    if (kickoffString == null) return '--:--';
    try {
      final kickoff = DateTime.parse(kickoffString);
      return '${kickoff.hour.toString().padLeft(2, '0')}:${kickoff.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '--:--';
    }
  }

  Map<String, List<Map<String, dynamic>>> _groupMatchesByLeague(
    List<Map<String, dynamic>> matches,
  ) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final match in matches) {
      final league = match['leagueName'] as String? ?? 'Premier League';
      if (!groups.containsKey(league)) {
        groups[league] = [];
      }
      groups[league]!.add(match);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF0F111A)
          : const Color(0xFFF8F9FE),
      appBar: const MainAppBar(title: 'Live Match Updates', showSearch: false),
      body: Obx(() {
        final liveMatches = _predictionController.liveMatches;
        final isLoading = _predictionController.isLoading.value;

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
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: leagueNames.isEmpty ? 2 : leagueNames.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildTopHeader();
                }

                if (isLoading && liveMatches.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!isLoading && leagueNames.isEmpty && index == 1) {
                  return SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: _buildEmptyState(),
                  );
                }

                if (leagueNames.isNotEmpty) {
                  final leagueName = leagueNames[index - 1];
                  final matches = groupedMatches[leagueName]!;
                  return _buildLeagueSection(leagueName, matches);
                }

                return const SizedBox.shrink();
              },
            ),
          ),
        );
      }),
    );
  }

  Widget _buildTopHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: Responsive.responsivePadding(
        context,
      ).copyWith(bottom: 24, top: 24),
      margin: const EdgeInsets.only(bottom: 8),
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
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppTheme.accentColor.withOpacity(0.3),
                width: 1,
              ),
            ),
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
          const SizedBox(height: 8),
          Text(
            'Real-time scores & updates',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeagueSection(
    String leagueName,
    List<Map<String, dynamic>> matches,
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
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppTheme.accentColor.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    Icons.emoji_events,
                    size: 16,
                    color: AppTheme.accentColor,
                  ),
                ),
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
              isLive ? "$time'" : time,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isLive
                    ? AppTheme.accentColor
                    : (isDark ? Colors.white54 : Colors.black54),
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

          // Optional: Match info/Status like HT or FT
          if (match['status'] == 'halftime')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'HT',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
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
          decoration: BoxDecoration(
            color: isDark ? Colors.white12 : Colors.black12,
            borderRadius: BorderRadius.circular(4),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: _buildTeamLogo(teamData),
          ),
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
