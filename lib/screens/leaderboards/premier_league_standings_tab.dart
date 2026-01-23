import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/firebase_standings_controller.dart';
import '../../widgets/premeir_league_standings_table.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';

class PremierLeagueStandingsTab extends StatefulWidget {
  const PremierLeagueStandingsTab({Key? key}) : super(key: key);

  @override
  State<PremierLeagueStandingsTab> createState() =>
      _PremierLeagueStandingsTabState();
}

class _PremierLeagueStandingsTabState extends State<PremierLeagueStandingsTab>
    with TickerProviderStateMixin {
  late FirebaseStandingsController _controller;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize Firebase standings controller
    _controller = Get.put(FirebaseStandingsController());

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

    // PROACTIVE REFRESH: If controller is already initialized but standings are empty,
    // trigger a refresh to ensure the user sees data when they navigate here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller.isInitialized && _controller.standings.isEmpty) {
        debugPrint(
          '[INFO] PremierLeagueStandingsTab: Standings empty on navigation, triggering proactive refresh',
        );
        _controller.refreshStandings();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Obx(() {
        if (!_controller.isInitialized) {
          return _buildLoadingState();
        }

        if (_controller.standings.isEmpty) {
          return _buildEmptyState();
        }

        return FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: _buildLeagueTableContent(),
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
          const SizedBox(height: 16),
          Text(
            'Loading league table...',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.table_chart,
            size: 64,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'No league table data available',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  Widget _buildLeagueTableContent() {
    return RefreshIndicator(
      onRefresh: () async {
        debugPrint(
          '[REFRESH] PremierLeagueStandingsTab: Pull-to-refresh triggered',
        );
        await _controller.refreshStandings();
      },
      child: SingleChildScrollView(
        physics:
            const AlwaysScrollableScrollPhysics(), // Important for RefreshIndicator
        child: Column(
          children: [
            _buildStandingsTitle(),
            _buildTable(),
            _buildLeaguePositions(),
          ],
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
          margin: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context) ? 16.0 : 24.0,
            vertical: 8.0,
          ),
          child: Text(
            'Standings',
            style: TextStyle(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 16,
                tablet: 17,
                desktop: 20,
              ),
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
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
          margin: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context) ? 8.0 : 16.0,
            vertical: 8.0,
          ),
          padding: EdgeInsets.only(
            bottom: Responsive.responsiveSpacing(context) * 2,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildPositionChip('Champions League', Colors.blue, '1-4'),
                SizedBox(width: Responsive.responsiveSpacing(context)),
                _buildPositionChip('Europa League', Colors.purple, '5-6'),
                SizedBox(width: Responsive.responsiveSpacing(context)),
                _buildPositionChip('Conference League', Colors.teal, '7'),
                SizedBox(width: Responsive.responsiveSpacing(context)),
                _buildPositionChip('Relegation', Colors.red, '18-20'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionChip(String label, Color color, String positions) {
    return Builder(
      builder: (context) => Container(
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.responsiveSpacing(context),
          vertical: Responsive.responsiveSpacing(context) * 0.5,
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
              width: Responsive.isMobile(context) ? 8 : 10,
              height: Responsive.isMobile(context) ? 8 : 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            SizedBox(width: Responsive.responsiveSpacing(context) * 0.5),
            Text(
              '$label ($positions)',
              style: TextStyle(
                color: color,
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 10,
                  tablet: 10,
                  desktop: 12,
                ),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTable() {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context) ? 0.0 : 16.0,
        vertical: 0.0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: const RealTimeStandingsTable(),
        ),
      ),
    );
  }
}
