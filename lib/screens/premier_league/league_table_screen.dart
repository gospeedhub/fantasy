import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/league_table_controller.dart';
import '../../models/league_table_model.dart';
import '../../theme/theme.dart';
import '../../utils/network_config.dart';
import '../../utils/responsive.dart';

class LeagueTableScreen extends StatefulWidget {
  const LeagueTableScreen({super.key});

  @override
  State<LeagueTableScreen> createState() => _LeagueTableScreenState();
}

class _LeagueTableScreenState extends State<LeagueTableScreen>
    with TickerProviderStateMixin {
  late LeagueTableController _controller;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(LeagueTableController());

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: const MainAppBar(title: 'EPL League Table', showSearch: false),
      body: Obx(() {
        if (_controller.isLoading.value) {
          return _buildLoadingState();
        }

        if (_controller.errorMessage.value.isNotEmpty) {
          return _buildErrorState();
        }

        final leagueTable = _controller.leagueTable.value;
        if (leagueTable == null || leagueTable.entries.isEmpty) {
          return _buildEmptyState();
        }

        return FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: _buildLeagueTableContent(leagueTable),
          ),
        );
      }),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
          ),
          Text(
            'Loading league table...',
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
              color: Colors.red,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'Failed to load league table',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 18,
                  tablet: 20,
                  desktop: 22,
                ),
                fontWeight: FontWeight.w600,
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
              _controller.errorMessage.value,
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 14,
                  tablet: 15,
                  desktop: 16,
                ),
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 24.0
                  : Responsive.isTablet(context)
                  ? 28.0
                  : 32.0,
            ),
            ElevatedButton.icon(
              onPressed: () => _controller.refreshLeagueTable(),
              icon: Icon(
                Icons.refresh,
                size: Responsive.isMobile(context)
                    ? 20.0
                    : Responsive.isTablet(context)
                    ? 22.0
                    : 24.0,
              ),
              label: Text(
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
              style: ElevatedButton.styleFrom(
                padding: Responsive.responsivePadding(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.table_chart,
              size: Responsive.isMobile(context)
                  ? 64.0
                  : Responsive.isTablet(context)
                  ? 72.0
                  : 80.0,
              color: Colors.grey,
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Text(
              'No league table data available',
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
        ),
      ),
    );
  }

  Widget _buildLeagueTableContent(LeagueTable leagueTable) {
    return Column(
      children: [
        _buildHeaderInfo(leagueTable),
        _buildStandingsTitle(),
        Expanded(child: _buildTable(leagueTable)),
        _buildLeaguePositions(),
      ],
    );
  }

  Widget _buildHeaderInfo(LeagueTable leagueTable) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          margin: Responsive.responsivePadding(context),
          padding: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.primaryColor,
                AppTheme.primaryColor.withOpacity(0.8),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'English Premier League ${leagueTable.season}',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 18,
                          tablet: 20,
                          desktop: 22,
                        ),
                        fontWeight: FontWeight.bold,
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
                      'Gameweek ${leagueTable.gameweek}',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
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
                          ? 8.0
                          : Responsive.isTablet(context)
                          ? 10.0
                          : 12.0,
                    ),
                    Text(
                      'Updated ${_formatLastUpdated(leagueTable.lastUpdated)}',
                      style: GoogleFonts.poppins(
                        color: Colors.white60,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.emoji_events,
                  color: Colors.white,
                  size: Responsive.isMobile(context)
                      ? 32.0
                      : Responsive.isTablet(context)
                      ? 36.0
                      : 40.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStandingsTitle() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          margin: Responsive.responsiveHorizontalPadding(context),
          child: Text(
            'Standings',
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 18,
                desktop: 20,
              ),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeaguePositions() {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          margin: Responsive.responsivePadding(context),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildPositionChip('Champions League', Colors.blue, '1-4'),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                _buildPositionChip('Europa League', Colors.purple, '5-6'),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                _buildPositionChip('Conference League', Colors.teal, '7'),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                _buildPositionChip('Relegation', Colors.red, '18-20'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionChip(String label, Color color, String positions) {
    return Container(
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
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 10.0
                : 12.0,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(
            width: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 6.0
                : 8.0,
          ),
          Text(
            '$label ($positions)',
            style: GoogleFonts.poppins(
              color: color,
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 10,
                tablet: 11,
                desktop: 12,
              ),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(LeagueTable leagueTable) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: Container(
          margin: Responsive.responsivePadding(context),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: Responsive.isMobile(context)
                      ? 800.0
                      : Responsive.isTablet(context)
                      ? 900.0
                      : 1000.0,
                  child: Column(
                    children: [
                      _buildTableHeader(),
                      Expanded(
                        child: ListView.builder(
                          itemCount: leagueTable.entries.length,
                          itemBuilder: (context, index) {
                            final entry = leagueTable.entries[index];
                            return _buildTableRow(entry, index);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Scroll indicator
              Positioned(
                right: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
                top: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 12.0
                    : 16.0,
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
                    color: Colors.grey[600]!.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swipe_left,
                        color: Colors.white,
                        size: Responsive.isMobile(context)
                            ? 12.0
                            : Responsive.isTablet(context)
                            ? 14.0
                            : 16.0,
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 4.0
                            : Responsive.isTablet(context)
                            ? 6.0
                            : 8.0,
                      ),
                      Text(
                        'Swipe',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 10,
                            tablet: 11,
                            desktop: 12,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 50, child: _buildHeaderText('Pos')),
            const SizedBox(width: 8),
            SizedBox(width: 200, child: _buildHeaderText('Team')),
            const SizedBox(width: 8),
            SizedBox(width: 30, child: _buildHeaderText('P')),
            SizedBox(width: 30, child: _buildHeaderText('W')),
            SizedBox(width: 30, child: _buildHeaderText('D')),
            SizedBox(width: 30, child: _buildHeaderText('L')),
            SizedBox(width: 35, child: _buildHeaderText('GF')),
            SizedBox(width: 35, child: _buildHeaderText('GA')),
            SizedBox(width: 40, child: _buildHeaderText('GD')),
            SizedBox(width: 40, child: _buildHeaderText('Pts')),
            SizedBox(width: 80, child: _buildHeaderText('Form')),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderText(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontWeight: FontWeight.bold,
        fontSize: Responsive.responsiveFontSize(
          context,
          mobile: 12,
          tablet: 13,
          desktop: 14,
        ),
        color: Colors.grey,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildTableRow(LeagueTableEntry entry, int index) {
    final isEven = index % 2 == 0;
    final positionColor = _controller.getPositionColor(entry.position);

    return Container(
      decoration: BoxDecoration(
        color: isEven ? Colors.white : Colors.grey[50],
        border: Border(
          bottom: BorderSide(color: Colors.grey[100]!, width: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Position
            SizedBox(
              width: 50,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: positionColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: positionColor.withOpacity(0.3)),
                ),
                child: Text(
                  '${entry.position}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: positionColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Team
            SizedBox(
              width: 200,
              child: Row(
                children: [
                  // Team logo
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: entry.teamLogoUrl.isNotEmpty
                          ? Image.network(
                              '${NetworkConfig.backendUrl}${entry.teamLogoUrl}',
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(
                                  Icons.sports_soccer,
                                  size: 16,
                                  color: Colors.grey,
                                );
                              },
                            )
                          : const Icon(
                              Icons.sports_soccer,
                              size: 16,
                              color: Colors.grey,
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Team name
                  Expanded(
                    child: Text(
                      entry.teamName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Stats
            SizedBox(width: 30, child: _buildStatText('${entry.played}')),
            SizedBox(width: 30, child: _buildStatText('${entry.won}')),
            SizedBox(width: 30, child: _buildStatText('${entry.drawn}')),
            SizedBox(width: 30, child: _buildStatText('${entry.lost}')),
            SizedBox(width: 35, child: _buildStatText('${entry.goalsFor}')),
            SizedBox(width: 35, child: _buildStatText('${entry.goalsAgainst}')),
            SizedBox(
              width: 40,
              child: _buildStatText(
                '${entry.goalDifference >= 0 ? '+' : ''}${entry.goalDifference}',
              ),
            ),
            SizedBox(
              width: 40,
              child: _buildStatText('${entry.points}', isPoints: true),
            ),

            // Form
            SizedBox(width: 80, child: _buildFormDisplay(entry.form)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatText(String text, {bool isPoints = false}) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: Responsive.responsiveFontSize(
          context,
          mobile: 12,
          tablet: 13,
          desktop: 14,
        ),
        fontWeight: isPoints ? FontWeight.bold : FontWeight.normal,
        color: isPoints ? AppTheme.primaryColor : Colors.black87,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildFormDisplay(String form) {
    if (form.isEmpty) {
      return const Text(
        '-',
        style: TextStyle(fontSize: 12, color: Colors.grey),
        textAlign: TextAlign.center,
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: form.split('').map((char) {
        final color = _controller.getFormColor(char);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Text(
            char,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        );
      }).toList(),
    );
  }

  String _formatLastUpdated(DateTime lastUpdated) {
    final now = DateTime.now();
    final difference = now.difference(lastUpdated);

    if (difference.inMinutes < 1) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
