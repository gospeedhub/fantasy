import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../controllers/weekly_performance_controller.dart';
import '../../services/auth_service.dart';
import '../../widgets/search_modal_widget.dart';
import '../../widgets/fantasy_rankings_table.dart';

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
  final AuthService _authService = Get.find<AuthService>();

  List<Map<String, dynamic>> _leaderboard = [];
  List<Map<String, dynamic>> _filteredLeaderboard = [];
  List<Map<String, dynamic>> _top20Leaderboard = [];
  bool _isLoading = true;
  String _errorMessage = '';
  TextEditingController _searchController = TextEditingController();

  // Current user info
  String _currentUserId = '';
  String _currentUserName = 'User';
  Map<String, dynamic>? _currentUserDetails;
  bool _showUserDetails = false;
  int _currentUserScore = 0;

  // View type and week selection
  String _selectedViewType = 'seasonal'; // 'seasonal' or 'weekly'

  int _selectedWeek = 1; // Will be set dynamically from API
  List<int> _availableWeeks = []; // Will be populated from API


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
      debugPrint('[SUCCESS] FantasyLeagueRankingsTab: WeeklyPerformanceController found');
    } catch (e) {
      debugPrint(
        '[ERROR] FantasyLeagueRankingsTab: Failed to find WeeklyPerformanceController: $e',
      );
      // Try to put it if it doesn't exist
      try {
        _weeklyController = Get.put(WeeklyPerformanceController());
        debugPrint('[SUCCESS] FantasyLeagueRankingsTab: WeeklyPerformanceController created');
      } catch (putError) {
        debugPrint(
          '[ERROR] FantasyLeagueRankingsTab: Failed to create WeeklyPerformanceController: $putError',
        );
        rethrow;
      }
    }

    _getCurrentUserInfo();
    _loadAvailableWeeks();

    // Load leaderboard with error handling
    try {
      _loadLeaderboard();
    } catch (e) {
      debugPrint('[ERROR] FantasyLeagueRankingsTab: Error in _loadLeaderboard: $e');
    }

    _searchController.addListener(_filterLeaderboard);

    // Listen to auth service user changes
    _authService.user.listen((user) {
      if (user != null) {
        debugPrint('Found user in auth service: ${user.uid}');
        setState(() {
          _currentUserId = user.uid;
          _currentUserName = user.displayName ?? user.email ?? 'User';
        });
      } else {
        // Check Firebase Auth directly
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          debugPrint('Found user in Firebase Auth: ${firebaseUser.uid}');
          setState(() {
            _currentUserId = firebaseUser.uid;
            _currentUserName =
                firebaseUser.displayName ?? firebaseUser.email ?? 'User';
          });
        }
      }
    });
  }

  Future<void> _loadAvailableWeeks() async {

    // Update available weeks from controller (only weeks with standings)
    debugPrint(
      '🎯 FantasyLeagueRankingsTab: Loading available weeks with standings',
    );
    try {

    await _weeklyController.loadAvailableGameweeks();
      setState(() {
        _availableWeeks = _weeklyController.availableGameweeks.toList();

        if (_availableWeeks.isNotEmpty) {
          _selectedWeek = _availableWeeks.last; // Use the latest available week
          debugPrint(
            '[STATUS] Set selected week to latest available gameweek: $_selectedWeek',
          );
        }

        debugPrint('[STATUS] Available weeks with standings: $_availableWeeks');

        debugPrint(
          '[STATUS] Current gameweek: ${_weeklyController.currentGameweek.value}',
        );

      });
    } catch (e) {
      debugPrint('[ERROR] Error loading available weeks: $e');
      setState(() {

        _availableWeeks = [];
        _selectedWeek = 1; // Default to first week if no API data
        print('⚠️ No weeks with standings data found, using default week 1');

      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentUserInfo() async {
    try {
      debugPrint('Getting current user info...');
      final user = _authService.user.value;
      if (user != null) {
        debugPrint('Found user in auth service: ${user.uid}');
        setState(() {
          _currentUserId = user.uid;
          _currentUserName = user.displayName ?? user.email ?? 'User';
        });
      } else {
        // Check Firebase Auth directly
        final firebaseUser = FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          debugPrint('Found user in Firebase Auth: ${firebaseUser.uid}');
          setState(() {
            _currentUserId = firebaseUser.uid;
            _currentUserName =
                firebaseUser.displayName ?? firebaseUser.email ?? 'User';
          });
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
      });

      if (_selectedViewType == 'weekly') {
        // Load weekly data from controller
        try {
          await _weeklyController.loadWeeklyStandings(_selectedWeek);
          debugPrint(
            '[STATUS] Weekly standings loaded: ${_weeklyController.weeklyStandings.length} teams',
          );

          if (_weeklyController.weeklyStandings.isNotEmpty) {
          setState(() {

              _leaderboard = _weeklyController.weeklyStandings.toList();
          

            // Show only top 20 users in their natural order (no current user filtering)

            _top20Leaderboard = _leaderboard.take(20).toList();
              _filteredLeaderboard = _reorderLeaderboardWithCurrentUserFirst(
                _top20Leaderboard,
              );
              _errorMessage = '';
          });
        } else {
          setState(() {
            _leaderboard = [];
            _top20Leaderboard = [];
            _filteredLeaderboard = [];
            _errorMessage =
                'No standings data available for Week $_selectedWeek';
          });
          }
        } catch (e) {
          debugPrint('[ERROR] Error loading weekly standings: $e');
          setState(() {
            _errorMessage = 'Failed to load weekly standings: $e';
          });
          return;
        }
      } else {
        // Load seasonal data from Firebase (via controller)
        try {
          await _weeklyController.loadSeasonalRankings();
          debugPrint(
            '[STATUS] Seasonal rankings loaded: ${_weeklyController.seasonalRankings.length} users',
          );

          if (_weeklyController.seasonalRankings.isNotEmpty) {
            setState(() {
              _leaderboard = _weeklyController.seasonalRankings.toList();
              _top20Leaderboard = _leaderboard.take(20).toList();
              _filteredLeaderboard = _reorderLeaderboardWithCurrentUserFirst(
                _top20Leaderboard,
              );
              _errorMessage = '';
            });
          } else {
            setState(() {
              _leaderboard = [];
              _top20Leaderboard = [];
              _filteredLeaderboard = [];
              _errorMessage = 'No seasonal rankings data available';
            });
          }
        } catch (e) {
          debugPrint('[ERROR] Error loading seasonal rankings: $e');
          setState(() {
            _errorMessage = 'Failed to load seasonal rankings: $e';
          });
          return;
        }
      }
    } catch (e) {
      debugPrint('Error loading fantasy league leaderboard: $e');
      setState(() {
        _errorMessage = 'Failed to load leaderboard: $e';
      });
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
          // Show only top 20 users in their natural order (no current user filtering)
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
      }
    } catch (e) {
      print('❌ Error loading seasonal rankings: $e');
      setState(() {
        _errorMessage = 'Failed to load seasonal rankings: $e';
      });
      // Fallback to mock data

    }
  }

  void _filterLeaderboard() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredLeaderboard = List.from(_top20Leaderboard);
        _showUserDetails = false;
        _currentUserDetails = null;
      } else {
        _filteredLeaderboard = _top20Leaderboard.where((player) {
          final name = (player['name'] ?? '').toString().toLowerCase();
          final team = (player['team'] ?? '').toString().toLowerCase();
          return name.contains(query) || team.contains(query);
        }).toList();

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
      _currentUserDetails = null;
    });

    try {
      // Search in full leaderboard
      final searchResults = _leaderboard.where((player) {
        final name = (player['name'] ?? '').toString().toLowerCase();
        final team = (player['team'] ?? '').toString().toLowerCase();
        return name.contains(query) || team.contains(query);
      }).toList();

      if (searchResults.isNotEmpty) {
        setState(() {
          _currentUserDetails = searchResults.first;
          _filteredLeaderboard = [searchResults.first, ..._top20Leaderboard];
          _showUserDetails = true;
        });
      } else {
        // No matches found in leaderboard - show "User not found" message
        _currentUserDetails = {
          "rank": 0,
          "name": "User not found",
          "team": _selectedViewType == 'weekly'
              ? "Not ranked this week"
              : "Not in rankings",
          "rating": 0,
          "image": "https://via.placeholder.com/40",
          "noData": true,
          "notFound": true, // Flag to identify not found user
        };
        _showUserDetails = true;
        _filteredLeaderboard = [_currentUserDetails!, ..._top20Leaderboard];
      }
    } catch (e) {
      print('[ERROR] Error searching in full leaderboard: $e');
    } finally {
      setState(() {
        _isLoadingTableContent = false;
      });
    }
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
      if (_currentUserId.isEmpty) {
              return leaderboard;
    }

    // Find current user in leaderboard
    final currentUserIndex = leaderboard.indexWhere(
      (player) => player['userId'] == _currentUserId,
      );

      debugPrint('User index in top 20: $currentUserIndex');
      debugPrint('Top 20 leaderboard length: ${_top20Leaderboard.length}');
      debugPrint('Full leaderboard length: ${_leaderboard.length}');

      if (currentUserIndex == -1) {
        // Current user not found in leaderboard
        if (_selectedViewType == 'weekly') {
          // For weekly view, don't create fake entries - user is not ranked
        debugPrint(
            '📝 User not found in weekly rankings - not creating fake entry',
          );
          return leaderboard; // Return original leaderboard without fake user
        } else {
          // For seasonal view, create a default entry (mock data)
        debugPrint('📝 Creating default entry for seasonal view');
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
        debugPrint(
            '[SUCCESS] Added current user to beginning, new length: ${result.length}',
          );
          return result;
        }
      } else {
        // Current user found, move them to first position
      debugPrint(
          '[REFRESHING] Moving current user from position $currentUserIndex to first',
        );
        List<Map<String, dynamic>> reorderedList = List.from(leaderboard);
        Map<String, dynamic> currentUser = reorderedList.removeAt(
          currentUserIndex,
        );
        currentUser['isCurrentUser'] = true; // Flag to identify current user
        reorderedList.insert(0, currentUser);
      debugPrint('[SUCCESS] Moved current user to first position');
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
        // Main content with real-time table
        RealTimeFantasyRankingsTable(
          selectedViewType: _selectedViewType,
          selectedWeek: _selectedWeek,
          onViewTypeChanged: (viewType) async {
                              setState(() {
              _selectedViewType = viewType;
                                _showUserDetails = false;
                                _currentUserDetails = null;
                                _searchController.clear();
                              });
            // Refresh user info for the selected view
                              await _getCurrentUserInfo();
                              _loadLeaderboard();
                            },
          onWeekChanged: (week) async {
                              setState(() {
              _selectedWeek = week;
                                _showUserDetails = false;
                                _currentUserDetails = null;
                                _searchController.clear();
                              });
                              _loadLeaderboard();
                            },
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

}
