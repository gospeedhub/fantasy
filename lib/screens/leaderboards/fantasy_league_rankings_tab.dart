import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../controllers/scoring_controller.dart';
import '../../services/auth_service.dart';
import '../../theme/theme.dart';

class FantasyLeagueRankingsTab extends StatefulWidget {
  const FantasyLeagueRankingsTab({Key? key}) : super(key: key);

  @override
  State<FantasyLeagueRankingsTab> createState() =>
      _FantasyLeagueRankingsTabState();
}

class _FantasyLeagueRankingsTabState extends State<FantasyLeagueRankingsTab> {
  final ScoringController _scoringController = Get.find<ScoringController>();
  final AuthService _authService = Get.find<AuthService>();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _leaderboard = [];
  List<Map<String, dynamic>> _filteredLeaderboard = [];
  bool _isLoading = true;
  String _errorMessage = '';
  TextEditingController _searchController = TextEditingController();
  int _highlightedIndex = -1;

  // Current user info
  String _currentUserName = 'Manager';

  int _currentUserScore = 990;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
    _searchController.addListener(_filterLeaderboard);
    _getCurrentUserInfo();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _getCurrentUserInfo() {
    final user = _authService.currentUser;
    if (user != null) {
      setState(() {
        _currentUserName = user.displayName?.trim().isNotEmpty == true
            ? user.displayName!
            : 'Manager';
      });
    }
  }

  Future<void> _loadLeaderboard() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });

      // Get fantasy league leaderboard
      final result = await _scoringController.getLeaderboard(
        scope: 'seasonal',
        key: 'fantasy_league_global',
        season: '2025/26',
      );

      if (result != null && result['leaderboard'] != null) {
        setState(() {
          _leaderboard = List<Map<String, dynamic>>.from(result['leaderboard']);
          _filteredLeaderboard = List.from(_leaderboard);
          _isLoading = false;
        });
      } else {
        // Fallback to mock data if API fails
        _loadMockLeaderboard();
      }
    } catch (e) {
      debugPrint('Error loading fantasy league leaderboard: $e');
      _loadMockLeaderboard();
    }
  }

  void _loadMockLeaderboard() {
    // Mock data for demonstration - 30 users for better testing
    final mockData = [
      {
        "rank": 1,
        "name": "FantasyMaster",
        "team": "Liverpool",
        "rating": 1250,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 2,
        "name": "GoalGetter",
        "team": "Arsenal",
        "rating": 1180,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 3,
        "name": "TeamBuilder",
        "team": "Aston Villa",
        "rating": 1150,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 4,
        "name": "SoccerFan",
        "team": "Barnsley",
        "rating": 1100,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 5,
        "name": "LeagueLegend",
        "team": "Birmingham City",
        "rating": 1080,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 6,
        "name": "Champion",
        "team": "Blackpool",
        "rating": 1050,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 7,
        "name": "TopScorer",
        "team": "Bournemouth",
        "rating": 1020,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 8,
        "name": _currentUserName, // Current user at rank 8
        "team": "Fantasy Team",
        "rating": _currentUserScore,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 9,
        "name": "ProManager",
        "team": "Fulham",
        "rating": 950,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 10,
        "name": "ElitePlayer",
        "team": "Huddersfield Town",
        "rating": 920,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 11,
        "name": "Alex Johnson",
        "team": "Manchester United",
        "rating": 900,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 12,
        "name": "Sarah Williams",
        "team": "Chelsea",
        "rating": 880,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 13,
        "name": "Michael Brown",
        "team": "Tottenham",
        "rating": 860,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 14,
        "name": "Emma Davis",
        "team": "Manchester City",
        "rating": 840,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 15,
        "name": "James Wilson",
        "team": "Leicester City",
        "rating": 820,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 16,
        "name": "Lisa Anderson",
        "team": "West Ham",
        "rating": 800,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 17,
        "name": "David Taylor",
        "team": "Newcastle",
        "rating": 780,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 18,
        "name": "Jennifer Martinez",
        "team": "Brighton",
        "rating": 760,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 19,
        "name": "Robert Garcia",
        "team": "Crystal Palace",
        "rating": 740,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 20,
        "name": "Maria Rodriguez",
        "team": "Everton",
        "rating": 720,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 21,
        "name": "Christopher Lee",
        "team": "Wolves",
        "rating": 700,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 22,
        "name": "Amanda White",
        "team": "Burnley",
        "rating": 680,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 23,
        "name": "Daniel Clark",
        "team": "Sheffield United",
        "rating": 660,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 24,
        "name": "Jessica Hall",
        "team": "Nottingham Forest",
        "rating": 640,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 25,
        "name": "Matthew Lewis",
        "team": "Luton Town",
        "rating": 620,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 26,
        "name": "Ashley Walker",
        "team": "Ipswich Town",
        "rating": 600,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 27,
        "name": "Joshua Allen",
        "team": "Southampton",
        "rating": 580,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 28,
        "name": "Stephanie Young",
        "team": "Leeds United",
        "rating": 560,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 29,
        "name": "Andrew King",
        "team": "Cardiff City",
        "rating": 540,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 30,
        "name": "Nicole Wright",
        "team": "Swansea City",
        "rating": 520,
        "image": "https://via.placeholder.com/40",
      },
    ];

    setState(() {
      _leaderboard = mockData;
      _filteredLeaderboard = List.from(_leaderboard);
      _isLoading = false;
    });
  }

  void _filterLeaderboard() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredLeaderboard = List.from(_leaderboard);
      } else {
        _filteredLeaderboard = _leaderboard.where((player) {
          return player["name"].toLowerCase().contains(query) ||
              player["team"].toLowerCase().contains(query) ||
              player["rank"].toString().contains(query) ||
              player["rating"].toString().contains(query);
        }).toList();
      }
    });
  }

  // Helper methods
  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Color _getRatingColor(int rating) {
    if (rating >= 1200) return Colors.green;
    if (rating >= 1000) return Colors.blue;
    if (rating >= 800) return Colors.orange;
    return Colors.red;
  }

  void _scrollToMyPosition() {
    // Find the user's position in the filtered leaderboard
    int userIndex = _filteredLeaderboard.indexWhere(
      (player) => player["name"] == _currentUserName,
    );

    if (userIndex != -1 && _scrollController.hasClients) {
      // Set highlighted index for blinking effect
      setState(() {
        _highlightedIndex = userIndex;
      });

      // Calculate the position to scroll to (center the user in the screen)
      double itemHeight = 60.0; // Approximate height of each list item
      double screenHeight = MediaQuery.of(context).size.height;
      double availableHeight =
          screenHeight - 200; // Account for app bar and other UI
      double centerOffset = availableHeight / 2;

      // Calculate scroll position to center the user's row
      double userPosition = userIndex * itemHeight;
      double scrollPosition = userPosition - centerOffset;

      // Ensure we don't scroll above the top
      scrollPosition = scrollPosition.clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );

      // Scroll to center the user's position
      _scrollController.animateTo(
        scrollPosition,
        duration: Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );

      // Remove highlight after 3 seconds
      Future.delayed(Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _highlightedIndex = -1;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Unable to load rankings',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadLeaderboard,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.primaryColor.withOpacity(0.05), Colors.white],
        ),
      ),
      child: Column(
        children: [
          // Search Bar with Me Button
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: "Search managers...",
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      prefixIcon: Icon(
                        Icons.search,
                        color: AppTheme.primaryColor,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppTheme.primaryColor.withOpacity(0.2),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppTheme.primaryColor.withOpacity(0.2),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: AppTheme.primaryColor,
                          width: 2,
                        ),
                      ),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    style: TextStyle(color: Colors.black87),
                  ),
                ),
                SizedBox(width: 8),
                // Me Button
                InkWell(
                  onTap: _scrollToMyPosition,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryColor.withOpacity(0.3),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person, color: Colors.white, size: 18),
                        SizedBox(width: 4),
                        Text(
                          "Me",
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Table Container with Rounded Corners
          Expanded(
            child: Container(
              margin: EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    spreadRadius: 1,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    // Fixed Table Header
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildHeaderCell("Rank", 40),
                          SizedBox(width: 8),
                          _buildHeaderCell("Pic", 50),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "Manager Info",
                              style: GoogleFonts.poppins(
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          _buildHeaderCell("Points", 50),
                        ],
                      ),
                    ),

                    // Scrollable Player List
                    Expanded(
                      child: _filteredLeaderboard.isEmpty
                          ? Center(
                              child: Text(
                                "No managers found",
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 16,
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              itemCount: _filteredLeaderboard.length,
                              itemBuilder: (context, index) {
                                final player = _filteredLeaderboard[index];
                                final isHighlighted =
                                    index == _highlightedIndex;

                                return Stack(
                                  children: [
                                    Container(
                                      color: isHighlighted
                                          ? Colors.green.withOpacity(0.2)
                                          : index % 2 == 0
                                          ? Colors.white
                                          : AppTheme.primaryColor.withOpacity(
                                              0.02,
                                            ),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          // Rank
                                          SizedBox(
                                            width: 40,
                                            child: Text(
                                              player["rank"].toString().padLeft(
                                                2,
                                                '0',
                                              ),
                                              style: GoogleFonts.poppins(
                                                color: isHighlighted
                                                    ? Colors.green[800]
                                                    : AppTheme.primaryColor,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 8),

                                          // Player Picture
                                          SizedBox(
                                            width: 50,
                                            child: CircleAvatar(
                                              radius: 18,
                                              backgroundColor: Colors.grey[300],
                                              child: Icon(
                                                Icons.person,
                                                color: Colors.grey[600],
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 8),

                                          // Player Info
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  player["name"],
                                                  style: GoogleFonts.poppins(
                                                    color: isHighlighted
                                                        ? Colors.green[800]
                                                        : Colors.black87,
                                                    fontWeight: FontWeight.w500,
                                                    fontSize: 14,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                                SizedBox(height: 2),
                                                Text(
                                                  player["team"],
                                                  style: GoogleFonts.poppins(
                                                    color: isHighlighted
                                                        ? Colors.green[700]
                                                        : Colors.grey[600],
                                                    fontSize: 11,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              ],
                                            ),
                                          ),
                                          SizedBox(width: 8),

                                          // Rating
                                          SizedBox(
                                            width: 50,
                                            child: Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: _getRatingColor(
                                                  player["rating"],
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  player["rating"].toString(),
                                                  style: GoogleFonts.poppins(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
