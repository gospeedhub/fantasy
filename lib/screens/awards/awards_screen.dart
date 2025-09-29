import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';

/// Fantasy League – Awards screen (Weekly & Season)
/// Beautiful, modern awards screen with realistic fantasy sports prizes
/// - Tab 1 (Weekly): Weekly gameweek awards with real prizes
/// - Tab 2 (Season): End-of-season grand prizes and achievements
/// Connected to home screen "Real Prizes Await" card

class AwardsScreen extends StatefulWidget {
  const AwardsScreen({super.key});

  @override
  State<AwardsScreen> createState() => _AwardsScreenState();
}

class _AwardsScreenState extends State<AwardsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ----- Realistic Fantasy Sports Awards Data -----

  final List<_Award> _weeklyAwards = const [
    _Award(
      id: 'W_GAMEWEEK_CHAMPION',
      title: 'Gameweek Champion',
      subtitle: 'Highest fantasy points in the week',
      icon: Icons.emoji_events,
      color: Color(0xFFFFD700), // Gold
      prize: '\$500 Cash Prize + Champion Badge',
      rules: [
        'Awarded to the manager with the total fantasy points.',
        'Tie-breaker: Most goals scored by starting XI players.',
        'Must have a complete team (11 players + formation).',
      ],
      notes: 'Prize credited within 24 hours of gameweek completion.',
    ),
    _Award(
      id: 'W_PERFECT_CAPTAIN',
      title: 'Perfect Captain',
      subtitle: 'Best captain choice of the week',
      icon: Icons.star,
      color: Color(0xFF4CAF50), // Green
      prize: '\$200 Cash Prize + Captain Badge',
      rules: [
        'Captain must score highest points among all selected players.',
        'Captain points are doubled in fantasy scoring.',
        'Must be a starting XI player.',
      ],
      notes: 'Captain selection locked at gameweek deadline.',
    ),
    _Award(
      id: 'W_DIFFERENTIAL_HERO',
      title: 'Differential Hero',
      subtitle: 'Best low-owned player performance',
      icon: Icons.trending_up,
      color: Color(0xFF2196F3), // Blue
      prize: '\$150 Cash Prize + Differential Badge',
      rules: [
        'Player must be owned by less than 5% of managers.',
        'Must score 10+ fantasy points.',
        'Player must be in starting XI.',
      ],
      notes: 'Ownership percentages updated daily.',
    ),
    _Award(
      id: 'W_CLEAN_SHEET_MASTER',
      title: 'Clean Sheet Master',
      subtitle: 'Best defensive performance',
      icon: Icons.shield,
      color: Color(0xFF9C27B0), // Purple
      prize: '\$100 Cash Prize + Defender Badge',
      rules: [
        'Defenders/Goalkeepers must keep clean sheet.',
        'Must play minimum 60 minutes.',
        'Team must not concede any goals.',
      ],
      notes: 'Clean sheets awarded to entire defensive unit.',
    ),
    _Award(
      id: 'W_SUPER_SUB',
      title: 'Super Sub',
      subtitle: 'Best substitute player impact',
      icon: Icons.swap_horiz,
      color: Color(0xFFFF9800), // Orange
      prize: '\$75 Cash Prize + Sub Badge',
      rules: [
        'Substitute player must score 8+ fantasy points.',
        'Must come off the bench during the gameweek.',
        'Points counted from time of substitution.',
      ],
      notes: 'Only automatic substitutions count.',
    ),
  ];

  final List<_Award> _seasonAwards = const [
    _Award(
      id: 'S_GRAND_CHAMPION',
      title: 'Grand Champion',
      subtitle: 'Highest total points across the entire season',
      icon: Icons.emoji_events,
      color: Color(0xFFFFD700), // Gold
      prize: '\$10,000 Grand Prize + Trophy + Champion Ring',
      rules: [
        'Sum of all gameweek points (GW1–GW38).',
        'Tie-breaker: Most gameweek wins; then highest single GW score.',
        'Must participate in minimum 30 gameweeks.',
      ],
      notes: 'Grand prize ceremony at season finale event.',
    ),
    _Award(
      id: 'S_CONSISTENCY_KING',
      title: 'Consistency King',
      subtitle: 'Most top-10 finishes throughout the season',
      icon: Icons.trending_up,
      color: Color(0xFF4CAF50), // Green
      prize: '\$3,000 Cash Prize + Consistency Badge',
      rules: [
        'Count of top-10 gameweek finishes.',
        'Tie-breaker: Average gameweek rank.',
        'Minimum 25 gameweeks required.',
      ],
      notes: 'Rewards consistent high performance.',
    ),
    _Award(
      id: 'S_TRANSFER_MASTER',
      title: 'Transfer Master',
      subtitle: 'Best transfer decisions and team management',
      icon: Icons.swap_horiz,
      color: Color(0xFF2196F3), // Blue
      prize: '\$2,500 Cash Prize + Master Badge',
      rules: [
        'Best points-per-transfer ratio.',
        'Minimum 50 transfers made during season.',
        'Tie-breaker: Most successful captain choices.',
      ],
      notes: 'Transfer history tracked throughout season.',
    ),
    _Award(
      id: 'S_DIFFERENTIAL_LEGEND',
      title: 'Differential Legend',
      subtitle: 'Best low-owned player picks throughout season',
      icon: Icons.star_border,
      color: Color(0xFF9C27B0), // Purple
      prize: '\$2,000 Cash Prize + Legend Badge',
      rules: [
        'Most points from players owned by <10% of managers.',
        'Minimum 20 differential picks required.',
        'Tie-breaker: Highest single differential score.',
      ],
      notes: 'Ownership percentages tracked weekly.',
    ),
    _Award(
      id: 'S_ROOKIE_SENSATION',
      title: 'Rookie Sensation',
      subtitle: 'Best performance by a first-time manager',
      icon: Icons.new_releases,
      color: Color(0xFFFF9800), // Orange
      prize: '\$1,500 Cash Prize + Rookie Badge',
      rules: [
        'First-time fantasy managers only.',
        'Must register as rookie at season start.',
        'Tie-breaker: Highest single gameweek score.',
      ],
      notes: 'Rookie status verified at registration.',
    ),
    _Award(
      id: 'S_CAPTAIN_CONSISTENCY',
      title: 'Captain Consistency',
      subtitle: 'Best captain choices throughout the season',
      icon: Icons.star,
      color: Color(0xFFE91E63), // Pink
      prize: '\$1,000 Cash Prize + Captain Badge',
      rules: [
        'Highest average captain points per gameweek.',
        'Minimum 30 captain selections required.',
        'Tie-breaker: Most captain double-digit scores.',
      ],
      notes: 'Captain performance tracked separately.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Fantasy Awards',
          style: GoogleFonts.poppins(
            fontSize: 23,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Custom Tab Bar below AppBar
          Container(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tabController,
              indicatorColor: Theme.of(context).colorScheme.primary,
              indicatorWeight: 3,
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant,
              labelStyle: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              tabs: const [
                Tab(
                  text: 'Weekly Prizes',
                  icon: Icon(Icons.calendar_today, size: 20),
                ),
                Tab(
                  text: 'Season Awards',
                  icon: Icon(Icons.emoji_events, size: 20),
                ),
              ],
            ),
          ),
          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _WeeklyTab(awards: _weeklyAwards),
                _SeasonTab(awards: _seasonAwards),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// --------------------------- Weekly Tab ---------------------------

class _WeeklyTab extends StatelessWidget {
  final List<_Award> awards;

  const _WeeklyTab({required this.awards});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: _BannerHeader(
              title: 'Weekly Prizes',
              subtitle:
                  'Compete every gameweek for real cash prizes and exclusive badges.',
              icon: Icons.calendar_today,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverList.separated(
            itemBuilder: (_, i) => _AwardCard(award: awards[i]),
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemCount: awards.length,
          ),
        ),
      ],
    );
  }
}

/// --------------------------- Season Tab ---------------------------

class _SeasonTab extends StatelessWidget {
  final List<_Award> awards;
  const _SeasonTab({required this.awards});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: _BannerHeader(
              title: 'Season Grand Prizes',
              subtitle:
                  'Compete for the ultimate fantasy football glory and life-changing prizes.',
              icon: Icons.emoji_events,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverList.separated(
            itemBuilder: (_, i) => _AwardCard(award: awards[i]),
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemCount: awards.length,
          ),
        ),
      ],
    );
  }
}

/// --------------------------- Reusable UI ---------------------------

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
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Icon(icon, size: 30, color: Theme.of(context).colorScheme.onSurface),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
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
            border: Border.all(color: award.color.withOpacity(0.2), width: 1.5),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _IconBadge(icon: award.icon, color: award.color),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          award.title,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: award.color,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          award.subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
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

              const SizedBox(height: 16),

              // Prize Highlight
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: award.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: award.color.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.card_giftcard, color: award.color, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        award.prize,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: award.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Rules Section
              Text(
                'How to Win:',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              _RuleList(rules: award.rules),

              if (award.notes != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.withOpacity(0.1)
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          award.notes!,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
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
  final Color color;
  const _IconBadge({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
      ),
      child: Icon(icon, size: 24, color: color),
    );
  }
}

class _RuleList extends StatelessWidget {
  final List<String> rules;
  const _RuleList({required this.rules});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: rules
          .map(
            (r) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      r,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurface,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

/// --------------------------- Models ---------------------------

class _Award {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String prize;
  final List<String> rules;
  final String? notes;

  const _Award({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.prize,
    required this.rules,
    this.notes,
  });
}
