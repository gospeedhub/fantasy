import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/app_state_controller.dart';
import '../../controllers/points_controller.dart';
import '../../theme/theme.dart';

class LeagueDashboardScreen extends StatelessWidget {
  const LeagueDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStateController app = Get.find<AppStateController>();
    final PointsController points = Get.find<PointsController>();
    final accent = AppTheme.accentColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('League'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Header(leagueName: app.leagueName, leagueCode: app.leagueCode, isPublic: app.leagueIsPublic),
          const SizedBox(height: 16),
          _StatCard(title: 'Total Points', valueBuilder: () => '${points.totalPoints.value}', icon: Icons.star_rate_rounded),
          const SizedBox(height: 16),
          const _ScoringCard(),
          const SizedBox(height: 16),
          _TasksCard(points: points),
          const SizedBox(height: 16),
          _ShareCard(codeRx: app.leagueCode, accent: accent),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final RxString leagueName;
  final RxString leagueCode;
  final RxBool isPublic;
  const _Header({required this.leagueName, required this.leagueCode, required this.isPublic});

  @override
  Widget build(BuildContext context) {
    return Obx(() => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppTheme.surfaceSoft, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              const Icon(Icons.emoji_events, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(leagueName.value.isEmpty ? 'League' : leagueName.value, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                   Text('Code: ${leagueCode.value.isEmpty ? '—' : leagueCode.value} • ${isPublic.value ? 'Public' : 'Private'}', style: const TextStyle(color: AppTheme.textSecondary)),
                ]),
              ),
            ],
          ),
        ));
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String Function() valueBuilder;
  final IconData icon;
  const _StatCard({required this.title, required this.valueBuilder, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.surfaceSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(icon, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              Obx(() => Text(valueBuilder(), style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold))),
            ]),
          ),
        ],
      ),
    );
  }
}

class _TasksCard extends StatelessWidget {
  final PointsController points;
  const _TasksCard({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.surfaceSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Earn more points', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        _TaskTile(title: 'Invite a friend', points: 10, onTap: () => points.award(10), icon: Icons.person_add_alt_1),
        _TaskTile(title: 'Complete your profile', points: 5, onTap: () => points.award(5), icon: Icons.edit_outlined),
        _TaskTile(title: 'Set your lineup', points: 3, onTap: () => points.award(3), icon: Icons.sports_soccer_outlined),
      ]),
    );
  }
}

class _TaskTile extends StatelessWidget {
  final String title;
  final int points;
  final VoidCallback onTap;
  final IconData icon;
  const _TaskTile({required this.title, required this.points, required this.onTap, required this.icon});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text('+' + points.toString() + ' pts'),
      trailing: ElevatedButton(onPressed: onTap, child: const Text('Do it')),
    );
  }
}

class _ShareCard extends StatelessWidget {
  final RxString codeRx;
  final Color accent;
  const _ShareCard({required this.codeRx, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Obx(() => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppTheme.surfaceSoft, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Invite friends', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text('Share your league code to compete with friends.', style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: SelectableText(codeRx.value.isEmpty ? 'No code' : codeRx.value)),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: codeRx.value.isEmpty ? null : () => Get.snackbar('Copied', 'League code copied to clipboard'),
                style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Copy'),
              ),
            ]),
          ]),
        ));
  }
}

class _ScoringCard extends StatelessWidget {
  const _ScoringCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.surfaceSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How scoring works', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const _RuleRow(label: 'Goal', points: '+5 pts'),
        const _RuleRow(label: 'Assist', points: '+3 pts'),
        const _RuleRow(label: 'Clean sheet', points: '+4 pts'),
        const _RuleRow(label: 'Appearance', points: '+1 pt'),
        const _RuleRow(label: 'Yellow card', points: '-1 pt'),
      ]),
    );
  }
}

class _RuleRow extends StatelessWidget {
  final String label;
  final String points;
  const _RuleRow({required this.label, required this.points});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(points, style: const TextStyle(color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}


