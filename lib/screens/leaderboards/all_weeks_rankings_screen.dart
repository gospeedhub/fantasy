import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../services/auth_service.dart';
import '../../widgets/search_modal_widget.dart';

class AllWeeksRankingsScreen extends StatefulWidget {
  const AllWeeksRankingsScreen({Key? key}) : super(key: key);

  @override
  State<AllWeeksRankingsScreen> createState() => _AllWeeksRankingsScreenState();
}

class _AllWeeksRankingsScreenState extends State<AllWeeksRankingsScreen> {
  final ScrollController _scrollController = ScrollController();
  late final WeeklyPerformanceController _weeklyController;
  final AuthService _authService = Get.find<AuthService>();

  List<Map<String, dynamic>> _leaderboard = [];
  List<Map<String, dynamic>> _filteredLeaderboard = [];
  List<Map<String, dynamic>> _top20Leaderboard = [];
  bool _isLoading = true;
  String _errorMessage = '';
  TextEditingController _searchController = TextEditingController();
  int _highlightedIndex = -1;

  // Current user info
  String _currentUserId = '';
  String _currentUserName = 'User';
  Map<String, dynamic>? _currentUserDetails;
  bool _showUserDetails = false;

  // Week selection
  int _selectedWeek = 5; // Default to current week
  List<int> _availableWeeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
  bool _isLoadingTableContent = false;

  // Search modal state
  bool _showSearchModal = false;

  @override
  void initState() {
    super.initState();

    // Initialize controller with error handling
    try {
      _weeklyController = Get.find<WeeklyPerformanceController>();
      print('✅ AllWeeksRankingsScreen: WeeklyPerformanceController found');
    } catch (e) {
      print(
        '❌ AllWeeksRankingsScreen: Failed to find WeeklyPerformanceController: $e',
      );
      // Try to put it if it doesn't exist
      try {
        _weeklyController = Get.put(
          WeeklyPerformanceController(),
          permanent: true,
        );
        print('✅ AllWeeksRankingsScreen: WeeklyPerformanceController created');
      } catch (putError) {
        print(
          '❌ AllWeeksRankingsScreen: Failed to create WeeklyPerformanceController: $putError',
        );
        rethrow;
      }
    }

    // Listen to controller changes for auto-refresh
    _weeklyController.addListener(_onControllerDataChanged);

    _getCurrentUserInfo();
    _loadAvailableWeeks();

    // Load leaderboard with error handling
    try {
      _loadLeaderboard();
    } catch (e) {
      print('❌ AllWeeksRankingsScreen: Error in _loadLeaderboard: $e');
    }

    // Set loading to false after a short delay to show the UI immediately
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });

    _searchController.addListener(_filterLeaderboard);

    // Listen to auth service user changes
    _authService.user.listen((user) {
      debugPrint('Auth service user changed: $user');
      if (user != null && mounted) {
        setState(() {
          _currentUserId = user.uid;
          _currentUserName = user.displayName ?? user.email ?? 'User';
        });
        debugPrint(
          'User info updated from auth service: $_currentUserName (${_currentUserId})',
        );
      } else if (user == null && mounted) {
        debugPrint('Auth service user became null, checking Firebase Auth...');
        // If AuthService user becomes null, check Firebase Auth as fallback
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          debugPrint(
            'Found user in Firebase Auth fallback: ${firebaseUser.uid}',
          );
          setState(() {
            _currentUserId = firebaseUser.uid;
            _currentUserName =
                firebaseUser.displayName ?? firebaseUser.email ?? 'User';
          });
        }
      }
    });
  }

  /// Handle controller data changes for auto-refresh
  void _onControllerDataChanged() {
    if (mounted) {
      setState(() {
        // Trigger UI update when controller data changes
      });
    }
  }

  Future<void> _loadAvailableWeeks() async {
    // Load all available weeks
    print('🎯 AllWeeksRankingsScreen: Loading all available weeks');
    await _weeklyController.loadAvailableGameweeks();

    if (_weeklyController.availableGameweeks.isNotEmpty) {
      setState(() {
        _availableWeeks = _weeklyController.availableGameweeks.toList();

        // Set selected week to latest available gameweek (current week)
        if (_availableWeeks.isNotEmpty) {
          _selectedWeek = _availableWeeks.last; // Use the latest available week
          print('📊 Set selected week to current gameweek: $_selectedWeek');
        }

        print('📊 Available weeks: $_availableWeeks');
        print('📊 Selected week: $_selectedWeek');
      });
    } else {
      setState(() {
        _availableWeeks = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
        _selectedWeek = 5; // Default to current week (week 5)
        print('⚠️ No weeks with standings data found, using default weeks');
      });
    }
  }

  @override
  void dispose() {
    _weeklyController.removeListener(_onControllerDataChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentUserInfo() async {
    try {
      debugPrint('Getting current user info...');
      final user = _authService.user.value;
      debugPrint('Auth service user: $user');

      if (user != null) {
        debugPrint('User found: ${user.uid}, displayName: ${user.displayName}');
        setState(() {
          _currentUserId = user.uid;
          _currentUserName = user.displayName ?? user.email ?? 'User';
        });
        debugPrint('Current user set: $_currentUserName (${_currentUserId})');
      } else {
        debugPrint(
          'No user found in auth service, checking Firebase Auth directly...',
        );
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          debugPrint('Found user in Firebase Auth: ${firebaseUser.uid}');
          setState(() {
            _currentUserId = firebaseUser.uid;
            _currentUserName =
                firebaseUser.displayName ?? firebaseUser.email ?? 'User';
          });
          debugPrint(
            'Current user set from Firebase: $_currentUserName (${_currentUserId})',
          );
        } else {
          debugPrint('No user found in Firebase Auth either');
          setState(() {
            _currentUserId = '';
            _currentUserName = 'User';
          });
        }
      }
    } catch (e) {
      debugPrint('Error getting current user: $e');
      setState(() {
        _currentUserId = '';
        _currentUserName = 'User';
      });
    }
  }

  Future<void> _loadLeaderboard() async {
    try {
      setState(() {
        _isLoadingTableContent = true;
        _errorMessage = '';
      });

      // Load weekly data for selected week
      print(
        '🎯 AllWeeksRankingsScreen: Loading weekly data for week $_selectedWeek',
      );
      try {
        await _weeklyController.loadWeeklyStandings(_selectedWeek);
        print(
          '🎯 AllWeeksRankingsScreen: Controller method completed, standings count: ${_weeklyController.weeklyStandings.length}',
        );
      } catch (e) {
        print(
          '❌ AllWeeksRankingsScreen: Error calling loadWeeklyStandings: $e',
        );
        setState(() {
          _errorMessage = 'Failed to load weekly standings: $e';
        });
        return;
      }

      if (_weeklyController.weeklyStandings.isNotEmpty) {
        print(
          '📊 Weekly standings loaded: ${_weeklyController.weeklyStandings.length} teams',
        );

        setState(() {
          _leaderboard = _weeklyController.weeklyStandings
              .map(
                (standing) => {
                  'rank': standing['rank'],
                  'name':
                      standing['userDisplayName'] ??
                      standing['teamName'] ??
                      'Unknown User',
                  'team': standing['teamName'] ?? 'Unknown Team',
                  'rating': standing['totalPoints'] ?? standing['points'] ?? 0,
                  'image': 'https://via.placeholder.com/40',
                  'userId': standing['userId'],
                  'userDisplayName':
                      standing['userDisplayName'] ?? 'Unknown User',
                  'captainPoints': standing['captainPoints'] ?? 0,
                  'benchPoints': standing['benchPoints'] ?? 0,
                },
              )
              .toList();

          // Show only top 20 users in their natural order (no current user filtering)
          _top20Leaderboard = _leaderboard.take(20).toList();
          _filteredLeaderboard = List.from(_top20Leaderboard);
        });

        print('📊 Processed leaderboard: ${_leaderboard.length} teams');
        print('📊 Top 20 leaderboard: ${_top20Leaderboard.length} teams');
      } else {
        print('⚠️ No weekly standings data available for week $_selectedWeek');
        // No data available for this week
        setState(() {
          _leaderboard = [];
          _top20Leaderboard = [];
          _filteredLeaderboard = [];
          _errorMessage = 'No standings data available for Week $_selectedWeek';
        });
      }
    } catch (e) {
      debugPrint('Error loading fantasy league leaderboard: $e');
      setState(() {
        _errorMessage = 'Failed to load leaderboard: $e';
      });
      _loadMockLeaderboard();
    } finally {
      setState(() {
        _isLoadingTableContent = false;
        _isLoading = false;
      });
    }
  }

  void _loadMockLeaderboard() {
    // Check if current week has data
    if (!_hasWeekData(_selectedWeek)) {
      setState(() {
        _leaderboard = [];
        _top20Leaderboard = [];
        _filteredLeaderboard = [];
        _isLoadingTableContent = false;
        _isLoading = false; // Clear initial loading state
      });
      return;
    }

    // Generate mock data for the selected week
    final mockData = _generateWeeklyMockData(_selectedWeek);

    setState(() {
      _leaderboard = mockData;

      // Show only top 20 users in their natural order (no current user filtering)
      _top20Leaderboard = _leaderboard.take(20).toList();
      _filteredLeaderboard = List.from(_top20Leaderboard);
      _isLoadingTableContent = false;
      _isLoading = false; // Clear initial loading state
    });
  }

  List<Map<String, dynamic>> _generateWeeklyMockData(int week) {
    // Generate different mock data for each week
    final baseNames = [
      "FantasyMaster",
      "GoalGetter",
      "TeamBuilder",
      "SoccerFan",
      "LeagueLegend",
      "Champion",
      "TopScorer",
      "ProManager",
      "ElitePlayer",
      "Alex Johnson",
      "Sarah Williams",
      "Michael Brown",
      "Emma Davis",
      "James Wilson",
      "Lisa Anderson",
      "David Taylor",
      "Jennifer Martinez",
      "Robert Garcia",
      "Maria Rodriguez",
      "Christopher Lee",
      "Amanda White",
      "Daniel Clark",
      "Jessica Hall",
      "Matthew Lewis",
      "Ashley Walker",
      "Joshua Allen",
      "Stephanie Young",
      "Andrew King",
      "Nicole Wright",
      "Manager",
    ];

    final baseTeams = [
      "Liverpool",
      "Arsenal",
      "Aston Villa",
      "Barnsley",
      "Birmingham City",
      "Blackpool",
      "Bournemouth",
      "Fulham",
      "Huddersfield Town",
      "Manchester United",
      "Chelsea",
      "Tottenham",
      "Manchester City",
      "Leicester City",
      "West Ham",
      "Newcastle",
      "Brighton",
      "Crystal Palace",
      "Everton",
      "Wolves",
      "Burnley",
      "Sheffield United",
      "Nottingham Forest",
      "Luton Town",
      "Ipswich Town",
      "Southampton",
      "Leeds United",
      "Cardiff City",
      "Swansea City",
      "Fantasy Team",
    ];

    // Create different rankings for each week
    List<Map<String, dynamic>> weeklyData = [];

    for (int i = 0; i < 30; i++) {
      // Shuffle rankings based on week to create different weekly results
      int rank = i + 1;
      int nameIndex = (i + week * 3) % baseNames.length;
      int teamIndex = (i + week * 2) % baseTeams.length;

      // Adjust ratings based on week (some variation)
      int baseRating = 1250 - (i * 25);
      int weekVariation = (week - 1) * 10; // Small variation per week
      int rating = (baseRating + weekVariation).clamp(400, 1300);

      weeklyData.add({
        "rank": rank,
        "name": baseNames[nameIndex],
        "team": baseTeams[teamIndex],
        "rating": rating,
        "image": "https://via.placeholder.com/40",
      });
    }

    return weeklyData;
  }

  void _filterLeaderboard() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredLeaderboard = List.from(_top20Leaderboard);
        _showUserDetails = false;
        _currentUserDetails = null;
      } else {
        // First check if the search matches someone in top 20
        _filteredLeaderboard = _top20Leaderboard.where((player) {
          return player["name"].toLowerCase().contains(query) ||
              player["team"].toLowerCase().contains(query) ||
              player["rank"].toString().contains(query) ||
              player["rating"].toString().contains(query);
        }).toList();

        // If no matches in top 20, search in full leaderboard
        if (_filteredLeaderboard.isEmpty) {
          _searchInFullLeaderboard(query);
        } else {
          _showUserDetails = false;
          _currentUserDetails = null;
        }
      }
    });
  }

  void _searchInFullLeaderboard(String query) async {
    setState(() {
      _isLoadingTableContent = true;
      _showUserDetails = false;
    });

    // Simulate loading delay
    await Future.delayed(Duration(milliseconds: 1500));

    // Search in full leaderboard
    final matches = _leaderboard.where((player) {
      return player["name"].toLowerCase().contains(query) ||
          player["team"].toLowerCase().contains(query) ||
          player["rank"].toString().contains(query) ||
          player["rating"].toString().contains(query);
    }).toList();

    setState(() {
      _isLoadingTableContent = false;
      if (matches.isNotEmpty) {
        _currentUserDetails = matches.first;
        _showUserDetails = true;
        // Add the searched user to the top of the leaderboard
        _filteredLeaderboard = [matches.first, ..._top20Leaderboard];
      } else {
        // No matches found in leaderboard - show "User not found" message
        _currentUserDetails = {
          "rank": 0,
          "name": "User not found",
          "team": "Not ranked this week",
          "rating": 0,
          "image": "https://via.placeholder.com/40",
          "noData": true,
          "notFound": true, // Flag to identify not found user
        };
        _showUserDetails = true;
        _filteredLeaderboard = [_currentUserDetails!, ..._top20Leaderboard];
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

  // Public method to show search modal (called from parent)
  void showSearchModal() {
    setState(() {
      _showSearchModal = true;
    });
  }

  void _hideSearchModal() {
    setState(() {
      _showSearchModal = false;
    });
  }

  // Helper method to check if week has data
  bool _hasWeekData(int week) {
    // For demo purposes, weeks 1-6 have data, weeks 7+ show "no data available"
    return week <= 6;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.surfaceSoft,
        appBar: AppBar(
          title: Text(
            'All Weeks Rankings',
            style: GoogleFonts.poppins(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: Text(
          'All Weeks Rankings',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            onPressed: showSearchModal,
            icon: const Icon(Icons.search, color: Colors.white),
            tooltip: 'Search Rankings',
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppTheme.primaryColor.withOpacity(0.05), Colors.white],
              ),
            ),
            child: Column(
              children: [
                // Week Selection Dropdown
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withOpacity(0.2),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        color: AppTheme.primaryColor,
                        size: 20,
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Select Week:',
                        style: GoogleFonts.poppins(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: DropdownButton<int>(
                          value: _selectedWeek,
                          isExpanded: true,
                          underline: Container(),
                          items: _availableWeeks.map((int week) {
                            return DropdownMenuItem<int>(
                              value: week,
                              child: Text(
                                'Week $week',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (int? newValue) {
                            if (newValue != null) {
                              setState(() {
                                _selectedWeek = newValue;
                                _showUserDetails = false;
                                _currentUserDetails = null;
                                _searchController.clear();
                              });
                              _loadLeaderboard();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Table Container with Rounded Corners
                Expanded(
                  child: Container(
                    margin: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                            child: Column(
                              children: [
                                // Week title
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    'Week $_selectedWeek Rankings',
                                    style: GoogleFonts.poppins(
                                      color: AppTheme.primaryColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                // Column headers
                                Row(
                                  children: [
                                    _buildHeaderCell("Rank", 40),
                                    SizedBox(width: 8),
                                    _buildHeaderCell("Pic", 50),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "User Info",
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
                              ],
                            ),
                          ),

                          // Scrollable Player List
                          Expanded(
                            child: _isLoadingTableContent
                                ? Center(
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          CircularProgressIndicator(
                                            color: AppTheme.primaryColor,
                                          ),
                                          SizedBox(height: 16),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Text(
                                              "Loading Week $_selectedWeek data...",
                                              style: GoogleFonts.poppins(
                                                color: Colors.grey[600],
                                                fontSize: 14,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : _errorMessage.isNotEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.error_outline,
                                          color: Colors.grey[400],
                                          size: 48,
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          _errorMessage,
                                          style: GoogleFonts.poppins(
                                            color: Colors.grey[600],
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        SizedBox(height: 16),
                                        ElevatedButton(
                                          onPressed: _loadLeaderboard,
                                          child: const Text('Retry'),
                                        ),
                                      ],
                                    ),
                                  )
                                : _filteredLeaderboard.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.calendar_today,
                                          color: Colors.grey[400],
                                          size: 48,
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          "No ranking on Week $_selectedWeek",
                                          style: GoogleFonts.poppins(
                                            color: Colors.grey[400],
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Padding(
                                          padding: EdgeInsets.only(top: 8),
                                          child: Text(
                                            "This week's rankings are not available yet",
                                            style: GoogleFonts.poppins(
                                              color: Colors.grey[500],
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollController,
                                    itemCount: _filteredLeaderboard.length,
                                    itemBuilder: (context, index) {
                                      final player =
                                          _filteredLeaderboard[index];
                                      final isHighlighted =
                                          index == _highlightedIndex;
                                      final isSearchedUser =
                                          _showUserDetails &&
                                          _currentUserDetails != null &&
                                          player["name"] ==
                                              _currentUserDetails!["name"];
                                      final isNoDataUser =
                                          player["noData"] == true;
                                      final isNotFoundUser =
                                          player["notFound"] == true;

                                      return Stack(
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              color: isNotFoundUser
                                                  ? Colors.red.withOpacity(0.1)
                                                  : isHighlighted ||
                                                        isSearchedUser
                                                  ? Colors.green.withOpacity(
                                                      0.2,
                                                    )
                                                  : index % 2 == 0
                                                  ? Colors.white
                                                  : AppTheme.primaryColor
                                                        .withOpacity(0.02),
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
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          isNoDataUser ||
                                                                  isNotFoundUser
                                                              ? "--"
                                                              : player["rank"]
                                                                    .toString()
                                                                    .padLeft(
                                                                      2,
                                                                      '0',
                                                                    ),
                                                          style: GoogleFonts.poppins(
                                                            color:
                                                                isNoDataUser ||
                                                                    isNotFoundUser
                                                                ? Colors
                                                                      .grey[500]
                                                                : isHighlighted ||
                                                                      isSearchedUser
                                                                ? Colors
                                                                      .green[800]
                                                                : AppTheme
                                                                      .primaryColor,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontSize: 14,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(width: 8),

                                                // Player Picture
                                                SizedBox(
                                                  width: 50,
                                                  child: CircleAvatar(
                                                    radius: 18,
                                                    backgroundColor:
                                                        isNotFoundUser
                                                        ? Colors.red[100]
                                                        : isSearchedUser
                                                        ? Colors.green[100]
                                                        : Colors.grey[300],
                                                    child: Icon(
                                                      isNotFoundUser
                                                          ? Icons.person_off
                                                          : Icons.person,
                                                      color: isNotFoundUser
                                                          ? Colors.red[700]
                                                          : isSearchedUser
                                                          ? Colors.green[700]
                                                          : Colors.grey[600],
                                                      size: 20,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(width: 8),

                                                // Player Info
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        isNoDataUser
                                                            ? "No details in this week"
                                                            : isNotFoundUser
                                                            ? player["name"]
                                                            : player["name"],
                                                        style: GoogleFonts.poppins(
                                                          color: isNoDataUser
                                                              ? Colors.grey[600]
                                                              : isNotFoundUser
                                                              ? Colors.red[700]
                                                              : isHighlighted ||
                                                                    isSearchedUser
                                                              ? Colors
                                                                    .green[800]
                                                              : Colors.black87,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontSize: 14,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        maxLines: 1,
                                                      ),
                                                      SizedBox(height: 2),
                                                      Text(
                                                        isNoDataUser
                                                            ? "--"
                                                            : isNotFoundUser
                                                            ? player["team"]
                                                            : player["team"],
                                                        style: GoogleFonts.poppins(
                                                          color: isNoDataUser
                                                              ? Colors.grey[500]
                                                              : isNotFoundUser
                                                              ? Colors.red[600]
                                                              : isHighlighted ||
                                                                    isSearchedUser
                                                              ? Colors
                                                                    .green[700]
                                                              : Colors
                                                                    .grey[600],
                                                          fontSize: 11,
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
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
                                                      color:
                                                          isNoDataUser ||
                                                              isNotFoundUser
                                                          ? Colors.grey[300]
                                                          : _getRatingColor(
                                                              player["rating"],
                                                            ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Center(
                                                      child: Text(
                                                        isNoDataUser ||
                                                                isNotFoundUser
                                                            ? "--"
                                                            : player["rating"]
                                                                  .toString(),
                                                        style: GoogleFonts.poppins(
                                                          color:
                                                              isNoDataUser ||
                                                                  isNotFoundUser
                                                              ? Colors.grey[600]
                                                              : Colors.white,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // Close button for searched user
                                          if (isSearchedUser)
                                            Positioned(
                                              top: 4,
                                              right: 4,
                                              child: InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _showUserDetails = false;
                                                    _currentUserDetails = null;
                                                    _searchController.clear();
                                                    _filteredLeaderboard =
                                                        List.from(
                                                          _top20Leaderboard,
                                                        ); // Reset to top 20
                                                  });
                                                },
                                                child: Container(
                                                  padding: EdgeInsets.all(4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.green
                                                        .withOpacity(0.8),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Icon(
                                                    Icons.close,
                                                    color: Colors.white,
                                                    size: 14,
                                                  ),
                                                ),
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
          ),
          // Search Modal Overlay
          if (_showSearchModal)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.5),
                child: Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: SearchModalWidget(
                    selectedViewType: 'weekly',
                    selectedWeek: _selectedWeek,
                    availableWeeks: _availableWeeks,
                    leaderboard: _leaderboard,
                    onClose: _hideSearchModal,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
