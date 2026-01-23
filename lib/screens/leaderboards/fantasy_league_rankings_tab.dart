import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/firebase_fantasy_rankings_controller.dart';
import '../../utils/responsive.dart';
import '../../widgets/search_modal_widget.dart';
import '../../widgets/fantasy_rankings_table.dart';

/// Helper widget that dismisses the keyboard when tapping outside of input fields.
///
/// This widget wraps its child with a GestureDetector that calls FocusScope.of(context).unfocus()
/// when tapped, providing a better user experience by allowing users to dismiss the keyboard
/// by tapping anywhere outside of text input fields.
class KeyboardDismissOnTap extends StatelessWidget {
  /// The child widget to wrap with keyboard dismissal functionality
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

/// A comprehensive fantasy league rankings display widget that shows both weekly and seasonal rankings.
///
/// This widget provides:
/// - Weekly and seasonal ranking views with toggle functionality
/// - Search functionality for finding specific users
/// - Filtering by week (for weekly view)
/// - Real-time data loading from the backend API
/// - Error handling and fallback to mock data
/// - User-specific highlighting and positioning
///
/// The widget integrates with WeeklyPerformanceController for data management and
/// AuthService for user authentication and profile information.
class FantasyLeagueRankingsTab extends StatefulWidget {
  /// Optional callback function that gets registered when search functionality is initialized.
  /// This allows parent widgets to trigger search operations programmatically.
  final Function(VoidCallback)? onSearchCallbackRegistered;

  const FantasyLeagueRankingsTab({Key? key, this.onSearchCallbackRegistered})
    : super(key: key);

  @override
  State<FantasyLeagueRankingsTab> createState() =>
      _FantasyLeagueRankingsTabState();
}

class _FantasyLeagueRankingsTabState extends State<FantasyLeagueRankingsTab> {
  final ScrollController _scrollController = ScrollController();
  late final FirebaseFantasyRankingsController _rankingsController;

  TextEditingController _searchController = TextEditingController();

  // View type and week selection
  String _selectedViewType = 'seasonal'; // Start with seasonal view as default

  int _selectedWeek = 1; // Will be set to current gameweek from controller
  List<int> _availableWeeks = [1, 2, 3, 4, 5, 6]; // Default fallback

  // Search modal state
  bool _showSearchModal = false;

  @override
  void initState() {
    super.initState();

    // Register the search callback with parent
    if (widget.onSearchCallbackRegistered != null) {
      widget.onSearchCallbackRegistered!(() => showSearchModal());
    }

    // Initialize Firebase rankings controller
    try {
      _rankingsController = Get.find<FirebaseFantasyRankingsController>();
      debugPrint(
        '[SUCCESS] FantasyLeagueRankingsTab: FirebaseFantasyRankingsController found',
      );
    } catch (e) {
      debugPrint(
        '[ERROR] FantasyLeagueRankingsTab: Failed to find FirebaseFantasyRankingsController: $e',
      );
      // Try to put it if it doesn't exist
      try {
        _rankingsController = Get.put(FirebaseFantasyRankingsController());
        debugPrint(
          '[SUCCESS] FantasyLeagueRankingsTab: FirebaseFantasyRankingsController created',
        );
      } catch (putError) {
        debugPrint(
          '[ERROR] FantasyLeagueRankingsTab: Failed to create FirebaseFantasyRankingsController: $putError',
        );
        rethrow;
      }
    }

    // Set selected week to current gameweek from controller
    _selectedWeek = _rankingsController.currentGameweek;
    debugPrint(
      '[INFO] FantasyLeagueRankingsTab: Initialized with current gameweek: $_selectedWeek',
    );

    // Force load current gameweek if it's still 1
    if (_selectedWeek == 1) {
      debugPrint(
        '[INFO] FantasyLeagueRankingsTab: Gameweek is 1, forcing reload...',
      );
      _rankingsController.loadCurrentGameweek();
    }

    // Load available weeks from Firebase data
    _loadAvailableWeeks();

    // PROACTIVE REFRESH: If controller is already initialized but data is empty,
    // it might be due to a previous network failure or timeout.
    // We trigger a refresh to ensure the user sees data when they navigate here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_rankingsController.isInitialized &&
          _rankingsController.weeklyRankings.isEmpty &&
          _rankingsController.seasonalRankings.isEmpty) {
        debugPrint(
          '[INFO] FantasyLeagueRankingsTab: Data is empty on navigation, triggering proactive refresh',
        );
        _rankingsController.refreshData();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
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

  /// Load available weeks from Firebase data
  Future<void> _loadAvailableWeeks() async {
    try {
      final availableWeeks = await _rankingsController.getAvailableGameweeks();
      if (availableWeeks.isNotEmpty) {
        setState(() {
          _availableWeeks = availableWeeks;
        });
        debugPrint(
          '[INFO] FantasyLeagueRankingsTab: Loaded available weeks: $_availableWeeks',
        );

        // Update selected week to the latest available if current week is not available
        if (!_availableWeeks.contains(_selectedWeek) &&
            _availableWeeks.isNotEmpty) {
          final latestWeek = _availableWeeks.last;
          setState(() {
            _selectedWeek = latestWeek;
          });
          debugPrint(
            '[INFO] FantasyLeagueRankingsTab: Updated selected week to latest available: $_selectedWeek',
          );
        }
      }
    } catch (e) {
      debugPrint(
        '[ERROR] FantasyLeagueRankingsTab: Failed to load available weeks: $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Update selected week to current gameweek when controller is initialized
      if (_rankingsController.isInitialized) {
        final controllerGameweek = _rankingsController.currentGameweek;
        // Only update if the controller gameweek is available in our available weeks
        if (_selectedWeek != controllerGameweek &&
            _availableWeeks.contains(controllerGameweek)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _selectedWeek = controllerGameweek;
                debugPrint(
                  '[UPDATE] FantasyLeagueRankingsTab: Updated selected week to current gameweek: $_selectedWeek (View: $_selectedViewType)',
                );
              });
            }
          });
        }
      }

      // Check for specific loading states
      if (_selectedViewType == 'seasonal' &&
          _rankingsController.isSeasonalLoading) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Loading seasonal rankings...',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        );
      }

      if (_selectedViewType == 'weekly' &&
          _rankingsController.isWeeklyLoading) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Loading weekly rankings...',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        );
      }

      // Get rankings data from controller
      final weeklyRankings = _rankingsController.weeklyRankings;
      final seasonalRankings = _rankingsController.seasonalRankings;

      // Check if data is empty
      if (_selectedViewType == 'weekly' && weeklyRankings.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.emoji_events,
                size: Responsive.isMobile(context)
                    ? 64
                    : Responsive.isTablet(context)
                    ? 72
                    : 80,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              SizedBox(height: Responsive.responsiveSpacing(context) * 2),
              Builder(
                builder: (context) => Text(
                  'No weekly rankings available',
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      if (_selectedViewType == 'seasonal' && seasonalRankings.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.emoji_events,
                size: Responsive.isMobile(context)
                    ? 64
                    : Responsive.isTablet(context)
                    ? 72
                    : 80,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              SizedBox(height: Responsive.responsiveSpacing(context) * 2),
              Builder(
                builder: (context) => Text(
                  'No seasonal rankings available',
                  style: TextStyle(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return Stack(
        children: [
          // Main content with real-time table
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: RefreshIndicator(
                onRefresh: () async {
                  debugPrint(
                    '[REFRESH] FantasyLeagueRankingsTab: Pull-to-refresh triggered',
                  );
                  await _rankingsController.refreshData();
                },
                child: SingleChildScrollView(
                  physics:
                      const AlwaysScrollableScrollPhysics(), // Important for RefreshIndicator
                  child: RealTimeFantasyRankingsTable(
                    selectedViewType: _selectedViewType,
                    selectedWeek: _selectedWeek,
                    leaderboardData:
                        null, // Let the table use controller's reactive data directly
                    onViewTypeChanged: (viewType) async {
                      setState(() {
                        _selectedViewType = viewType;
                        _searchController.clear();
                      });
                    },
                    onWeekChanged: (week) async {
                      setState(() {
                        _selectedWeek = week;
                        _searchController.clear();
                      });
                      // Update controller's current gameweek
                      _rankingsController.updateCurrentGameweek(week);
                    },
                  ),
                ),
              ),
            ),
          ),

          // Search Modal Overlay - Fixed for release builds
          if (_showSearchModal)
            Positioned.fill(
              child: Material(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                child: GestureDetector(
                  onTap: _hideSearchModal,
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.9,
                          minHeight: MediaQuery.of(context).size.height * 0.5,
                        ),
                        child: KeyboardDismissOnTap(
                          child: SearchModalWidget(
                            selectedViewType: _selectedViewType,
                            selectedWeek: _selectedWeek,
                            availableWeeks: _availableWeeks,
                            leaderboard: _selectedViewType == 'weekly'
                                ? weeklyRankings
                                      .map(
                                        (r) => {
                                          'userId': r.userId,
                                          'userDisplayName': r.userDisplayName,
                                          'teamName': r.teamName,
                                          'rank': r.rank,
                                          'totalPoints': r.totalPoints,
                                          'gameweekPoints': r.gameweekPoints,
                                        },
                                      )
                                      .toList()
                                : seasonalRankings
                                      .map(
                                        (r) => {
                                          'userId': r.userId,
                                          'userDisplayName': r.userDisplayName,
                                          'teamName': r.teamName,
                                          'rank': r.rank,
                                          'totalPoints': r.totalPoints,
                                          'gameweekPoints': r.gameweekPoints,
                                        },
                                      )
                                      .toList(),
                            onClose: _hideSearchModal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
