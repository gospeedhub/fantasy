import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../theme/theme.dart';
import '../utils/responsive.dart';
import '../constants/firestore_collections.dart';
import 'package:get/get.dart';
import '../controllers/firebase_fantasy_rankings_controller.dart';
import '../services/gameweek_firestore_service.dart';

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
  Timer? _searchDebounce;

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
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch();
    });
  }

  Future<void> _performSearch() async {
    final String query = _searchController.text.trim();
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isSearching = true;
      });
    }

    // 1. Search in local results first (immediate feedback)
    final List<Map<String, dynamic>> localResults = widget.leaderboard.where((player) {
      final String name = (player["name"] ?? player["userDisplayName"] ?? "").toString().toLowerCase();
      final String team = (player["team"] ?? player["teamName"] ?? "").toString().toLowerCase();
      final String q = query.toLowerCase();
      return name.contains(q) || team.contains(q);
    }).toList();

    // 2. Prepare merged results map
    final Map<String, Map<String, dynamic>> uniqueResults = {};
    for (var r in localResults) {
      final String id = (r["userId"] ?? r["uid"] ?? "").toString();
      if (id.isNotEmpty) uniqueResults[id] = r;
    }

    try {
      if (widget.selectedViewType == 'weekly') {
        // --- WEEKLY: Pull from pre-calculated rankings ---
        final GameweekFirestoreService gService = Get.find<GameweekFirestoreService>();
        final String season = gService.currentSeason.replaceAll('/', '-');

        if (season.isNotEmpty) {
          final String docId = '${widget.selectedWeek}_$season';
          final DocumentSnapshot doc = await FirebaseFirestore.instance
              .collection(FirestoreCollections.gameweekRankings)
              .doc(docId)
              .get();

          if (doc.exists) {
            final Map<String, dynamic>? data = doc.data() as Map<String, dynamic>?;
            final List<dynamic> list = data?['rankings'] as List<dynamic>? ?? [];

            for (var entry in list) {
              if (entry is Map<String, dynamic>) {
                final String uid = (entry['userId'] ?? '').toString();
                final String uname = (entry['displayName'] ?? entry['userDisplayName'] ?? 'Unknown').toString();
                final String tname = (entry['teamName'] ?? 'No Team').toString();

                if (uid.isNotEmpty && (uname.toLowerCase().contains(query.toLowerCase()) || tname.toLowerCase().contains(query.toLowerCase()))) {
                  if (!uniqueResults.containsKey(uid)) {
                    uniqueResults[uid] = {
                      "userId": uid,
                      "name": uname,
                      "userDisplayName": uname,
                      "team": tname,
                      "teamName": tname,
                      "rank": (entry['rank'] as num?)?.toInt() ?? 0,
                      "totalPoints": (entry['totalPoints'] as num?)?.toInt() ?? 0,
                      "gameweekPoints": (entry['gameweekPoints'] as num?)?.toInt() ?? 0,
                      "rating": (entry['gameweekPoints'] as num?)?.toInt() ?? 0,
                    };
                  }
                }
              }
            }
          }
        }
      } else {
        // --- SEASONAL: Pull from global userPoints ---
        final CollectionReference<Map<String, dynamic>> rankingsRef = 
            FirebaseFirestore.instance.collection(FirestoreCollections.userPoints);

        final String tcQuery = query.isNotEmpty 
            ? query[0].toUpperCase() + query.substring(1).toLowerCase() 
            : query;
        final String lcQuery = query.toLowerCase();

        final snapshotsArr = await Future.wait([
          rankingsRef.where('displayName', isGreaterThanOrEqualTo: query).where('displayName', isLessThanOrEqualTo: '$query\uf8ff').limit(20).get(),
          if (tcQuery != query) rankingsRef.where('displayName', isGreaterThanOrEqualTo: tcQuery).where('displayName', isLessThanOrEqualTo: '$tcQuery\uf8ff').limit(20).get(),
          if (lcQuery != query && lcQuery != tcQuery) rankingsRef.where('displayName', isGreaterThanOrEqualTo: lcQuery).where('displayName', isLessThanOrEqualTo: '$lcQuery\uf8ff').limit(20).get(),
        ]);

        for (var snapshot in snapshotsArr) {
          for (var doc in snapshot.docs) {
            final Map<String, dynamic> data = doc.data();
            final String id = doc.id;

            if (!uniqueResults.containsKey(id)) {
              final String uname = (data['displayName'] ?? 'Unknown User').toString();
              final String tname = (data['teamName'] ?? 'No Team').toString();
              final int points = (data['totalPoints'] as num?)?.toInt() ?? 0;
              final int rank = (data['rank'] as num?)?.toInt() ?? 0;

              uniqueResults[id] = {
                "userId": id,
                "name": uname,
                "userDisplayName": uname,
                "team": tname,
                "teamName": tname,
                "rank": rank,
                "totalPoints": points,
                "rating": points,
              };
            }
          }
        }
      }

      // Final state update
      if (mounted) {
        setState(() {
          _searchResults = uniqueResults.values.toList();
          _searchResults.sort((a, b) {
            final int rA = (a["rank"] as num?)?.toInt() ?? 999999;
            final int rB = (b["rank"] as num?)?.toInt() ?? 999999;
            return rA.compareTo(rB);
          });
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('[ERROR] SearchModal: Global search failed: $e');
      if (mounted) {
        setState(() {
          _searchResults = localResults;
          _isSearching = false;
        });
      }
    }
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
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 12.0
            : 16.0,
      ),
      width: double.infinity,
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
            width: Responsive.isMobile(context)
                ? 40.0
                : Responsive.isTablet(context)
                ? 50.0
                : 60.0,
            height: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 5.0
                : 6.0,
            decoration: BoxDecoration(
              color: _isDragging
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : Theme.of(context).colorScheme.outline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(
            height: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),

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
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 20,
                        tablet: 22,
                        desktop: 24,
                      ),
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 2.0
                        : Responsive.isTablet(context)
                        ? 4.0
                        : 6.0,
                  ),
                  Text(
                    widget.selectedViewType == 'weekly'
                        ? 'Week ${widget.selectedWeek} Rankings'
                        : 'Seasonal Rankings',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 15,
                        desktop: 16,
                      ),
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: _closeModal,
                child: Container(
                  padding: EdgeInsets.all(
                    Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 10.0
                        : 12.0,
                  ),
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
                    size: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 28.0,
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
      margin: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? 16.0
            : Responsive.isTablet(context)
            ? 20.0
            : 24.0,
        vertical: Responsive.isMobile(context)
            ? 8.0
            : Responsive.isTablet(context)
            ? 12.0
            : 16.0,
      ),
      width: double.infinity,
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        style: GoogleFonts.poppins(
          fontSize: Responsive.responsiveFontSize(
            context,
            mobile: 14,
            tablet: 15,
            desktop: 16,
          ),
          color: Theme.of(context).colorScheme.onSurface,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          hintText: "Search by name, team, rank, or points...",
          hintStyle: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
            ),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          prefixIcon: Icon(
            Icons.search,
            color: AppTheme.primaryColor,
            size: Responsive.isMobile(context)
                ? 20.0
                : Responsive.isTablet(context)
                ? 24.0
                : 28.0,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? InkWell(
                  onTap: _clearSearch,
                  child: Icon(
                    Icons.clear,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: Responsive.isMobile(context)
                        ? 20.0
                        : Responsive.isTablet(context)
                        ? 24.0
                        : 28.0,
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
          contentPadding: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context)
                ? 16.0
                : Responsive.isTablet(context)
                ? 20.0
                : 24.0,
            vertical: Responsive.isMobile(context)
                ? 8.0
                : Responsive.isTablet(context)
                ? 12.0
                : 16.0,
          ),
        ),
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
          margin: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context)
                ? 20.0
                : Responsive.isTablet(context)
                ? 24.0
                : 28.0,
            vertical: Responsive.isMobile(context)
                ? 4.0
                : Responsive.isTablet(context)
                ? 8.0
                : 12.0,
          ),
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Found ${_searchResults.length} result${_searchResults.length == 1 ? '' : 's'}',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
              InkWell(
                onTap: _clearSearch,
                child: Text(
                  'Clear',
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 15,
                      desktop: 16,
                    ),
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
            padding: EdgeInsets.symmetric(
              horizontal: Responsive.isMobile(context)
                  ? 16.0
                  : Responsive.isTablet(context)
                  ? 20.0
                  : 24.0,
            ),
            itemCount: _searchResults.length,
            itemBuilder: (context, index) {
              final player = _searchResults[index];
              final isNoDataUser = player["noData"] == true;
              final isNotFoundUser = player["notFound"] == true;
              final isCurrentUser = player["isCurrentUser"] == true;

              return Container(
                margin: EdgeInsets.only(
                  bottom: Responsive.isMobile(context)
                      ? 6.0
                      : Responsive.isTablet(context)
                      ? 10.0
                      : 14.0,
                ),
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
                  padding: EdgeInsets.symmetric(
                    horizontal: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                    vertical: Responsive.isMobile(context)
                        ? 8.0
                        : Responsive.isTablet(context)
                        ? 12.0
                        : 16.0,
                  ),
                  child: Row(
                    children: [
                      // Rank
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 40.0
                            : Responsive.isTablet(context)
                            ? 48.0
                            : 56.0,
                        child: Text(
                          isNoDataUser || isNotFoundUser || (player["rank"] as int? ?? 0) == 0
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
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 12.0
                            : 16.0,
                      ),

                      // Profile Picture
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 50.0
                            : Responsive.isTablet(context)
                            ? 60.0
                            : 70.0,
                        child: CircleAvatar(
                          radius: Responsive.isMobile(context)
                              ? 18.0
                              : Responsive.isTablet(context)
                              ? 22.0
                              : 26.0,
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
                            size: Responsive.isMobile(context)
                                ? 20.0
                                : Responsive.isTablet(context)
                                ? 24.0
                                : 28.0,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 12.0
                            : 16.0,
                      ),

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
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 14,
                                  tablet: 15,
                                  desktop: 16,
                                ),
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                            SizedBox(
                              height: Responsive.isMobile(context)
                                  ? 2.0
                                  : Responsive.isTablet(context)
                                  ? 4.0
                                  : 6.0,
                            ),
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
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 11,
                                  tablet: 12,
                                  desktop: 13,
                                ),
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 8.0
                            : Responsive.isTablet(context)
                            ? 12.0
                            : 16.0,
                      ),

                      // Points
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 50.0
                            : Responsive.isTablet(context)
                            ? 60.0
                            : 70.0,
                        child: Container(
                          width: Responsive.isMobile(context)
                              ? 36.0
                              : Responsive.isTablet(context)
                              ? 44.0
                              : 52.0,
                          height: Responsive.isMobile(context)
                              ? 36.0
                              : Responsive.isTablet(context)
                              ? 44.0
                              : 52.0,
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
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 12,
                                  tablet: 13,
                                  desktop: 14,
                                ),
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
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: Responsive.isMobile(context)
                          ? double.infinity
                          : Responsive.maxContentWidth(context),
                      maxHeight: MediaQuery.of(context).size.height * 0.9,
                    ),
                    child: Container(
                      width: Responsive.isMobile(context)
                          ? double.infinity
                          : Responsive.maxContentWidth(context),
                      height: MediaQuery.of(context).size.height * 0.9,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface
                            .withOpacity(_isDragging ? 0.95 : 1.0),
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
                            : [
                                BoxShadow(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface.withOpacity(0.1),
                                  blurRadius: 10,
                                  offset: const Offset(0, -2),
                                ),
                              ],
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
            ),
          ),
        );
      },
    );
  }
}
