import 'dart:async';
import 'package:flutter/material.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/awards_service.dart';
import '../../models/award_model.dart';

/// Fantasy League – Awards screen (Weekly & Season)
/// Beautiful, modern awards screen with realistic fantasy sports prizes
/// - Tab 1 (Weekly): Weekly gameweek awards with real prizes
/// - Tab 2 (Season): End-of-season grand prizes and achievements
/// Connected to home screen "Real Prizes Await" card
/// Auto-refreshes every 30 seconds and when app resumes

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
  bool _isLoading = true;
  String? _errorMessage;

  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _loadAwards();
    // REMOVED: _startAutoRefresh() - No periodic refresh to reduce Firestore reads
    // Awards are now updated only via pull-to-refresh
  }

  @override
  void dispose() {
    _tabController.dispose();
    _autoRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh when app comes to foreground (one-time, not periodic)
      _loadAwards();
    }
  }

  // REMOVED: _startAutoRefresh() - No periodic refresh timer
  // Awards are now updated only via pull-to-refresh to reduce Firestore reads
  // This eliminates ~30M reads/month = $18/month in costs

  /// Load awards from backend
  /// [silent] - if true, won't show loading indicator (for auto-refresh)
  Future<void> _loadAwards({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final weekly = await _awardsService.getWeeklyAwards();
      final season = await _awardsService.getSeasonAwards();

      if (mounted) {
        setState(() {
          _weeklyAwards = weekly.map((a) => _convertToAward(a)).toList();
          _seasonAwards = season.map((a) => _convertToAward(a)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading awards: $e');
      if (mounted) {
        setState(() {
          // Only show error on manual refresh, not auto-refresh
          if (!silent) {
            _errorMessage = 'Failed to load awards. Please try again later.';
          }
          _isLoading = false;
          // Keep existing awards on auto-refresh failure
          if (silent && _weeklyAwards.isEmpty && _seasonAwards.isEmpty) {
            _weeklyAwards = [];
            _seasonAwards = [];
          }
        });
      }
    }
  }

  _Award _convertToAward(AwardModel model) {
    return _Award(
      id: model.id,
      title: model.title,
      subtitle: model.subtitle,
      icon: model.icon,
      prize: model.prize,
      rules: model.rules,
      notes: model.notes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(title: 'Fantasy Awards', showSearch: false),
      body: Column(
        children: [
          // Custom TabBar with white background (constrained to responsive width)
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
                        Builder(
                          builder: (context) => Tab(
                            icon: Icon(
                              Icons.calendar_today,
                              size: Responsive.responsiveIconSize(context),
                            ),
                            text: 'Weekly Prizes',
                          ),
                        ),
                        Builder(
                          builder: (context) => Tab(
                            icon: Icon(
                              Icons.emoji_events,
                              size: Responsive.responsiveIconSize(context),
                            ),
                            text: 'Season Awards',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Tab Content
          Expanded(
            child: _isLoading && _weeklyAwards.isEmpty && _seasonAwards.isEmpty
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: MediaQuery.of(context).size.height * 0.5,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                  )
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
                        onRefresh: () => _loadAwards(silent: true),
                      ),
                      _SeasonTab(
                        awards: _seasonAwards,
                        onRefresh: () => _loadAwards(silent: true),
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
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.isMobile(context)
                ? double.infinity
                : Responsive.isTablet(context)
                ? 600
                : 500,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: Responsive.isMobile(context)
                    ? 64
                    : Responsive.isTablet(context)
                    ? 72
                    : 64,
                color: Colors.grey[400],
              ),
              SizedBox(height: Responsive.responsiveSpacing(context) * 2),
              Text(
                _errorMessage ?? 'Failed to load awards',
                style: GoogleFonts.poppins(
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 16,
                    tablet: 18,
                    desktop: 20,
                  ),
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: Responsive.responsiveSpacing(context) * 3),
              ElevatedButton.icon(
                onPressed: _loadAwards,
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
      ),
    );
  }
}

/// --------------------------- Weekly Tab ---------------------------

class _WeeklyTab extends StatelessWidget {
  final List<_Award> awards;
  final VoidCallback? onRefresh;

  const _WeeklyTab({required this.awards, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        if (onRefresh != null) {
          onRefresh!();
          // Wait a bit for the refresh to complete
          await Future.delayed(const Duration(milliseconds: 500));
        }
      },
      child: awards.isEmpty
          ? _EmptyAwardsState(
              bannerTitle: 'Weekly Prizes',
              bannerSubtitle:
                  'Compete every gameweek for real cash prizes and exclusive badges.',
              bannerIcon: Icons.calendar_today,
              emptyTitle: 'No Weekly Awards',
              emptyMessage:
                  'Weekly awards will be displayed here once they are added.',
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = Responsive.isDesktop(context);
                final isTablet = Responsive.isTablet(context);

                if (isDesktop || isTablet) {
                  // Grid layout for tablet and desktop
                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).left,
                            Responsive.responsiveSpacing(context) * 2.5,
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).right,
                            Responsive.responsiveSpacing(context),
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: Responsive.maxContentWidth(context),
                              ),
                              child: _BannerHeader(
                                title: 'Weekly Prizes',
                                subtitle:
                                    'Compete every gameweek for real cash prizes and exclusive badges.',
                                icon: Icons.calendar_today,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: Responsive.maxContentWidth(context),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal:
                                    Responsive.responsiveHorizontalPadding(
                                      context,
                                    ).left,
                                vertical: Responsive.responsiveSpacing(context),
                              ),
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: isDesktop ? 2 : 2,
                                      mainAxisExtent:
                                          Responsive.isMobile(context)
                                          ? 420.0
                                          : Responsive.isTablet(context)
                                          ? 450.0
                                          : 480.0,
                                      crossAxisSpacing:
                                          Responsive.responsiveSpacing(
                                            context,
                                          ) *
                                          2,
                                      mainAxisSpacing:
                                          Responsive.responsiveSpacing(
                                            context,
                                          ) *
                                          2,
                                    ),
                                itemBuilder: (context, index) =>
                                    _AwardCard(award: awards[index]),
                                itemCount: awards.length,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: Responsive.responsiveSpacing(context) * 3,
                        ),
                      ),
                    ],
                  );
                } else {
                  // List layout for mobile
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).left,
                            Responsive.responsiveSpacing(context) * 2.5,
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).right,
                            Responsive.responsiveSpacing(context),
                          ),
                          child: _BannerHeader(
                            title: 'Weekly Prizes',
                            subtitle:
                                'Compete every gameweek for real cash prizes and exclusive badges.',
                            icon: Icons.calendar_today,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          Responsive.responsiveHorizontalPadding(context).left,
                          Responsive.responsiveSpacing(context),
                          Responsive.responsiveHorizontalPadding(context).right,
                          Responsive.responsiveSpacing(context) * 3,
                        ),
                        sliver: SliverList.separated(
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                          separatorBuilder: (_, __) => SizedBox(
                            height: Responsive.responsiveSpacing(context) * 2,
                          ),
                          itemCount: awards.length,
                        ),
                      ),
                    ],
                  );
                }
              },
            ),
    );
  }
}

/// --------------------------- Season Tab ---------------------------

class _SeasonTab extends StatelessWidget {
  final List<_Award> awards;
  final VoidCallback? onRefresh;

  const _SeasonTab({required this.awards, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        if (onRefresh != null) {
          onRefresh!();
          // Wait a bit for the refresh to complete
          await Future.delayed(const Duration(milliseconds: 500));
        }
      },
      child: awards.isEmpty
          ? _EmptyAwardsState(
              bannerTitle: 'Season Grand Prizes',
              bannerSubtitle:
                  'Compete for the ultimate fantasy football glory and life-changing prizes.',
              bannerIcon: Icons.emoji_events,
              emptyTitle: 'No Season Awards',
              emptyMessage:
                  'Season awards will be displayed here once they are added.',
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = Responsive.isDesktop(context);
                final isTablet = Responsive.isTablet(context);

                if (isDesktop || isTablet) {
                  // Grid layout for tablet and desktop
                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).left,
                            Responsive.responsiveSpacing(context) * 2.5,
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).right,
                            Responsive.responsiveSpacing(context),
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: Responsive.maxContentWidth(context),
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
                      ),
                      SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: Responsive.maxContentWidth(context),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal:
                                    Responsive.responsiveHorizontalPadding(
                                      context,
                                    ).left,
                                vertical: Responsive.responsiveSpacing(context),
                              ),
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: isDesktop ? 2 : 2,
                                      mainAxisExtent:
                                          Responsive.isMobile(context)
                                          ? 420.0
                                          : Responsive.isTablet(context)
                                          ? 450.0
                                          : 480.0,
                                      crossAxisSpacing:
                                          Responsive.responsiveSpacing(
                                            context,
                                          ) *
                                          2,
                                      mainAxisSpacing:
                                          Responsive.responsiveSpacing(
                                            context,
                                          ) *
                                          2,
                                    ),
                                itemBuilder: (context, index) =>
                                    _AwardCard(award: awards[index]),
                                itemCount: awards.length,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: Responsive.responsiveSpacing(context) * 3,
                        ),
                      ),
                    ],
                  );
                } else {
                  // List layout for mobile
                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).left,
                            Responsive.responsiveSpacing(context) * 2.5,
                            Responsive.responsiveHorizontalPadding(
                              context,
                            ).right,
                            Responsive.responsiveSpacing(context),
                          ),
                          child: _BannerHeader(
                            title: 'Season Grand Prizes',
                            subtitle:
                                'Compete for the ultimate fantasy football glory and life-changing prizes.',
                            icon: Icons.emoji_events,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          Responsive.responsiveHorizontalPadding(context).left,
                          Responsive.responsiveSpacing(context),
                          Responsive.responsiveHorizontalPadding(context).right,
                          Responsive.responsiveSpacing(context) * 3,
                        ),
                        sliver: SliverList.separated(
                          itemBuilder: (_, i) => _AwardCard(award: awards[i]),
                          separatorBuilder: (_, __) => SizedBox(
                            height: Responsive.responsiveSpacing(context) * 2,
                          ),
                          itemCount: awards.length,
                        ),
                      ),
                    ],
                  );
                }
              },
            ),
    );
  }
}

/// --------------------------- Reusable UI ---------------------------

class _EmptyAwardsState extends StatelessWidget {
  final String bannerTitle;
  final String bannerSubtitle;
  final IconData bannerIcon;
  final String emptyTitle;
  final String emptyMessage;

  const _EmptyAwardsState({
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerIcon,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              Responsive.responsiveHorizontalPadding(context).left,
              Responsive.responsiveSpacing(context) * 2.5,
              Responsive.responsiveHorizontalPadding(context).right,
              Responsive.responsiveSpacing(context),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.maxContentWidth(context),
                ),
                child: _BannerHeader(
                  title: bannerTitle,
                  subtitle: bannerSubtitle,
                  icon: bannerIcon,
                ),
              ),
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: Responsive.responsivePadding(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.isTablet(context)
                      ? 600
                      : 500,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.emoji_events_outlined,
                      size: Responsive.isMobile(context)
                          ? 64
                          : Responsive.isTablet(context)
                          ? 72
                          : 64,
                      color: Colors.grey[400],
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context) * 2),
                    Text(
                      emptyTitle,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 20,
                          tablet: 22,
                          desktop: 24,
                        ),
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: Responsive.responsiveSpacing(context)),
                    Text(
                      emptyMessage,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 16,
                          desktop: 18,
                        ),
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BannerHeader extends StatelessWidget {
  final String title;
  final String subtitle;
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
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.visible,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AwardCard extends StatelessWidget {
  final _Award award;
  const _AwardCard({required this.award});

  @override
  Widget build(BuildContext context) {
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
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {}, // Reserved for future: details / winners history
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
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
              // Header Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _IconBadge(icon: award.icon),
                  SizedBox(width: Responsive.responsiveSpacing(context) * 2),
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
                        SizedBox(
                          height: Responsive.responsiveSpacing(context) * 0.75,
                        ),
                        Text(
                          award.subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 14,
                              tablet: 15,
                              desktop: 16,
                            ),
                            fontWeight: FontWeight.w500,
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

              SizedBox(height: Responsive.responsiveSpacing(context) * 2),

              // Prize Highlight
              Container(
                width: double.infinity,
                padding: Responsive.responsivePadding(context).copyWith(
                  left: Responsive.responsiveSpacing(context) * 1.5,
                  right: Responsive.responsiveSpacing(context) * 1.5,
                  top: Responsive.responsiveSpacing(context) * 1.5,
                  bottom: Responsive.responsiveSpacing(context) * 1.5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.accentColor.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.card_giftcard,
                      color: AppTheme.accentColor,
                      size: Responsive.responsiveIconSize(context),
                    ),
                    SizedBox(width: Responsive.responsiveSpacing(context)),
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

              SizedBox(height: Responsive.responsiveSpacing(context) * 2),

              // Rules Section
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
              SizedBox(height: Responsive.responsiveSpacing(context)),
              _RuleList(rules: award.rules),

              if (award.notes != null) ...[
                SizedBox(height: Responsive.responsiveSpacing(context) * 1.5),
                Container(
                  padding: EdgeInsets.all(
                    Responsive.responsiveSpacing(context) * 1.25,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.withOpacity(0.1)
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.info_outline,
                          size: Responsive.responsiveIconSize(context) * 0.8,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(width: Responsive.responsiveSpacing(context)),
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
                            fontWeight: FontWeight.w400,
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
    final iconSize = Responsive.isMobile(context)
        ? 24.0
        : Responsive.isTablet(context)
        ? 28.0
        : 26.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.accentColor.withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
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
    // Limit rules display to prevent overflow - show max 3 rules with ellipsis if more
    final displayRules = rules.length > 3 ? rules.take(3).toList() : rules;
    final hasMoreRules = rules.length > 3;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...displayRules
            .map(
              (r) => Padding(
                padding: EdgeInsets.symmetric(
                  vertical: Responsive.responsiveSpacing(context) * 0.5,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: Responsive.isMobile(context) ? 6 : 7,
                      height: Responsive.isMobile(context) ? 6 : 7,
                      margin: EdgeInsets.only(
                        top: Responsive.responsiveSpacing(context) * 0.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    SizedBox(
                      width: Responsive.responsiveSpacing(context) * 1.5,
                    ),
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
                          fontWeight: FontWeight.w400,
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
            )
            .toList(),
        if (hasMoreRules)
          Padding(
            padding: EdgeInsets.only(
              top: Responsive.responsiveSpacing(context) * 0.5,
            ),
            child: Text(
              '${rules.length - 3} more rules...',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 12,
                  tablet: 13,
                  desktop: 14,
                ),
                fontWeight: FontWeight.w400,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    );
  }
}

/// --------------------------- Models ---------------------------

class _Award {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String prize;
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
