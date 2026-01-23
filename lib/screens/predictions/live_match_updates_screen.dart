import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';
import '../../controllers/prediction_controller.dart';

class LiveMatchUpdatesScreen extends StatefulWidget {
  const LiveMatchUpdatesScreen({Key? key}) : super(key: key);

  @override
  State<LiveMatchUpdatesScreen> createState() => _LiveMatchUpdatesScreenState();
}

class _LiveMatchUpdatesScreenState extends State<LiveMatchUpdatesScreen> {
  final PredictionController _predictionController =
      Get.find<PredictionController>();
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _predictionController.isLiveMode.value = true;
    // REMOVED: Periodic refresh timer - use pull-to-refresh only to reduce Firestore reads
    // Load initial data when screen opens
    _predictionController.updateLiveMatches();
  }

  @override
  void dispose() {
    _predictionController.isLiveMode.value = false;
    _refreshTimer?.cancel();
    super.dispose();
  }

  // REMOVED: _startLiveUpdates() - No periodic polling
  // Live matches are now updated only via pull-to-refresh to reduce Firestore reads
  // This eliminates ~2.88B reads/month = $1,728/month in costs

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
      appBar: MainAppBar(
        title: 'Live Match Updates',
        showSearch: false,
        actions: [
          Container(
            margin: EdgeInsets.only(
              right: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            child: Row(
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
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                Text(
                  'LIVE',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 12,
                      tablet: 13,
                      desktop: 14,
                    ),
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Obx(() {
        final liveMatches = _predictionController.liveMatches;

        if (liveMatches.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.sports_soccer,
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
                  'No live matches at the moment',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 18,
                      tablet: 20,
                      desktop: 22,
                    ),
                    color: Colors.grey,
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
                    'Check back when matches are in progress',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            await _predictionController.updateLiveMatches();
          },
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: ListView.builder(
                padding: Responsive.responsivePadding(context),
                itemCount: liveMatches.length,
                itemBuilder: (context, index) {
                  final match = liveMatches[index];
                  return _buildLiveMatchCard(match);
                },
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildLiveMatchCard(Map<String, dynamic> match) {
    return Container(
      margin: EdgeInsets.only(
        bottom: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red.withOpacity(0.1), Colors.red.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'LIVE',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 12,
                        tablet: 13,
                        desktop: 14,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    '${match['homeTeamName']} vs ${match['awayTeamName']}',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 16,
                        tablet: 17,
                        desktop: 18,
                      ),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        match['homeTeamName'] ?? 'Home Team',
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 10.0
                            : 12.0,
                      ),
                      Container(
                        width: Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                        height: Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.red.withOpacity(0.3),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            match['homeScore']?.toString() ?? '0',
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 24,
                                tablet: 28,
                                desktop: 32,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ),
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
                Container(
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
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '-',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 24,
                        tablet: 28,
                        desktop: 32,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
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
                  child: Column(
                    children: [
                      Text(
                        match['awayTeamName'] ?? 'Away Team',
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(
                        height: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 10.0
                            : 12.0,
                      ),
                      Container(
                        width: Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                        height: Responsive.isMobile(context)
                            ? 60.0
                            : Responsive.isTablet(context)
                            ? 70.0
                            : 80.0,
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.red.withOpacity(0.3),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            match['awayScore']?.toString() ?? '0',
                            style: GoogleFonts.poppins(
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 24,
                                tablet: 28,
                                desktop: 32,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(
              height: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: Responsive.isMobile(context)
                      ? 16.0
                      : Responsive.isTablet(context)
                      ? 18.0
                      : 20.0,
                  color: Colors.grey,
                ),
                SizedBox(
                  width: Responsive.isMobile(context)
                      ? 8.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 12.0,
                ),
                Flexible(
                  child: Text(
                    'Started: ${_formatKickoffTime(match['kickoff'])}',
                    style: GoogleFonts.poppins(
                      color: Colors.grey,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 12,
                        tablet: 13,
                        desktop: 14,
                      ),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                if (match['lastUpdated'] != null)
                  Flexible(
                    child: Text(
                      'Updated: ${_formatLastUpdated(match['lastUpdated'])}',
                      style: GoogleFonts.poppins(
                        color: Colors.grey,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 12,
                          tablet: 13,
                          desktop: 14,
                        ),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
            if (match['week'] != null) ...[
              SizedBox(
                height: Responsive.isMobile(context)
                    ? 8.0
                    : Responsive.isTablet(context)
                    ? 10.0
                    : 12.0,
              ),
              Text(
                'Gameweek ${match['week']}',
                style: GoogleFonts.poppins(
                  color: Colors.grey,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 12,
                    tablet: 13,
                    desktop: 14,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatLastUpdated(String lastUpdatedString) {
    try {
      final lastUpdated = DateTime.parse(lastUpdatedString);
      final now = DateTime.now();
      final difference = now.difference(lastUpdated);

      if (difference.inMinutes < 1) {
        return 'Just now';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes}m ago';
      } else {
        return '${difference.inHours}h ago';
      }
    } catch (e) {
      return 'Unknown';
    }
  }
}
