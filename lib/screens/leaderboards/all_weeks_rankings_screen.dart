import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../theme/theme.dart';
import '../../widgets/main_app_bar.dart';
import '../../utils/responsive.dart';
import '../../controllers/firebase_fantasy_rankings_controller.dart';
import '../../services/auth_service.dart';
import '../../widgets/search_modal_widget.dart';

class AllWeeksRankingsScreen extends StatefulWidget {
  const AllWeeksRankingsScreen({Key? key}) : super(key: key);

  @override
  State<AllWeeksRankingsScreen> createState() => _AllWeeksRankingsScreenState();
}

class _AllWeeksRankingsScreenState extends State<AllWeeksRankingsScreen> {
  final ScrollController _scrollController = ScrollController();
  late final FirebaseFantasyRankingsController _rankingsController;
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
  int _selectedWeek = 1; // Default to first week
  List<int> _availableWeeks = []; // Will be populated from API
  bool _isLoadingTableContent = false;

  // Search modal state
  bool _showSearchModal = false;

  @override
  void initState() {
    super.initState();

    // Initialize controller with error handling
    try {
      _rankingsController = Get.find<FirebaseFantasyRankingsController>();
      print(
        '[SUCCESS] AllWeeksRankingsScreen: FirebaseFantasyRankingsController found',
      );
    } catch (e) {
      print(
        '[ERROR] AllWeeksRankingsScreen: Failed to find FirebaseFantasyRankingsController: $e',
      );
      // Try to put it if it doesn't exist
      try {
        _rankingsController = Get.put(
          FirebaseFantasyRankingsController(),
          permanent: true,
        );
        print(
          '[SUCCESS] AllWeeksRankingsScreen: FirebaseFantasyRankingsController created',
        );
      } catch (putError) {
        print(
          '[ERROR] AllWeeksRankingsScreen: Failed to create FirebaseFantasyRankingsController: $putError',
        );
        rethrow;
      }
    }

    _getCurrentUserInfo();

    // Load leaderboard after the current build cycle is complete
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _loadLeaderboard();
      } catch (e) {
        print('[ERROR] AllWeeksRankingsScreen: Error in _loadLeaderboard: $e');
      }
    });

    // Load available weeks in background
    _loadAvailableWeeks();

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

  Future<void> _loadAvailableWeeks() async {
    // Load all available weeks using unified rankings
    print(
      '[INFO] AllWeeksRankingsScreen: Loading all available weeks using unified rankings',
    );

    // Use the available gameweeks from the unified rankings controller
    final availableWeeks = _rankingsController.availableGameweeks;
    print(
      '[INFO] AllWeeksRankingsScreen: Available weeks from unified rankings: $availableWeeks',
    );

    if (availableWeeks.isNotEmpty) {
      setState(() {
        _availableWeeks = availableWeeks.toList();

        // Set selected week to latest available week
        if (_availableWeeks.isNotEmpty) {
          _selectedWeek = _availableWeeks.last; // Use latest available week
          print(
            '[INFO] Set selected week to latest available week: $_selectedWeek',
          );
        }

        print('[INFO] Available weeks: $_availableWeeks');
        print('[INFO] Selected week: $_selectedWeek');
      });
    } else {
      setState(() {
        _availableWeeks = []; // Empty array if no data
        _selectedWeek = 1; // Default to first week
        print(
          '[WARNING] No weeks with standings data found, using empty weeks array',
        );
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

      // Load weekly data for selected week using unified gameweek rankings
      print(
        '[INFO] AllWeeksRankingsScreen: Loading weekly data for week $_selectedWeek using unified rankings',
      );

      // Use the FirebaseFantasyRankingsController to get weekly rankings
      final weeklyRankings = _rankingsController.weeklyRankings;
      print(
        '[INFO] AllWeeksRankingsScreen: Unified weekly rankings count: ${weeklyRankings.length}',
      );

      if (weeklyRankings.isNotEmpty) {
        print(
          '[SUCCESS] Unified weekly standings loaded: ${weeklyRankings.length} users',
        );

        setState(() {
          _leaderboard = weeklyRankings
              .map(
                (ranking) => {
                  'rank': ranking.rank,
                  'name': ranking.userDisplayName,
                  'team': ranking.teamName,
                  'rating': ranking.gameweekPoints,
                  'image': 'https://via.placeholder.com/40',
                  'userId': ranking.userId,
                  'userDisplayName': ranking.userDisplayName,
                  'captainPoints': 0, // Not available in unified system yet
                  'benchPoints': 0, // Not available in unified system yet
                },
              )
              .toList();

          // Show only top 20 users in their natural order (no current user filtering)
          _top20Leaderboard = _leaderboard.take(20).toList();
          _filteredLeaderboard = List.from(_top20Leaderboard);
        });

        print('[INFO] Processed leaderboard: ${_leaderboard.length} teams');
        print('[INFO] Top 20 leaderboard: ${_top20Leaderboard.length} teams');
      } else {
        print(
          '[WARNING] No weekly standings data available for week $_selectedWeek',
        );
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
    } finally {
      setState(() {
        _isLoadingTableContent = false;
        _isLoading = false;
      });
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
    return Builder(
      builder: (context) => SizedBox(
        width: width,
        child: Text(
          text,
          style: GoogleFonts.poppins(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : AppTheme.primaryColor,
            fontWeight: FontWeight.w600,
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
          ),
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

  /// Get color based on percentile ranking (top 25% green, middle 75% blue, bottom 10% red)
  Color _getPercentileColor(int index, int totalLength) {
    if (totalLength == 0) return Colors.blue;

    final topCount = (totalLength * 0.25).ceil();
    final bottomCount = (totalLength * 0.10).ceil();

    if (index < topCount) return Colors.green;
    if (index >= totalLength - bottomCount) return Colors.red;
    return Colors.blue;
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: const MainAppBar(
          title: 'All Weeks Rankings',
          showSearch: false,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: MainAppBar(
        title: 'All Weeks Rankings',
        showSearch: false,
        actions: [
          IconButton(
            onPressed: showSearchModal,
            icon: const Icon(Icons.search),
            tooltip: 'Search Rankings',
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Week Selection Dropdown
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: Responsive.maxContentWidth(context),
                  ),
                  child: Container(
                    margin: EdgeInsets.only(
                      left: Responsive.responsiveSpacing(context) * 1.5,
                      right: Responsive.responsiveSpacing(context) * 1.5,
                      top: Responsive.responsiveSpacing(context) * 0.5,
                      bottom: 2.0,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.responsiveHorizontalPadding(
                        context,
                      ).left,
                      vertical: Responsive.responsiveSpacing(context) * 0.8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.primaryColor.withOpacity(0.2),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).colorScheme.shadow.withOpacity(0.05),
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
                          size: Responsive.responsiveIconSize(context),
                        ),
                        SizedBox(
                          width: Responsive.responsiveSpacing(context) * 1.5,
                        ),
                        Builder(
                          builder: (context) => Text(
                            'Select Week:',
                            style: GoogleFonts.poppins(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w600,
                              fontSize: Responsive.responsiveFontSize(
                                context,
                                mobile: 16,
                                tablet: 17,
                                desktop: 18,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: Responsive.responsiveSpacing(context) * 1.5,
                        ),
                        Expanded(
                          child: DropdownButton<int>(
                            value: _selectedWeek,
                            isExpanded: true,
                            underline: Container(),
                            items: _availableWeeks.map((int week) {
                              return DropdownMenuItem<int>(
                                value: week,
                                child: Builder(
                                  builder: (context) => Text(
                                    'Week $week',
                                    style: GoogleFonts.poppins(
                                      fontSize: Responsive.responsiveFontSize(
                                        context,
                                        mobile: 16,
                                        tablet: 17,
                                        desktop: 18,
                                      ),
                                      fontWeight: FontWeight.w500,
                                    ),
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
                                // Load leaderboard after setState completes
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  _loadLeaderboard();
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Table Container with Rounded Corners
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: Responsive.maxContentWidth(context),
                    ),
                    child: Container(
                      margin: EdgeInsets.only(
                        left: Responsive.responsiveSpacing(context) * 1.5,
                        right: Responsive.responsiveSpacing(context) * 1.5,
                        top: 2.0,
                        bottom: Responsive.responsiveSpacing(context),
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Theme.of(
                              context,
                            ).colorScheme.shadow.withOpacity(0.05),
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
                                horizontal:
                                    Responsive.responsiveHorizontalPadding(
                                      context,
                                    ).left,
                                vertical: 8.0,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? AppTheme.primaryColor.withOpacity(0.2)
                                    : AppTheme.primaryColor.withOpacity(0.1),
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
                                    padding: EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      'Week $_selectedWeek Rankings',
                                      style: GoogleFonts.poppins(
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: Responsive.responsiveFontSize(
                                          context,
                                          mobile: 16,
                                          tablet: 18,
                                          desktop: 20,
                                        ),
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
                                            color:
                                                Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? Colors.white
                                                : AppTheme.primaryColor,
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
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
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
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            size: 48,
                                          ),
                                          SizedBox(height: 16),
                                          Text(
                                            _errorMessage,
                                            style: GoogleFonts.poppins(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          SizedBox(height: 16),
                                          ElevatedButton(
                                            onPressed: () {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                    _loadLeaderboard();
                                                  });
                                            },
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
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            size: 48,
                                          ),
                                          SizedBox(height: 16),
                                          Text(
                                            "No ranking on Week $_selectedWeek",
                                            style: GoogleFonts.poppins(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsets.only(top: 8),
                                            child: Text(
                                              "This week's rankings are not available yet",
                                              style: GoogleFonts.poppins(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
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
                                                    ? Colors.red.withOpacity(
                                                        0.1,
                                                      )
                                                    : isHighlighted ||
                                                          isSearchedUser
                                                    ? Colors.green.withOpacity(
                                                        0.2,
                                                      )
                                                    : index % 2 == 0
                                                    ? Theme.of(
                                                        context,
                                                      ).colorScheme.surface
                                                    : Theme.of(
                                                            context,
                                                          ).brightness ==
                                                          Brightness.dark
                                                    ? AppTheme.primaryColor
                                                          .withOpacity(0.05)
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
                                                                  : Theme.of(
                                                                          context,
                                                                        ).brightness ==
                                                                        Brightness
                                                                            .dark
                                                                  ? Colors.white
                                                                  : AppTheme
                                                                        .primaryColor,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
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
                                                          : Theme.of(
                                                                  context,
                                                                ).brightness ==
                                                                Brightness.dark
                                                          ? Colors.grey[700]
                                                          : Colors.grey[300],
                                                      child: Icon(
                                                        isNotFoundUser
                                                            ? Icons.person_off
                                                            : Icons.person,
                                                        color: isNotFoundUser
                                                            ? Colors.red[700]
                                                            : isSearchedUser
                                                            ? Colors.green[700]
                                                            : Theme.of(
                                                                    context,
                                                                  ).brightness ==
                                                                  Brightness
                                                                      .dark
                                                            ? Colors.grey[400]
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
                                                                ? Colors
                                                                      .grey[600]
                                                                : isNotFoundUser
                                                                ? Colors
                                                                      .red[700]
                                                                : isHighlighted ||
                                                                      isSearchedUser
                                                                ? Colors
                                                                      .green[800]
                                                                : Theme.of(
                                                                        context,
                                                                      )
                                                                      .colorScheme
                                                                      .onSurface,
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
                                                                ? Colors
                                                                      .grey[500]
                                                                : isNotFoundUser
                                                                ? Colors
                                                                      .red[600]
                                                                : isHighlighted ||
                                                                      isSearchedUser
                                                                ? Colors
                                                                      .green[700]
                                                                : Theme.of(
                                                                        context,
                                                                      )
                                                                      .colorScheme
                                                                      .onSurfaceVariant,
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
                                                            : _getPercentileColor(
                                                                index,
                                                                _filteredLeaderboard
                                                                    .length,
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
                                                                ? Colors
                                                                      .grey[600]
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
                                                      _currentUserDetails =
                                                          null;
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
                                                      color: Theme.of(
                                                        context,
                                                      ).colorScheme.onPrimary,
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
                ),
              ),
            ],
          ),

          // Search Modal Overlay
          if (_showSearchModal)
            Positioned.fill(
              child: Container(
                color: Theme.of(context).colorScheme.shadow.withOpacity(0.5),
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
