import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/awards_service.dart';
import '../../models/award_model.dart';
import '../../routes/app_router.dart';

/// Fantasy League – Awards screen (Weekly & Season)
/// - Tab 1 (Weekly): Weekly prize definitions + recent GW winners
/// - Tab 2 (Season): Season + Prediction prize cards + finalized winners

class AwardsScreen extends StatefulWidget {
  const AwardsScreen({super.key});

  @override
  State<AwardsScreen> createState() => _AwardsScreenState();
}

class _AwardsScreenState extends State<AwardsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabController;
  final AwardsService _awardsService = AwardsService();

  List<_Award> _weeklyAwards = [];
  List<_Award> _seasonAwards = [];
  List<_Award> _predictionAwards = [];

  List<WinnerRecord> _allWeeklyWinners = [];
  List<int> _availableWeeks = [];
  int? _selectedWeek;
  List<WinnerRecord> _seasonWinners = [];
  List<WinnerRecord> _predictionWinners = [];
  List<_Award> _tournamentAwards = [];
  List<WinnerRecord> _tournamentWinners = [];

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final bool isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    _tabController = TabController(length: isIOS ? 2 : 3, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) _loadAll(silent: true);
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final results = await Future.wait([
        _awardsService.getWeeklyAwards(),
        _awardsService.getSeasonAwards(),
        _awardsService.getPredictionAwards(),
        _awardsService.getAllWeeklyWinners(),
        _awardsService.getSeasonWinners(),
        _awardsService.getPredictionWinners(),
        _awardsService.getTournamentAwards(),
        _awardsService.getTournamentWinners(),
      ]);

      if (mounted) {
        setState(() {
          _weeklyAwards = (results[0] as List<AwardModel>)
              .map(_toAward)
              .toList();
          _seasonAwards = (results[1] as List<AwardModel>)
              .map(_toAward)
              .toList();
          _predictionAwards = (results[2] as List<AwardModel>)
              .map(_toAward)
              .toList();

          _allWeeklyWinners = results[3] as List<WinnerRecord>;
          _availableWeeks = _allWeeklyWinners
              .map((w) => w.gameweek ?? 0)
              .where((gw) => gw > 0)
              .toSet()
              .toList();
          _availableWeeks.sort((a, b) => b.compareTo(a)); // Descending

          if (_selectedWeek == null && _availableWeeks.isNotEmpty) {
            _selectedWeek = _availableWeeks.first;
          }

          _seasonWinners = results[4] as List<WinnerRecord>;
          _predictionWinners = results[5] as List<WinnerRecord>;
          _tournamentAwards = (results[6] as List<AwardModel>)
              .map(_toAward)
              .toList();
          _tournamentWinners = results[7] as List<WinnerRecord>;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading awards: $e');
      if (mounted) {
        setState(() {
          if (!silent)
            _errorMessage = 'Failed to load awards. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  _Award _toAward(AwardModel m) => _Award(
    id: m.id,
    title: m.title,
    subtitle: m.subtitle,
    icon: m.icon,
    prize: m.prize,
    rules: m.rules,
    notes: m.notes,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'Fantasy Awards',
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.home,
      ),
      body: Column(
        children: [
          // TabBar
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Padding(
                padding: Responsive.responsivePadding(context),
                child: Container(
                  color: Theme.of(context).colorScheme.surface,
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      tabBarTheme: TabBarThemeData(
                        indicatorColor: Theme.of(context).colorScheme.primary,
                        labelColor: Theme.of(context).colorScheme.primary,
                        unselectedLabelColor: Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant,
                        labelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 16,
                            tablet: 17,
                            desktop: 18,
                          ),
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorWeight: 3,
                      tabs: [
                        Tab(
                          icon: Icon(
                            Icons.calendar_today,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          text: 'Weekly Prizes',
                        ),
                        Tab(
                          icon: Icon(
                            Icons.emoji_events,
                            size: Responsive.responsiveIconSize(context),
                          ),
                          text: 'Season Awards',
                        ),
                        if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS)
                          Tab(
                            icon: Icon(
                              Icons.sports_soccer,
                              size: Responsive.responsiveIconSize(context),
                            ),
                            text: "${'FI'}${'FA'} World Cup 2026",
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Tab content
          Expanded(
            child: _isLoading && _weeklyAwards.isEmpty && _seasonAwards.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null &&
                      _weeklyAwards.isEmpty &&
                      _seasonAwards.isEmpty
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: _buildErrorState(),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _WeeklyTab(
                        awards: _weeklyAwards,
                        allWinners: _allWeeklyWinners,
                        availableWeeks: _availableWeeks,
                        selectedWeek: _selectedWeek,
                        onWeekChanged: (week) {
                          setState(() => _selectedWeek = week);
                        },
                        onRefresh: () => _loadAll(silent: true),
                      ),
                      _SeasonTab(
                        awards: _seasonAwards,
                        predictionAwards: _predictionAwards,
                        seasonWinners: _seasonWinners,
                        predictionWinners: _predictionWinners,
                        onRefresh: () => _loadAll(silent: true),
                      ),
                      if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS)
                        _TournamentTab(
                          awards: _tournamentAwards,
                          winners: _tournamentWinners,
                          onRefresh: () => _loadAll(silent: true),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Failed to load awards',
              style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadAll,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Weekly Tab
// ─────────────────────────────────────────────────────────────────────────────

class _WeeklyTab extends StatelessWidget {
  final List<_Award> awards;
  final List<WinnerRecord> allWinners;
  final List<int> availableWeeks;
  final int? selectedWeek;
  final ValueChanged<int?> onWeekChanged;
  final VoidCallback? onRefresh;

  const _WeeklyTab({
    required this.awards,
    required this.allWinners,
    required this.availableWeeks,
    this.selectedWeek,
    required this.onWeekChanged,
    this.onRefresh,
  });

  Widget _constrained(BuildContext context, Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hPad = Responsive.responsiveHorizontalPadding(context);
    final sp = Responsive.responsiveSpacing(context);

    return RefreshIndicator(
      onRefresh: () async {
        onRefresh?.call();
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Banner
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad.left,
                  sp * 2.5,
                  hPad.right,
                  sp,
                ),
                child: _BannerHeader(
                  title: 'Weekly Prizes',
                  subtitle:
                      'Compete every week for real cash prizes and exclusive badges.',
                  icon: Icons.calendar_today,
                ),
              ),
            ),
          ),

          // ── Weekly Winners selection ───────────────────────────────────
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, sp * 2, hPad.right, sp),
                child: Row(
                  children: [
                    Expanded(
                      child: _SectionHeader(
                        title: 'Weekly Winners',
                        icon: Icons.emoji_events,
                        color: Colors.amber[700]!,
                      ),
                    ),
                    if (availableWeeks.isNotEmpty) _buildWeekSelector(context),
                  ],
                ),
              ),
            ),
          ),

          _buildWinnerList(context, sp, hPad),

          // ── Prize card section ──────────────────────────────────────────
          if (awards.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad.left, sp, hPad.right, sp),
                  child: _SectionHeader(
                    title: 'Prize Breakdown',
                    icon: Icons.card_giftcard,
                    color: AppTheme.accentColor,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPad.left,
                    0,
                    hPad.right,
                    sp * 3,
                  ),
                  child:
                      Responsive.isDesktop(context) ||
                          Responsive.isTablet(context)
                      ? GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: Responsive.isTablet(context)
                                    ? 450
                                    : 480,
                                crossAxisSpacing: sp * 2,
                                mainAxisSpacing: sp * 2,
                              ),
                          itemCount: awards.length,
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: awards.length,
                          separatorBuilder: (_, __) => SizedBox(height: sp * 2),
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        ),
                ),
              ),
            ),
          ] else ...[
            SliverFillRemaining(
              hasScrollBody: false,
              child: _constrained(
                context,
                _EmptyAwardsPlaceholder(
                  title: 'No Weekly Awards',
                  message:
                      'Weekly prize definitions will appear here once added.',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeekSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: selectedWeek,
          icon: const Icon(Icons.keyboard_arrow_down, size: 20),
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
          ),
          onChanged: onWeekChanged,
          items: availableWeeks.map((int week) {
            return DropdownMenuItem<int>(
              value: week,
              child: Text('Week $week'),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildWinnerList(BuildContext context, double sp, EdgeInsets hPad) {
    final winnersForWeek = allWinners
        .where((w) => w.gameweek == selectedWeek)
        .toList();

    return SliverToBoxAdapter(
      child: _constrained(
        context,
        Padding(
          padding: EdgeInsets.fromLTRB(hPad.left, 0, hPad.right, sp * 2),
          child: winnersForWeek.isNotEmpty
              ? ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: winnersForWeek.length,
                  separatorBuilder: (_, __) => SizedBox(height: sp),
                  itemBuilder: (_, i) => _WinnerTile(winner: winnersForWeek[i]),
                )
              : _EmptyWinnerPlaceholder(
                  message:
                      'Winners will be displayed here as each Week is finalized.',
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Season Tab
// ─────────────────────────────────────────────────────────────────────────────

class _SeasonTab extends StatelessWidget {
  final List<_Award> awards;
  final List<_Award> predictionAwards;
  final List<WinnerRecord> seasonWinners;
  final List<WinnerRecord> predictionWinners;
  final VoidCallback? onRefresh;

  const _SeasonTab({
    required this.awards,
    required this.predictionAwards,
    required this.seasonWinners,
    required this.predictionWinners,
    this.onRefresh,
  });

  Widget _constrained(BuildContext context, Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hPad = Responsive.responsiveHorizontalPadding(context);
    final sp = Responsive.responsiveSpacing(context);

    return RefreshIndicator(
      onRefresh: () async {
        onRefresh?.call();
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Banner
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad.left,
                  sp * 2.5,
                  hPad.right,
                  sp,
                ),
                child: _BannerHeader(
                  title: 'Season Grand Prizes',
                  subtitle:
                      'Compete for the ultimate fantasy football glory and life-changing prizes.',
                  icon: Icons.emoji_events,
                ),
              ),
            ),
          ),

          // ── Season winner ──────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, sp * 2, hPad.right, sp),
                child: _SectionHeader(
                  title: 'Season Champion',
                  subtitle:
                      'The ultimate winner of the GoSpeedHub Fantasy League.',
                  icon: Icons.workspace_premium,
                  color: Colors.amber[700]!,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, 0, hPad.right, sp * 2),
                child: seasonWinners.isNotEmpty
                    ? Column(
                        children: seasonWinners
                            .map(
                              (w) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _WinnerTile(
                                  winner: w,
                                  prominent: w.rank == 1,
                                ),
                              ),
                            )
                            .toList(),
                      )
                    : _EmptyWinnerPlaceholder(
                        message:
                            'The Season Champion will be crowned at the end of the competition!',
                      ),
              ),
            ),
          ),

          // ── Prediction winner ───────────────────────────────────────────
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, sp, hPad.right, sp),
                child: _SectionHeader(
                  title: 'Crystal Ball Award Winner',
                  subtitle:
                      'Recognizing the earliest and most accurate champion prediction.',
                  icon: Icons.psychology,
                  color: Colors.purple[600]!,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, 0, hPad.right, sp * 2),
                child: predictionWinners.isNotEmpty
                    ? Column(
                        children: predictionWinners
                            .map(
                              (w) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _PredictionWinnerTile(winner: w),
                              ),
                            )
                            .toList(),
                      )
                    : _EmptyWinnerPlaceholder(
                        message:
                            'Prize for the user who predicted the champion earliest and correctly.',
                      ),
              ),
            ),
          ),

          // ── Season Standing Prizes ──────────────────────────────────
          if (awards.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad.left, sp, hPad.right, sp),
                  child: _SectionHeader(
                    title: 'Season Standing Prizes',
                    icon: Icons.military_tech,
                    color: AppTheme.accentColor,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPad.left,
                    0,
                    hPad.right,
                    sp * 3,
                  ),
                  child:
                      Responsive.isDesktop(context) ||
                          Responsive.isTablet(context)
                      ? GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: Responsive.isTablet(context)
                                    ? 450
                                    : 480,
                                crossAxisSpacing: sp * 2,
                                mainAxisSpacing: sp * 2,
                              ),
                          itemCount: awards.length,
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: awards.length,
                          separatorBuilder: (_, __) => SizedBox(height: sp * 2),
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        ),
                ),
              ),
            ),
          ],

          // ── Prediction Prizes ───────────────────────────────────────────
          if (predictionAwards.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad.left, sp, hPad.right, sp),
                  child: _SectionHeader(
                    title: 'Seasonal Prediction Prizes',
                    icon: Icons.psychology_outlined,
                    color: Colors.purple[600]!,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPad.left,
                    0,
                    hPad.right,
                    sp * 3,
                  ),
                  child:
                      Responsive.isDesktop(context) ||
                          Responsive.isTablet(context)
                      ? GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: Responsive.isTablet(context)
                                    ? 450
                                    : 480,
                                crossAxisSpacing: sp * 2,
                                mainAxisSpacing: sp * 2,
                              ),
                          itemCount: predictionAwards.length,
                          itemBuilder: (_, i) =>
                              _AwardCard(award: predictionAwards[i]),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: predictionAwards.length,
                          separatorBuilder: (_, __) => SizedBox(height: sp * 2),
                          itemBuilder: (_, i) =>
                              _AwardCard(award: predictionAwards[i]),
                        ),
                ),
              ),
            ),
          ],

          if (awards.isEmpty &&
              predictionAwards.isEmpty &&
              seasonWinners.isEmpty &&
              predictionWinners.isEmpty) ...[
            SliverFillRemaining(
              hasScrollBody: false,
              child: _constrained(
                context,
                _EmptyAwardsPlaceholder(
                  title: 'No Season Awards Yet',
                  message:
                      'Season prizes and winners will appear here once finalized.',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Winner Tile (weekly & season)
// ─────────────────────────────────────────────────────────────────────────────

class _WinnerTile extends StatelessWidget {
  final WinnerRecord winner;
  final bool prominent;
  const _WinnerTile({required this.winner, this.prominent = false});

  @override
  Widget build(BuildContext context) {
    final sp = Responsive.responsiveSpacing(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = prominent
        ? (isDark
              ? Colors.amber.shade900.withOpacity(0.25)
              : Colors.amber.shade50)
        : (isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade50);
    final border = prominent ? Colors.amber.shade400 : Colors.grey.shade300;

    final label = winner.winnerType == 'weekly' && winner.gameweek != null
        ? 'Week ${winner.gameweek}'
        : winner.season ?? '';

    return Container(
      padding: EdgeInsets.all(sp * 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: prominent ? 1.5 : 1),
      ),
      child: Row(
        children: [
          // Rank Badge
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: winner.rank == 1
                  ? Colors.amber[100]
                  : winner.rank == 2
                  ? Colors.grey[200]
                  : Colors.brown[100],
              shape: BoxShape.circle,
              border: Border.all(
                color: winner.rank == 1
                    ? Colors.amber.shade300
                    : winner.rank == 2
                    ? Colors.grey.shade400
                    : Colors.brown.shade300,
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                '#${winner.rank ?? 1}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: winner.rank == 1
                      ? Colors.amber[900]
                      : winner.rank == 2
                      ? Colors.grey[800]
                      : Colors.brown[900],
                ),
              ),
            ),
          ),
          SizedBox(width: sp * 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  winner.displayName,
                  style: GoogleFonts.poppins(
                    fontSize: prominent ? 16 : 15,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  winner.teamName,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (winner.points != null && winner.winnerType != 'tournament')
                Text(
                  '${winner.points} pts',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.accentColor,
                  ),
                ),
              if (label.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentColor,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Prediction Winner Tile
// ─────────────────────────────────────────────────────────────────────────────

class _PredictionWinnerTile extends StatelessWidget {
  final WinnerRecord winner;
  const _PredictionWinnerTile({required this.winner});

  @override
  Widget build(BuildContext context) {
    final sp = Responsive.responsiveSpacing(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(sp * 2),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.purple.shade900.withOpacity(0.25)
            : Colors.purple.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.purple.shade300, width: 1.5),
      ),
      child: Row(
        children: [
          // Rank Badge
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: winner.rank == 1
                  ? Colors.amber[100]
                  : winner.rank == 2
                  ? Colors.grey[200]
                  : Colors.brown[100],
              shape: BoxShape.circle,
              border: Border.all(
                color: winner.rank == 1
                    ? Colors.amber.shade300
                    : winner.rank == 2
                    ? Colors.grey.shade400
                    : Colors.brown.shade300,
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                '#${winner.rank ?? 1}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: winner.rank == 1
                      ? Colors.amber[900]
                      : winner.rank == 2
                      ? Colors.grey[800]
                      : Colors.brown[900],
                ),
              ),
            ),
          ),
          SizedBox(width: sp * 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  winner.displayName,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                if (winner.predictedTeam != null)
                  Text(
                    'Predicted: ${winner.predictedTeam}',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.purple[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (winner.actualChampion != null)
                  Text(
                    'Champion: ${winner.actualChampion}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.purple.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '🔮 Correct!',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.purple[700],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section Header
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  const _SectionHeader({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Award Card
// ─────────────────────────────────────────────────────────────────────────────

class _AwardCard extends StatelessWidget {
  final _Award award;
  const _AwardCard({required this.award});

  @override
  Widget build(BuildContext context) {
    final sp = Responsive.responsiveSpacing(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.black.withOpacity(
              Theme.of(context).brightness == Brightness.dark ? 0.3 : 0.08,
            ),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {},
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            // ignore: deprecated_member_use
            border: Border.all(
              color: AppTheme.accentColor.withOpacity(0.2),
              width: 1.5,
            ),
          ),
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _IconBadge(icon: award.icon),
                  SizedBox(width: sp * 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          award.title,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 18,
                              tablet: 20,
                              desktop: 22,
                            ),
                            fontWeight: FontWeight.bold,
                            color: AppTheme.accentColor,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: sp * 0.75),
                        Text(
                          award.subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              SizedBox(height: sp * 2),

              // Prize chip
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: sp * 1.5,
                  vertical: sp * 1.5,
                ),
                decoration: BoxDecoration(
                  // ignore: deprecated_member_use
                  color: AppTheme.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  // ignore: deprecated_member_use
                  border: Border.all(
                    color: AppTheme.accentColor.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.card_giftcard,
                      color: AppTheme.accentColor,
                      size: Responsive.responsiveIconSize(context),
                    ),
                    SizedBox(width: sp),
                    Expanded(
                      child: Text(
                        award.prize,
                        style: GoogleFonts.poppins(
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: sp * 2),

              // Rules
              Text(
                'How to Win:',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 14,
                    tablet: 15,
                    desktop: 16,
                  ),
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(height: sp),
              _RuleList(rules: award.rules),

              if (award.notes != null) ...[
                SizedBox(height: sp * 1.5),
                Container(
                  padding: EdgeInsets.all(sp * 1.25),
                  decoration: BoxDecoration(
                    // ignore: deprecated_member_use
                    color: Theme.of(context).brightness == Brightness.dark
                        // ignore: deprecated_member_use
                        ? Colors.grey.withOpacity(0.1)
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.info_outline,
                          size: Responsive.responsiveIconSize(context) * 0.8,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(width: sp),
                      Expanded(
                        child: Text(
                          award.notes!,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────────

class _BannerHeader extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  const _BannerHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Responsive.responsivePadding(context),
      child: Row(
        children: [
          Icon(
            icon,
            size: Responsive.responsiveIconSize(context) + 10,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          SizedBox(width: Responsive.responsiveSpacing(context) * 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 20,
                      tablet: 22,
                      desktop: 24,
                    ),
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: Responsive.responsiveSpacing(context)),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: Responsive.responsiveFontSize(
                      context,
                      mobile: 14,
                      tablet: 16,
                      desktop: 18,
                    ),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAwardsPlaceholder extends StatelessWidget {
  final String title, message;
  const _EmptyAwardsPlaceholder({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: Responsive.responsivePadding(context),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.emoji_events_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  const _IconBadge({required this.icon});

  @override
  Widget build(BuildContext context) {
    final size = Responsive.isMobile(context)
        ? 50.0
        : Responsive.isTablet(context)
        ? 56.0
        : 52.0;
    final iconSize = Responsive.isMobile(context) ? 24.0 : 28.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        // ignore: deprecated_member_use
        color: AppTheme.accentColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
        // ignore: deprecated_member_use
        border: Border.all(
          color: AppTheme.accentColor.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: Icon(icon, size: iconSize, color: AppTheme.accentColor),
    );
  }
}

class _RuleList extends StatelessWidget {
  final List<String> rules;
  const _RuleList({required this.rules});

  @override
  Widget build(BuildContext context) {
    final display = rules.length > 3 ? rules.take(3).toList() : rules;
    final more = rules.length > 3;
    final sp = Responsive.responsiveSpacing(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...display.map(
          (r) => Padding(
            padding: EdgeInsets.symmetric(vertical: sp * 0.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: EdgeInsets.only(top: sp * 0.5),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                SizedBox(width: sp * 1.5),
                Expanded(
                  child: Text(
                    r,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 13,
                        tablet: 14,
                        desktop: 15,
                      ),
                      color: Theme.of(context).colorScheme.onSurface,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (more)
          Padding(
            padding: EdgeInsets.only(top: sp * 0.5),
            child: Text(
              '${rules.length - 3} more rules...',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty Winner Placeholder
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyWinnerPlaceholder extends StatelessWidget {
  final String message;
  const _EmptyWinnerPlaceholder({required this.message});

  @override
  Widget build(BuildContext context) {
    final sp = Responsive.responsiveSpacing(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(sp * 2),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200,
          style: BorderStyle.none,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_clock_outlined, color: Colors.grey[400], size: 20),
          SizedBox(width: sp),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey[500],
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Internal model
// ─────────────────────────────────────────────────────────────────────────────

class _Award {
  final String id, title, subtitle, prize;
  final IconData icon;
  final List<String> rules;
  final String? notes;

  const _Award({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.prize,
    required this.rules,
    this.notes,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Tournament Tab
// ─────────────────────────────────────────────────────────────────────────────

class _TournamentTab extends StatelessWidget {
  final List<_Award> awards;
  final List<WinnerRecord> winners;
  final VoidCallback? onRefresh;

  const _TournamentTab({
    required this.awards,
    required this.winners,
    this.onRefresh,
  });

  Widget _constrained(BuildContext context, Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.maxContentWidth(context),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hPad = Responsive.responsiveHorizontalPadding(context);
    final sp = Responsive.responsiveSpacing(context);

    return RefreshIndicator(
      onRefresh: () async {
        onRefresh?.call();
        await Future.delayed(const Duration(milliseconds: 500));
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Banner
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad.left,
                  sp * 2.5,
                  hPad.right,
                  sp,
                ),
                child: _BannerHeader(
                  title: "${'FI'}${'FA'} World Cup 2026",
                  subtitle:
                      'The ultimate prize for the most accurate bracket predictors.',
                  icon: Icons.sports_soccer,
                ),
              ),
            ),
          ),

          // ── Winners ──────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, sp * 2, hPad.right, sp),
                child: _SectionHeader(
                  title: "${'FI'}${'FA'} World Cup 2026 Winner",
                  subtitle:
                      "The winner of the ${'FI'}${'FA'} 2026 Bracket Challenge.",
                  icon: Icons.stars,
                  color: Colors.blue[700]!,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _constrained(
              context,
              Padding(
                padding: EdgeInsets.fromLTRB(hPad.left, 0, hPad.right, sp * 2),
                child: winners.isNotEmpty
                    ? Column(
                        children: winners
                            .map(
                              (w) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _WinnerTile(
                                  winner: w,
                                  prominent: true,
                                ),
                              ),
                            )
                            .toList(),
                      )
                    : _EmptyWinnerPlaceholder(
                        message:
                            "The ${'FI'}${'FA'} World Cup 2026 winner will be selected after the Final!",
                      ),
              ),
            ),
          ),

          // ── Prizes ──────────────────────────────────────────
          if (awards.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad.left, sp, hPad.right, sp),
                  child: _SectionHeader(
                    title: "${'FI'}${'FA'} World Cup 2026 Prizes",
                    icon: Icons.military_tech,
                    color: AppTheme.accentColor,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _constrained(
                context,
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    hPad.left,
                    0,
                    hPad.right,
                    sp * 3,
                  ),
                  child:
                      Responsive.isDesktop(context) ||
                           Responsive.isTablet(context)
                      ? GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: Responsive.isTablet(context)
                                    ? 450
                                    : 480,
                                crossAxisSpacing: sp * 2,
                                mainAxisSpacing: sp * 2,
                              ),
                          itemCount: awards.length,
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: awards.length,
                          separatorBuilder: (_, __) => SizedBox(height: sp * 2),
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                        ),
                ),
              ),
            ),
          ] else ...[
            SliverFillRemaining(
              hasScrollBody: false,
              child: _constrained(
                context,
                _EmptyAwardsPlaceholder(
                  title: 'No World Cup Awards',
                  message:
                      "${'FI'}${'FA'} World Cup 2026 prizes will appear here once added.",
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
