import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/weekly_performance_controller.dart';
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
  late final WeeklyPerformanceController _weeklyController;

  TextEditingController _searchController = TextEditingController();

  // View type and week selection
  String _selectedViewType = 'seasonal'; // 'seasonal' or 'weekly'

  int _selectedWeek = 1; // Will be set dynamically from API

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

    // Let the controller handle all initialization
    // The controller will load available weeks and set up Firebase streams in onInit()
    debugPrint('[INFO] FantasyLeagueRankingsTab: Controller will handle initialization');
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

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Get available weeks from controller's reactive data
      final availableWeeks = _weeklyController.availableGameweeks.toList();
      
      // Set selected week if not already set
      if (_selectedWeek == 1 && availableWeeks.isNotEmpty) {
        _selectedWeek = availableWeeks.last;
    }

    return Stack(
      children: [
        // Main content with real-time table
        RealTimeFantasyRankingsTable(
          selectedViewType: _selectedViewType,
          selectedWeek: _selectedWeek,
            leaderboardData: null, // Let the table use controller's reactive data directly
          onViewTypeChanged: (viewType) async {
            setState(() {
              _selectedViewType = viewType;
              _searchController.clear();
            });
              // Use controller's method to change view type
              _weeklyController.changeViewType(viewType);
          },
          onWeekChanged: (week) async {
            setState(() {
              _selectedWeek = week;
              _searchController.clear();
            });
              // Use controller's method to change gameweek
              _weeklyController.changeGameweek(week);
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
                    availableWeeks: availableWeeks,
                    leaderboard: _selectedViewType == 'weekly' 
                        ? _weeklyController.weeklyStandings.toList()
                        : _weeklyController.seasonalRankings.toList(),
                    onClose: _hideSearchModal,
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
