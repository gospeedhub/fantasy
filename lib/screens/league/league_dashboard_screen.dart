import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_controller.dart';
import '../../controllers/points_controller.dart';
import '../../models/league_model.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';

class LeagueDashboardScreen extends StatelessWidget {
  const LeagueDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final LeagueController leagueController = Get.find<LeagueController>();
    final PointsController pointsController = Get.find<PointsController>();
    final accent = AppTheme.accentColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leagues'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Obx(() {
        if (leagueController.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return RefreshIndicator(
          onRefresh: () async {
            await leagueController.loadUserLeagues();
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Welcome Section
              _buildWelcomeSection(context, accent),
              const SizedBox(height: 24),
              
              // Quick Actions
              _buildQuickActionsSection(context, accent),
              const SizedBox(height: 24),
              
              // User's Leagues
              _buildUserLeaguesSection(context, leagueController, accent),
              const SizedBox(height: 24),
              
              // League Rules Info
              _buildLeagueRulesSection(context, accent),
            ],
          ),
        );
      }),
      bottomNavigationBar: const MainBottomNav(currentIndex: 1),
    );
  }

  Widget _buildWelcomeSection(BuildContext context, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent.withOpacity(0.1), accent.withOpacity(0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.leaderboard, color: accent, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Fantasy Leagues',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Create or join leagues to compete with friends and other managers',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionsSection(BuildContext context, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                context,
                icon: Icons.add_circle_outline,
                title: 'Create League',
                subtitle: 'Start a new league',
                onTap: () => Get.toNamed(AppRoutes.leagueCreation),
                color: Colors.blue,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionCard(
                context,
                icon: Icons.group_add,
                title: 'Join League',
                subtitle: 'Enter invite code',
                onTap: () => Get.toNamed(AppRoutes.leagueJoin),
                color: Colors.purple,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                context,
                icon: Icons.sports_soccer,
                title: 'Predictions',
                subtitle: 'Make match predictions',
                onTap: () => _showPredictionOptions(context),
                color: Colors.orange,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionCard(
                context,
                icon: Icons.emoji_events,
                title: 'Season Winner',
                subtitle: 'Predict season winner',
                onTap: () => _showSeasonPredictionOptions(context),
                color: Colors.green,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildUserLeaguesSection(BuildContext context, LeagueController leagueController, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'My Leagues',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        if (leagueController.userLeagues.isEmpty)
          _buildEmptyLeaguesCard(context, accent)
        else
          ...leagueController.userLeagues.map((league) => 
            _buildLeagueCard(context, league, accent)
          ).toList(),
      ],
    );
  }

  Widget _buildEmptyLeaguesCard(BuildContext context, Color accent) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        children: [
          Icon(Icons.emoji_events_outlined, size: 48, color: Colors.grey[400]), 
          const SizedBox(height: 16),
          Text(
            'No Leagues Yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your first league or join an existing one to get started',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: () => Get.toNamed(AppRoutes.leagueCreation),
                icon: const Icon(Icons.add),
                label: const Text('Create League'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => Get.toNamed(AppRoutes.leagueJoin),
                icon: const Icon(Icons.group_add),
                label: const Text('Join League'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: accent,
                  side: BorderSide(color: accent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLeagueCard(BuildContext context, dynamic league, Color accent) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey[200]!,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events, color: accent, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      league.name ?? 'Unnamed League',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${league.currentParticipants ?? 0}/${league.maxParticipants ?? 20} members',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStatusColor(league.status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _getStatusText(league.status),
                  style: TextStyle(
                    color: _getStatusColor(league.status),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Invite Code: ${league.inviteCode ?? 'N/A'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      // TODO: Navigate to league details
                      Get.snackbar(
                        'League Details',
                        'League details screen coming soon!',
                        snackPosition: SnackPosition.BOTTOM,
                      );
                    },
                    child: const Text('View Details'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _draftTeamForLeague(league),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    child: const Text('Draft Team'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLeagueRulesSection(BuildContext context, Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
              const SizedBox(width: 8),
              Text(
                'League Rules',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.blue[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildRuleItem('Budget: 50 points per team'),
          _buildRuleItem('Goalkeepers: 1 point each'),
          _buildRuleItem('Defenders: 2 points each'),
          _buildRuleItem('Midfielders: 3 points each'),
          _buildRuleItem('Forwards: 5 points each'),
        ],
      ),
    );
  }

  Widget _buildRuleItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: Colors.blue[600], size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.blue[700],
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'drafting':
        return Colors.orange;
      case 'active':
        return Colors.green;
      case 'completed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String? status) {
    switch (status) {
      case 'drafting':
        return 'Drafting';
      case 'active':
        return 'Active';
      case 'completed':
        return 'Completed';
      default:
        return 'Unknown';
    }
  }

  void _showPredictionOptions(BuildContext context) {
    final LeagueController leagueController = Get.find<LeagueController>();
    if (leagueController.userLeagues.isEmpty) {
      Get.snackbar(
        'No Leagues',
        'You need to join a league first to make predictions',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (leagueController.userLeagues.length == 1) {
      final league = leagueController.userLeagues.first;
      Get.toNamed(AppRoutes.predictionDashboard, arguments: {
        'leagueId': league.id,
        'leagueName': league.name,
      });
    } else {
      showModalBottomSheet(
        context: context,
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select League for Predictions',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ...leagueController.userLeagues.map((league) => ListTile(
                leading: const Icon(Icons.leaderboard),
                title: Text(league.name),
                subtitle: Text('${league.currentParticipants}/${league.maxParticipants} members'),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(AppRoutes.predictionDashboard, arguments: {
                    'leagueId': league.id,
                    'leagueName': league.name,
                  });
                },
              )).toList(),
            ],
          ),
        ),
      );
    }
  }

  void _showSeasonPredictionOptions(BuildContext context) {
    final LeagueController leagueController = Get.find<LeagueController>();
    if (leagueController.userLeagues.isEmpty) {
      Get.snackbar(
        'No Leagues',
        'You need to join a league first to make season predictions',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (leagueController.userLeagues.length == 1) {
      final league = leagueController.userLeagues.first;
      Get.toNamed(AppRoutes.seasonWinnerPrediction, arguments: {
        'leagueId': league.id,
        'leagueName': league.name,
      });
    } else {
      showModalBottomSheet(
        context: context,
        builder: (context) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select League for Season Prediction',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ...leagueController.userLeagues.map((league) => ListTile(
                leading: const Icon(Icons.emoji_events),
                title: Text(league.name),
                subtitle: Text('${league.currentParticipants}/${league.maxParticipants} members'),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(AppRoutes.seasonWinnerPrediction, arguments: {
                    'leagueId': league.id,
                    'leagueName': league.name,
                  });
                },
              )).toList(),
            ],
          ),
        ),
      );
    }
  }

  void _draftTeamForLeague(League league) {
    // Set the current league in the controller
    final leagueController = Get.find<LeagueController>();
    leagueController.currentLeague.value = league;
    
    // Navigate to the league team draft screen
    Get.toNamed(AppRoutes.leagueTeamDraft, arguments: {
      'leagueId': league.id,
      'leagueName': league.name,
    });
  }
}

// Import the MainBottomNav widget
class MainBottomNav extends StatelessWidget {
  final int currentIndex;
  const MainBottomNav({super.key, required this.currentIndex});

  void _onTap(int index) {
    if (index == currentIndex) return;
    
    switch (index) {
      case 0:
        Get.offAllNamed('/home');
        break;
      case 1:
        Get.offAllNamed('/league');
        break;
      case 2:
        Get.offAllNamed('/team-builder');
        break;
      case 3:
        Get.offAllNamed('/referral/stats');
        break;
      case 4:
        Get.offAllNamed('/profile');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      backgroundColor: Colors.white,
      selectedItemColor: AppTheme.accentColor,
      unselectedItemColor: Colors.black54,
      type: BottomNavigationBarType.fixed,
      currentIndex: currentIndex,
      onTap: _onTap,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.leaderboard),
          label: 'Leagues',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.sports_soccer),
          label: 'Team Builder',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.card_giftcard),
          label: 'Referrals',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person),
          label: 'Profile',
        ),
      ],
    );
  }
}


