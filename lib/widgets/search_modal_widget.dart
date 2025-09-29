import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/theme.dart';

class SearchModalWidget extends StatefulWidget {
  final String selectedViewType;
  final int selectedWeek;
  final List<int> availableWeeks;
  final List<Map<String, dynamic>> leaderboard;
  final VoidCallback onClose;

  const SearchModalWidget({
    Key? key,
    required this.selectedViewType,
    required this.selectedWeek,
    required this.availableWeeks,
    required this.leaderboard,
    required this.onClose,
  }) : super(key: key);

  @override
  State<SearchModalWidget> createState() => _SearchModalWidgetState();
}

class _SearchModalWidgetState extends State<SearchModalWidget>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;

  // Swipe to dismiss variables
  double _dragOffset = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Use post frame callback to ensure proper initialization in release builds
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _performSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    // Simulate search delay for better UX
    Future.delayed(const Duration(milliseconds: 300), () {
      // Search in the current context (seasonal or weekly)
      final results = widget.leaderboard.where((player) {
        // Handle different data structures for weekly vs seasonal
        final name = player["name"] ?? player["userDisplayName"] ?? "";
        final team = player["team"] ?? player["teamName"] ?? "";
        final rank = player["rank"]?.toString() ?? "";
        final rating = player["rating"]?.toString() ?? "";
        final points = player["totalPoints"]?.toString() ?? "";
        final seasonPoints = player["totalSeasonPoints"]?.toString() ?? "";

        return name.toLowerCase().contains(query.toLowerCase()) ||
            team.toLowerCase().contains(query.toLowerCase()) ||
            rank.contains(query) ||
            rating.contains(query) ||
            points.contains(query) ||
            seasonPoints.contains(query);
      }).toList();

      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResults = [];
    });
    // Don't affect main screen - modal is independent
  }

  // Remove this method - modal should be independent

  void _closeModal() {
    _animationController.reverse().then((_) {
      widget.onClose();
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;

    setState(() {
      _dragOffset += details.delta.dy;
      // Only allow downward drag
      if (_dragOffset < 0) _dragOffset = 0;
    });
  }

  void _handlePanEnd(DragEndDetails details) {
    if (!_isDragging) return;

    const double dismissThreshold = 150.0;
    const double velocityThreshold = 500.0;

    // Check if should dismiss based on distance or velocity
    bool shouldDismiss =
        _dragOffset > dismissThreshold ||
        details.velocity.pixelsPerSecond.dy > velocityThreshold;

    if (shouldDismiss) {
      _closeModal();
    } else {
      // Snap back to original position
      setState(() {
        _dragOffset = 0.0;
        _isDragging = false;
      });
    }
  }

  void _handlePanStart(DragStartDetails details) {
    setState(() {
      _isDragging = true;
      _dragOffset = 0.0;
    });
  }

  Color _getRatingColor(int? rating) {
    final points = rating ?? 0;
    if (points >= 1200) return Colors.green;
    if (points >= 1000) return Colors.blue;
    if (points >= 800) return Colors.orange;
    return Colors.red;
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle bar - visual indicator for swipe
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _isDragging
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : Theme.of(context).colorScheme.outline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),

          // Title and close button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Search Rankings',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  Text(
                    widget.selectedViewType == 'weekly'
                        ? 'Week ${widget.selectedWeek} Rankings'
                        : 'Seasonal Rankings',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: _closeModal,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[700]?.withOpacity(0.8)
                        : Colors.grey[300]?.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.close,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black87,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchInput() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: TextField(
        controller: _searchController,
        onChanged: (_) {
          _performSearch(); // Only update modal results
        },
        decoration: InputDecoration(
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          hintText: "Search by name, team, rank, or points...",
          hintStyle: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          prefixIcon: Icon(Icons.search, color: AppTheme.primaryColor),
          suffixIcon: _searchController.text.isNotEmpty
              ? InkWell(
                  onTap: _clearSearch,
                  child: Icon(
                    Icons.clear,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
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
            borderSide: BorderSide(color: AppTheme.primaryColor, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_isSearching) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_searchController.text.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.search,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  'Start typing to search',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Search by name, team, rank, or points',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.search_off,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  'No results found',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Try searching with different keywords',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        // Results header
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Found ${_searchResults.length} result${_searchResults.length == 1 ? '' : 's'}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
              InkWell(
                onTap: _clearSearch,
                child: Text(
                  'Clear',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Results list
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _searchResults.length,
            itemBuilder: (context, index) {
              final player = _searchResults[index];
              final isNoDataUser = player["noData"] == true;
              final isNotFoundUser = player["notFound"] == true;
              final isCurrentUser = player["isCurrentUser"] == true;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isCurrentUser
                        ? Colors.green.withOpacity(0.3)
                        : AppTheme.primaryColor.withOpacity(0.1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(
                        context,
                      ).colorScheme.shadow.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      // Rank
                      SizedBox(
                        width: 40,
                        child: Text(
                          isNoDataUser || isNotFoundUser
                              ? "--"
                              : player["rank"].toString().padLeft(2, '0'),
                          style: GoogleFonts.poppins(
                            color: isNoDataUser || isNotFoundUser
                                ? Colors.grey[500]
                                : isCurrentUser
                                ? Colors.green[700]
                                : Theme.of(context).brightness ==
                                      Brightness.dark
                                ? Colors.white
                                : AppTheme.primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Profile Picture
                      SizedBox(
                        width: 50,
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: isCurrentUser
                              ? Colors.green.withOpacity(0.2)
                              : isNotFoundUser
                              ? Colors.red[100]
                              : Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[700]
                              : Colors.grey[300],
                          child: Icon(
                            isNotFoundUser ? Icons.person_off : Icons.person,
                            color: isCurrentUser
                                ? Colors.green[700]
                                : isNotFoundUser
                                ? Colors.red[700]
                                : Theme.of(context).brightness ==
                                      Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Name and Team (Column)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isNoDataUser
                                  ? "No details in this week"
                                  : isNotFoundUser
                                  ? player["name"]
                                  : player["name"] ??
                                        player["userDisplayName"] ??
                                        "Unknown",
                              style: GoogleFonts.poppins(
                                color: isNoDataUser
                                    ? Colors.grey[600]
                                    : isNotFoundUser
                                    ? Colors.red[700]
                                    : isCurrentUser
                                    ? Colors.green[700]
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isNoDataUser
                                  ? "--"
                                  : isNotFoundUser
                                  ? player["team"]
                                  : player["team"] ??
                                        player["teamName"] ??
                                        "Unknown Team",
                              style: GoogleFonts.poppins(
                                color: isNoDataUser
                                    ? Colors.grey[500]
                                    : isNotFoundUser
                                    ? Colors.red[600]
                                    : isCurrentUser
                                    ? Colors.green[600]
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Points
                      SizedBox(
                        width: 50,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isNoDataUser || isNotFoundUser
                                ? Colors.grey[300]
                                : _getRatingColor(
                                    player["rating"] ??
                                        player["totalPoints"] ??
                                        player["totalSeasonPoints"],
                                  ),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              isNoDataUser || isNotFoundUser
                                  ? "--"
                                  : (player["rating"] ??
                                            player["totalPoints"] ??
                                            player["totalSeasonPoints"] ??
                                            0)
                                        .toString(),
                              style: GoogleFonts.poppins(
                                color: isNoDataUser || isNotFoundUser
                                    ? Colors.grey[600]
                                    : Colors.white,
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
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Safety check for release builds
    if (!mounted) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: GestureDetector(
              onPanStart: _handlePanStart,
              onPanUpdate: _handlePanUpdate,
              onPanEnd: _handlePanEnd,
              child: Transform.translate(
                offset: Offset(0, _dragOffset),
                child: Container(
                  height: MediaQuery.of(context).size.height * 0.9,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surface.withOpacity(_isDragging ? 0.95 : 1.0),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    boxShadow: _isDragging
                        ? [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, -2),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    children: [
                      _buildHeader(),
                      _buildSearchInput(),
                      Expanded(child: _buildSearchResults()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
