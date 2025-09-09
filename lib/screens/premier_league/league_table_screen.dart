import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_table_controller.dart';
import '../../models/league_table_model.dart';
import '../../theme/theme.dart';
import '../../widgets/main_bottom_nav.dart';
import '../../utils/network_config.dart';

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
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOut));
    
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
      appBar: _buildAppBar(),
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
      bottomNavigationBar: const MainBottomNav(currentIndex: 0),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text(
        'EPL League Table',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
          fontSize: 20,
        ),
      ),
      backgroundColor: AppTheme.primaryColor,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () => _controller.refreshLeagueTable(),
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Loading league table...'),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 64, color: Colors.red),
          const SizedBox(height: 16),
          Text(
            'Failed to load league table',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            _controller.errorMessage.value,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _controller.refreshLeagueTable(),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.table_chart, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text('No league table data available'),
        ],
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
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.primaryColor.withOpacity(0.8)],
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
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Gameweek ${leagueTable.gameweek}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Updated ${_formatLastUpdated(leagueTable.lastUpdated)}',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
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
            child: const Icon(
              Icons.emoji_events,
              color: Colors.white,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandingsTitle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: const Text(
        'Standings',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildLeaguePositions() {
    return Container(
      margin: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildPositionChip('Champions League', Colors.blue, '1-4'),
            const SizedBox(width: 8),
            _buildPositionChip('Europa League', Colors.purple, '5-6'),
            const SizedBox(width: 8),
            _buildPositionChip('Conference League', Colors.teal, '7'),
            const SizedBox(width: 8),
            _buildPositionChip('Relegation', Colors.red, '18-20'),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionChip(String label, Color color, String positions) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$label ($positions)',
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(LeagueTable leagueTable) {
    return Container(
      margin: const EdgeInsets.all(16),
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
              width: 800, // Fixed width to ensure all columns are visible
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
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey[600]!.withOpacity(0.8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swipe_left, color: Colors.white, size: 12),
                  SizedBox(width: 4),
                  Text(
                    'Swipe',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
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
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 12,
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
          bottom: BorderSide(
            color: Colors.grey[100]!,
            width: 0.5,
          ),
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
            SizedBox(width: 40, child: _buildStatText('${entry.goalDifference >= 0 ? '+' : ''}${entry.goalDifference}')),
            SizedBox(width: 40, child: _buildStatText('${entry.points}', isPoints: true)),
            
            // Form
            SizedBox(
              width: 80,
              child: _buildFormDisplay(entry.form),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatText(String text, {bool isPoints = false}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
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
