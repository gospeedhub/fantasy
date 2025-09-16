import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/search_modal_widget.dart';

// Helper widget to dismiss keyboard when tapping outside
class KeyboardDismissOnTap extends StatelessWidget {
  final Widget child;

  const KeyboardDismissOnTap({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: child,
    );
  }
}

class FantasyLeagueRankingsTab extends StatefulWidget {
  final Function(VoidCallback)? onSearchCallbackRegistered;

  const FantasyLeagueRankingsTab({Key? key, this.onSearchCallbackRegistered})
    : super(key: key);

  @override
  State<FantasyLeagueRankingsTab> createState() =>
      _FantasyLeagueRankingsTabState();
}

class _FantasyLeagueRankingsTabState extends State<FantasyLeagueRankingsTab> {
  final ScrollController _scrollController = ScrollController();
  late final WeeklyPerformanceController _weeklyController;
  final ApiService _apiService = ApiService();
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
  int _currentUserScore = 990;
  Map<String, dynamic>? _currentUserDetails;
  bool _showUserDetails = false;

  // View type and week selection
  String _selectedViewType = 'seasonal'; // 'seasonal' or 'weekly'
  int _selectedWeek = 5; // Default to current week (week 5)
  List<int> _availableWeeks = [
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
  ]; // Available weeks

  // Separate loading state for table content only
  bool _isLoadingTableContent = false;

  // Search modal state
  bool _showSearchModal = false;

  @override
  void initState() {
    super.initState();

    // Register the search callback with parent
    if (widget.onSearchCallbackRegistered != null) {
      widget.onSearchCallbackRegistered!(() => showSearchModal());
    }

    // Initialize controller with error handling
    try {
      _weeklyController = Get.find<WeeklyPerformanceController>();
      print('✅ FantasyLeagueRankingsTab: WeeklyPerformanceController found');
    } catch (e) {
      print(
        '❌ FantasyLeagueRankingsTab: Failed to find WeeklyPerformanceController: $e',
      );
      // Try to put it if it doesn't exist
      try {
        _weeklyController = Get.put(
          WeeklyPerformanceController(),
          permanent: true,
        );
        print(
          '✅ FantasyLeagueRankingsTab: WeeklyPerformanceController created',
        );
      } catch (putError) {
        print(
          '❌ FantasyLeagueRankingsTab: Failed to create WeeklyPerformanceController: $putError',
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
      print('❌ FantasyLeagueRankingsTab: Error in _loadLeaderboard: $e');
    }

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
    // Update available weeks from controller (only weeks with standings)
    print(
      '🎯 FantasyLeagueRankingsTab: Loading available weeks with standings',
    );
    await _weeklyController.loadAvailableGameweeks();

    if (_weeklyController.availableGameweeks.isNotEmpty) {
      setState(() {
        _availableWeeks = _weeklyController.availableGameweeks.toList();

        // Set selected week to latest available gameweek (most recent with standings)
        if (_availableWeeks.isNotEmpty) {
          _selectedWeek = _availableWeeks.last; // Use the latest available week
          print(
            '📊 Set selected week to latest available gameweek: $_selectedWeek',
          );
        }

        print('📊 Available weeks with standings: $_availableWeeks');

        print(
          '📊 Current gameweek: ${_weeklyController.currentGameweek.value}',
        );

        print('📊 Selected week: $_selectedWeek');
      });
    } else {
      setState(() {
        _availableWeeks = [];

        _selectedWeek =
            5; // Default to current week (week 5) even if no standings
        print('⚠️ No weeks with standings data found');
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

      if (_selectedViewType == 'weekly') {
        // Load real weekly data
        print(
          '🎯 FantasyLeagueRankingsTab: Loading weekly data for week $_selectedWeek',
        );
        try {
          await _weeklyController.loadWeeklyStandings(_selectedWeek);
          print(
            '🎯 FantasyLeagueRankingsTab: Controller method completed, standings count: ${_weeklyController.weeklyStandings.length}',
          );
        } catch (e) {
          print(
            '❌ FantasyLeagueRankingsTab: Error calling loadWeeklyStandings: $e',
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
          print(
            '📊 First standing data: ${_weeklyController.weeklyStandings.first}',
          );
          print(
            '🔍 Current user info - ID: $_currentUserId, Name: $_currentUserName',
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
                    'rating':
                        standing['totalPoints'] ?? standing['points'] ?? 0,
                    'image': 'https://via.placeholder.com/40',
                    'userId': standing['userId'],
                    'userDisplayName':
                        standing['userDisplayName'] ?? 'Unknown User',
                    'captainPoints': standing['captainPoints'] ?? 0,
                    'benchPoints': standing['benchPoints'] ?? 0,
                  },
                )
                .toList();

            // Find current user and move them to first position
            _leaderboard = _reorderLeaderboardWithCurrentUserFirst(
              _leaderboard,
            );

            _top20Leaderboard = _leaderboard.take(20).toList();
            _filteredLeaderboard = List.from(_top20Leaderboard);
          });

          print('📊 Processed leaderboard: ${_leaderboard.length} teams');
          print('📊 Top 20 leaderboard: ${_top20Leaderboard.length} teams');
        } else {
          print(
            '⚠️ No weekly standings data available for week $_selectedWeek',
          );
          // No data available for this week
          setState(() {
            _leaderboard = [];
            _top20Leaderboard = [];
            _filteredLeaderboard = [];
            _errorMessage =
                'No standings data available for Week $_selectedWeek';
          });
        }
      } else {
        // Load seasonal data from API
        await _loadSeasonalRankings();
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

  Future<void> _loadSeasonalRankings() async {
    try {
      print('🏆 Loading seasonal rankings from API...');

      // Call the API to get seasonal rankings
      final response = await _weeklyController.getSeasonalRankings();

      if (response.success && response.data != null) {
        final backendResponse = response.data;
        print('🔍 Debug - Full response data: $backendResponse');
        print('🔍 Debug - Response data type: ${backendResponse.runtimeType}');
        print('🔍 Debug - Backend response keys: ${backendResponse.keys}');

        // The backend response has nested structure: {success: true, data: {...}, message: "..."}
        final rankingsData = backendResponse['data'];
        print('🔍 Debug - RankingsData: $rankingsData');
        print('🔍 Debug - RankingsData keys: ${rankingsData?.keys}');
        print(
          '🔍 Debug - RankingsData contains rankings: ${rankingsData?.containsKey('rankings')}',
        );

        final rankings = rankingsData?['rankings'] as List<dynamic>? ?? [];
        print('🔍 Debug - Rankings array: $rankings');
        print('🔍 Debug - Rankings length: ${rankings.length}');
        print('🔍 Debug - Rankings type: ${rankings.runtimeType}');

        print('📊 Seasonal rankings loaded: ${rankings.length} participants');

        setState(() {
          _leaderboard = rankings
              .map(
                (ranking) => {
                  'rank': ranking['rank'],
                  'name': ranking['userDisplayName'] ?? 'Unknown User',
                  'team': ranking['teamName'] ?? 'Unknown Team',
                  'rating': ranking['totalSeasonPoints'] ?? 0,
                  'image': 'https://via.placeholder.com/40',
                  'userId': ranking['userId'],
                  'userDisplayName':
                      ranking['userDisplayName'] ?? 'Unknown User',
                  'gameweeksPlayed': ranking['gameweeksPlayed'] ?? 0,
                  'averagePoints': ranking['averagePoints'] ?? 0.0,
                },
              )
              .toList();
          _top20Leaderboard = _leaderboard.take(20).toList();
          _filteredLeaderboard = List.from(_top20Leaderboard);
          _errorMessage = '';
        });

        print('✅ Seasonal rankings processed: ${_leaderboard.length} teams');
      } else {
        print('❌ Failed to load seasonal rankings: ${response.message}');
        setState(() {
          _errorMessage =
              'Failed to load seasonal rankings: ${response.message}';
        });
        // Fallback to mock data
        _loadMockLeaderboard();
      }
    } catch (e) {
      print('❌ Error loading seasonal rankings: $e');
      setState(() {
        _errorMessage = 'Failed to load seasonal rankings: $e';
      });
      // Fallback to mock data
      _loadMockLeaderboard();
    }
  }

  void _loadMockLeaderboard() {
    // Check if current week has data
    if (_selectedViewType == 'weekly' && !_hasWeekData(_selectedWeek)) {
      setState(() {
        _leaderboard = [];
        _top20Leaderboard = [];
        _filteredLeaderboard = [];
        _isLoadingTableContent = false;
        _isLoading = false; // Clear initial loading state
      });
      return;
    }

    // Generate mock data based on view type and week
    List<Map<String, dynamic>> mockData;

    if (_selectedViewType == 'weekly') {
      mockData = _generateWeeklyMockData(_selectedWeek);
    } else {
      mockData = _generateSeasonalMockData();
    }

    setState(() {
      _leaderboard = mockData;

      // Find current user and move them to first position
      _leaderboard = _reorderLeaderboardWithCurrentUserFirst(_leaderboard);

      _top20Leaderboard = _leaderboard.take(20).toList();
      _filteredLeaderboard = List.from(_top20Leaderboard);
      _isLoadingTableContent = false;
      _isLoading = false; // Clear initial loading state

      // Debug: Check if current user is in the filtered leaderboard
      bool hasCurrentUser = _filteredLeaderboard.any(
        (player) => player['isCurrentUser'] == true,
      );
      print('🎯 Current user in filtered leaderboard: $hasCurrentUser');
      if (hasCurrentUser) {
        print(
          '🎯 Current user position: ${_filteredLeaderboard.first['name']}',
        );
      }
    });
  }

  List<Map<String, dynamic>> _generateSeasonalMockData() {
    // Mock data for seasonal view - 30 users for better testing
    return [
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
        "name": "ProManager",
        "team": "Fulham",
        "rating": 950,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 9,
        "name": "ElitePlayer",
        "team": "Huddersfield Town",
        "rating": 920,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 10,
        "name": "Alex Johnson",
        "team": "Manchester United",
        "rating": 900,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 11,
        "name": "Sarah Williams",
        "team": "Chelsea",
        "rating": 880,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 12,
        "name": "Michael Brown",
        "team": "Tottenham",
        "rating": 860,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 13,
        "name": "Emma Davis",
        "team": "Manchester City",
        "rating": 840,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 14,
        "name": "James Wilson",
        "team": "Leicester City",
        "rating": 820,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 15,
        "name": "Lisa Anderson",
        "team": "West Ham",
        "rating": 800,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 16,
        "name": "David Taylor",
        "team": "Newcastle",
        "rating": 780,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 17,
        "name": "Jennifer Martinez",
        "team": "Brighton",
        "rating": 760,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 18,
        "name": "Robert Garcia",
        "team": "Crystal Palace",
        "rating": 740,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 19,
        "name": "Maria Rodriguez",
        "team": "Everton",
        "rating": 720,
        "image": "https://via.placeholder.com/40",
      },
      {
        "rank": 20,
        "name": "Christopher Lee",
        "team": "Wolves",
        "rating": 700,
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
        "name": _currentUserName.isEmpty
            ? "Unable to fetch"
            : _currentUserName, // Current user at rank 25 (not in top 20)
        "team": "Fantasy Team",
        "rating": _currentUserScore,
        "image": "https://via.placeholder.com/40",
        "userId": _currentUserId.isEmpty ? "" : _currentUserId,
        "userDisplayName": _currentUserName.isEmpty
            ? "Unable to fetch"
            : _currentUserName,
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

      // Add current user at a specific rank (around rank 15-20)
      if (i == 15) {
        weeklyData.add({
          "rank": rank,
          "name": _currentUserName.isEmpty
              ? "Unable to fetch"
              : _currentUserName,
          "team": "Fantasy Team",
          "rating": _getUserRatingForCurrentContext(),
          "image": "https://via.placeholder.com/40",
          "userId": _currentUserId.isEmpty ? "" : _currentUserId,
          "userDisplayName": _currentUserName.isEmpty
              ? "Unable to fetch"
              : _currentUserName,
        });
      } else {
        weeklyData.add({
          "rank": rank,
          "name": baseNames[nameIndex],
          "team": baseTeams[teamIndex],
          "rating": rating,
          "image": "https://via.placeholder.com/40",
        });
      }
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
        // No matches found in leaderboard
        if (_selectedViewType == 'weekly') {
          // For weekly view, show "User not found" message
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
        } else {
          // For seasonal view, check if searching for current user
          if (query.toLowerCase() == _currentUserName.toLowerCase() ||
              (_currentUserId.isNotEmpty &&
                  query.toLowerCase() == _currentUserId.toLowerCase())) {
            // Seasonal view - show current user data
            int userRank = _getUserRankForCurrentContext();
            int userRating = _getUserRatingForCurrentContext();

            _currentUserDetails = {
              "rank": userRank,
              "name": _currentUserName.isEmpty
                  ? "Unable to fetch"
                  : _currentUserName,
              "team": "Fantasy Team",
              "rating": userRating,
              "image": "https://via.placeholder.com/40",
            };

            _showUserDetails = true;
            _filteredLeaderboard = [_currentUserDetails!, ..._top20Leaderboard];
          } else {
            // User not found in seasonal view either
            _currentUserDetails = {
              "rank": 0,
              "name": "User not found",
              "team": "Not in rankings",
              "rating": 0,
              "image": "https://via.placeholder.com/40",
              "noData": true,
              "notFound": true,
            };
            _showUserDetails = true;
            _filteredLeaderboard = [_currentUserDetails!, ..._top20Leaderboard];
          }
        }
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

  void _scrollToMyPosition() async {
    debugPrint('Scrolling to position for user: $_currentUserName');
    debugPrint('Current user ID: $_currentUserId');
  }

  // Helper method to reorder leaderboard with current user first
  List<Map<String, dynamic>> _reorderLeaderboardWithCurrentUserFirst(
      List<Map<String, dynamic>> leaderboard,
    ) {
      print(
        '🔍 Reordering leaderboard for user: $_currentUserName (ID: $_currentUserId)',
      );
      print('🔍 Leaderboard length: ${leaderboard.length}');

      // Try to get current user info if not already loaded
      if (_currentUserId.isEmpty) {
        debugPrint('User ID is empty, trying to get current user info...');
        _getCurrentUserInfo();

        // Check again after trying to load user info
        if (_currentUserId.isEmpty) {
          debugPrint(
            'Still no user ID after trying to load, checking auth service...',
          );
          final user = _authService.user.value;
          if (user == null) {
            debugPrint(
              'AuthService user is null, checking Firebase Auth directly...',
            );
            final firebaseUser = FirebaseAuth.instance.currentUser;
            if (firebaseUser == null) {
              Get.snackbar('Error', 'Please log in to view your position');
              return leaderboard;
            } else {
              debugPrint('Found user in Firebase Auth: ${firebaseUser.uid}');
              setState(() {
                _currentUserId = firebaseUser.uid;
                _currentUserName =
                    firebaseUser.displayName ?? firebaseUser.email ?? 'User';
              });
            }
          } else {
            debugPrint('Found user in auth service: ${user.uid}');
            setState(() {
              _currentUserId = user.uid;
              _currentUserName = user.displayName ?? user.email ?? 'User';
            });
          }
        }
        print('⚠️ No current user ID, returning original leaderboard');
        return leaderboard; // Return original if no current user
      }

      // Find current user in leaderboard - check multiple fields for backend compatibility
      int currentUserIndex = leaderboard.indexWhere(
        (player) =>
            player['userId'] == _currentUserId ||
            player['name'] == _currentUserName ||
            player['userDisplayName'] == _currentUserName ||
            player['userDisplayName'] == _currentUserId,
      );

      debugPrint('User index in top 20: $currentUserIndex');
      debugPrint('Top 20 leaderboard length: ${_top20Leaderboard.length}');
      debugPrint('Full leaderboard length: ${_leaderboard.length}');

      if (currentUserIndex == -1) {
        // Current user not found in leaderboard
        if (_selectedViewType == 'weekly') {
          // For weekly view, don't create fake entries - user is not ranked
          print(
            '📝 User not found in weekly rankings - not creating fake entry',
          );
          return leaderboard; // Return original leaderboard without fake user
        } else {
          // For seasonal view, create a default entry (mock data)
          print('📝 Creating default entry for seasonal view');
          Map<String, dynamic> currentUserEntry = {
            'rank': _getUserRankForCurrentContext(),
            'name': _currentUserName.isEmpty
                ? "Unable to fetch"
                : _currentUserName,
            'team': 'Fantasy Team',
            'rating': _getUserRatingForCurrentContext(),
            'image': 'https://via.placeholder.com/40',
            'userId': _currentUserId.isEmpty ? "" : _currentUserId,
            'userDisplayName': _currentUserName.isEmpty
                ? "Unable to fetch"
                : _currentUserName,
            'captainPoints': 0,
            'benchPoints': 0,
            'isCurrentUser': true, // Flag to identify current user
          };

          // Add current user at the beginning
          List<Map<String, dynamic>> result = [
            currentUserEntry,
            ...leaderboard,
          ];
          print(
            '✅ Added current user to beginning, new length: ${result.length}',
          );
          return result;
        }
      } else {
        // Current user found, move them to first position
        print(
          '🔄 Moving current user from position $currentUserIndex to first',
        );
        List<Map<String, dynamic>> reorderedList = List.from(leaderboard);
        Map<String, dynamic> currentUser = reorderedList.removeAt(
          currentUserIndex,
        );
        currentUser['isCurrentUser'] = true; // Flag to identify current user
        reorderedList.insert(0, currentUser);
        print('✅ Moved current user to first position');
        return reorderedList;
      }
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

  @override
  Widget build(BuildContext context) {
      if (_isLoading) {
        return const Center(child: CircularProgressIndicator());
      }

      return Stack(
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
                // View Type Tab Bar
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Colors.white, Colors.grey[50]!],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.primaryColor.withOpacity(0.15),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          blurRadius: 8,
                          spreadRadius: 1,
                          offset: Offset(0, 3),
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Seasonal Tab
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              setState(() {
                                _selectedViewType = 'seasonal';
                                _showUserDetails = false;
                                _currentUserDetails = null;
                                _searchController.clear();
                              });
                              // Refresh user info for seasonal view
                              await _getCurrentUserInfo();
                              _loadLeaderboard();
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                gradient: _selectedViewType == 'seasonal'
                                    ? LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppTheme.primaryColor,
                                          AppTheme.primaryColor.withOpacity(
                                            0.8,
                                          ),
                                        ],
                                      )
                                    : null,
                                color: _selectedViewType == 'seasonal'
                                    ? null
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: _selectedViewType == 'seasonal'
                                    ? [
                                        BoxShadow(
                                          color: AppTheme.primaryColor
                                              .withOpacity(0.3),
                                          blurRadius: 6,
                                          spreadRadius: 1,
                                          offset: Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    color: _selectedViewType == 'seasonal'
                                        ? Colors.white
                                        : AppTheme.primaryColor.withOpacity(
                                            0.7,
                                          ),
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Seasonal',
                                    style: GoogleFonts.poppins(
                                      color: _selectedViewType == 'seasonal'
                                          ? Colors.white
                                          : AppTheme.primaryColor.withOpacity(
                                              0.8,
                                            ),
                                      fontWeight:
                                          _selectedViewType == 'seasonal'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Weekly Tab
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              setState(() {
                                _selectedViewType = 'weekly';
                                _showUserDetails = false;
                                _currentUserDetails = null;
                                _searchController.clear();
                              });
                              // Refresh user info for weekly view
                              await _getCurrentUserInfo();
                              _loadLeaderboard();
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                gradient: _selectedViewType == 'weekly'
                                    ? LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppTheme.primaryColor,
                                          AppTheme.primaryColor.withOpacity(
                                            0.8,
                                          ),
                                        ],
                                      )
                                    : null,
                                color: _selectedViewType == 'weekly'
                                    ? null
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: _selectedViewType == 'weekly'
                                    ? [
                                        BoxShadow(
                                          color: AppTheme.primaryColor
                                              .withOpacity(0.3),
                                          blurRadius: 6,
                                          spreadRadius: 1,
                                          offset: Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.date_range,
                                    color: _selectedViewType == 'weekly'
                                        ? Colors.white
                                        : AppTheme.primaryColor.withOpacity(
                                            0.7,
                                          ),
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Weekly',
                                    style: GoogleFonts.poppins(
                                      color: _selectedViewType == 'weekly'
                                          ? Colors.white
                                          : AppTheme.primaryColor.withOpacity(
                                              0.8,
                                            ),
                                      fontWeight: _selectedViewType == 'weekly'
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      fontSize: 15,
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
                ),

                // Week Pagination (only show for weekly view) - Simple Prev/Next design
                if (_selectedViewType == 'weekly')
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Previous button
                        InkWell(
                          onTap: _selectedWeek > 1
                              ? () {
                                  setState(() {
                                    _selectedWeek = _selectedWeek - 1;
                                    _showUserDetails = false;
                                    _currentUserDetails = null;
                                    _searchController.clear();
                                  });
                                  _loadLeaderboard();
                                }
                              : null,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedWeek > 1
                                  ? Colors.white
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _selectedWeek > 1
                                    ? AppTheme.primaryColor.withOpacity(0.3)
                                    : Colors.grey[300]!,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chevron_left,
                                  color: _selectedWeek > 1
                                      ? AppTheme.primaryColor
                                      : Colors.grey[400],
                                  size: 18,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Prev',
                                  style: GoogleFonts.poppins(
                                    color: _selectedWeek > 1
                                        ? AppTheme.primaryColor
                                        : Colors.grey[400],
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Current week display
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Gameweek $_selectedWeek',
                            style: GoogleFonts.poppins(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),

                        // Next button
                        InkWell(
                          onTap: _selectedWeek < _availableWeeks.length
                              ? () {
                                  setState(() {
                                    _selectedWeek = _selectedWeek + 1;
                                    _showUserDetails = false;
                                    _currentUserDetails = null;
                                    _searchController.clear();
                                  });
                                  _loadLeaderboard();
                                }
                              : null,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedWeek < _availableWeeks.length
                                  ? Colors.white
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _selectedWeek < _availableWeeks.length
                                    ? AppTheme.primaryColor.withOpacity(0.3)
                                    : Colors.grey[300]!,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Next',
                                  style: GoogleFonts.poppins(
                                    color:
                                        _selectedWeek < _availableWeeks.length
                                        ? AppTheme.primaryColor
                                        : Colors.grey[400],
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right,
                                  color: _selectedWeek < _availableWeeks.length
                                      ? AppTheme.primaryColor
                                      : Colors.grey[400],
                                  size: 18,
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

                            child: Row(
                              children: [
                                _buildHeaderCell("Rank", 40),
                                SizedBox(width: 8),
                                _buildHeaderCell("Pic", 50),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _selectedViewType == 'seasonal'
                                        ? "User Info"
                                        : "User Info",
                                    style: GoogleFonts.poppins(
                                      color: AppTheme.primaryColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                _buildHeaderCell(
                                  _selectedViewType == 'seasonal'
                                      ? "Total"
                                      : "Points",
                                  50,
                                ),
                                if (_selectedViewType == 'seasonal') ...[
                                  SizedBox(width: 8),
                                  _buildHeaderCell("Avg", 40),
                                ],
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
                                              _selectedViewType == 'weekly'
                                                  ? "Loading Week $_selectedWeek data..."
                                                  : "Loading seasonal data...",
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
                                          _selectedViewType == 'weekly'
                                              ? Icons.calendar_today
                                              : Icons.people,
                                          color: Colors.grey[400],
                                          size: 48,
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          _selectedViewType == 'weekly'
                                              ? "No ranking on Week $_selectedWeek"
                                              : "No Users found",
                                          style: GoogleFonts.poppins(
                                            color: Colors.grey[400],
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        if (_selectedViewType == 'weekly')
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
                                      final isCurrentUser =
                                          player["isCurrentUser"] == true;

                                      return Stack(
                                        children: [
                                          Container(
                                            decoration: BoxDecoration(
                                              gradient: isCurrentUser
                                                  ? LinearGradient(
                                                      begin:
                                                          Alignment.centerLeft,
                                                      end:
                                                          Alignment.centerRight,
                                                      colors: [
                                                        Colors.green
                                                            .withOpacity(0.2),
                                                        Colors.green
                                                            .withOpacity(0.1),
                                                      ],
                                                    )
                                                  : null,
                                              color: isCurrentUser
                                                  ? null
                                                  : isNotFoundUser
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
                                              border: isCurrentUser
                                                  ? Border(
                                                      left: BorderSide(
                                                        color: Colors.green,
                                                        width: 4,
                                                      ),
                                                    )
                                                  : null,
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
                                                                : isCurrentUser
                                                                ? Colors
                                                                      .green[700]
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
                                                        isCurrentUser
                                                        ? Colors.green
                                                              .withOpacity(0.2)
                                                        : isNotFoundUser
                                                        ? Colors.red[100]
                                                        : isSearchedUser
                                                        ? Colors.green[100]
                                                        : Colors.grey[300],
                                                    child: Icon(
                                                      isNotFoundUser
                                                          ? Icons.person_off
                                                          : Icons.person,
                                                      color: isCurrentUser
                                                          ? Colors.green[700]
                                                          : isNotFoundUser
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
                                                              : isCurrentUser
                                                              ? Colors
                                                                    .green[700]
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
                                                              : isCurrentUser
                                                              ? Colors
                                                                    .green[600]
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
                  child: KeyboardDismissOnTap(
                    child: SearchModalWidget(
                      selectedViewType: _selectedViewType,
                      selectedWeek: _selectedWeek,
                      availableWeeks: _availableWeeks,
                      leaderboard: _leaderboard,
                      onClose: _hideSearchModal,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

  // Helper method to check if week has data
  bool _hasWeekData(int week) {
      // For demo purposes, weeks 1-6 have data, weeks 7+ show "no data available"
      return week <= 6;
    }

  // Get user's rank based on current context (seasonal or weekly)
  int _getUserRankForCurrentContext() {
      if (_selectedViewType == 'seasonal') {
        // Seasonal ranking - user is at rank 25
        return 25;
      } else {
        // Weekly ranking - different rank for each week
        switch (_selectedWeek) {
          case 1:
            return 15; // Week 1: rank 15
          case 2:
            return 22; // Week 2: rank 22
          case 3:
            return 18; // Week 3: rank 18
          case 4:
            return 28; // Week 4: rank 28
          case 5:
            return 12; // Week 5: rank 12
          case 6:
            return 35; // Week 6: rank 35
          default:
            return 25; // Default rank
        }
      }
    }

  // Get user's rating based on current context (seasonal or weekly)
  int _getUserRatingForCurrentContext() {
      if (_selectedViewType == 'seasonal') {
        // Seasonal rating - base rating
        return _currentUserScore;
      } else {
        // Weekly rating - different rating for each week
        switch (_selectedWeek) {
          case 1:
            return 1050; // Week 1: 1050 points
          case 2:
            return 980; // Week 2: 980 points
          case 3:
            return 1120; // Week 3: 1120 points
          case 4:
            return 950; // Week 4: 950 points
          case 5:
            return 1180; // Week 5: 1180 points
          case 6:
            return 920; // Week 6: 920 points
          default:
            return _currentUserScore; // Default rating
        }
      }
    }

  // Build compact week pagination buttons
  List<Widget> _buildWeekPaginationButtons() {
      List<Widget> buttons = [];

      // Show first few weeks
      for (int week = 1; week <= 3; week++) {
        buttons.add(_buildWeekButton(week));
      }

      // If selected week is between 4 and last-1, show it
      if (_selectedWeek > 3 && _selectedWeek < _availableWeeks.length) {
        // Add ellipsis before selected week
        buttons.add(
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Center(
              child: Text(
                "...",
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );

        // Show selected week
        buttons.add(_buildWeekButton(_selectedWeek));

        // Add ellipsis after selected week if not the last week
        if (_selectedWeek < _availableWeeks.length - 1) {
          buttons.add(
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Center(
                child: Text(
                  "...",
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        }
      } else if (_availableWeeks.length > 3) {
        // Add ellipsis if there are more weeks and selected week is not in middle
        buttons.add(
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Center(
              child: Text(
                "...",
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );
      }

      // Show last week
      if (_availableWeeks.length > 3) {
        buttons.add(_buildWeekButton(_availableWeeks.length));
      }

      return buttons;
    }

  Widget _buildWeekButton(int week) {
      final isSelected = week == _selectedWeek;
      final isCurrentGameweek =
          week == _availableWeeks.last; // Latest available week is "current"

      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 2),
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedWeek = week;
              _showUserDetails = false;
              _currentUserDetails = null;
              _searchController.clear();
            });
            _loadLeaderboard();
          },
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.primaryColor : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isSelected
                    ? AppTheme.primaryColor
                    : isCurrentGameweek
                    ? Colors.green.withOpacity(0.6)
                    : AppTheme.primaryColor.withOpacity(0.3),
                width: isCurrentGameweek ? 2.0 : 1.5,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppTheme.primaryColor.withOpacity(0.3),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : isCurrentGameweek
                  ? [
                      BoxShadow(
                        color: Colors.green.withOpacity(0.2),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 2,
                        offset: Offset(0, 1),
                      ),
                    ],
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    week.toString(),
                    style: GoogleFonts.poppins(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                  if (isCurrentGameweek && !isSelected)
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
}
