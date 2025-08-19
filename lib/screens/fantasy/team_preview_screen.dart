import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/team_controller.dart';
import '../../theme/theme.dart';

class TeamPreviewScreen extends StatelessWidget {
  const TeamPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TeamController team = Get.find<TeamController>();
    final accent = AppTheme.accentColor;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team preview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () {
              if (team.selected.isNotEmpty) {
                Get.dialog(
                  AlertDialog(
                    title: const Text('Clear team'),
                    content: const Text('Are you sure you want to remove all players?'),
                    actions: [
                      TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
                      ElevatedButton(
                        onPressed: () {
                          team.clearTeam();
                          Get.back();
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: Obx(() {
        if (team.selected.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.group_off, size: 64, color: Colors.black26),
                const SizedBox(height: 12),
                const Text('No players added yet'),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.sports_soccer),
                  label: const Text('Add players'),
                ),
              ],
            ),
          );
        }

        final grouped = <String, List<int>>{}; // position -> indices
        for (var i = 0; i < team.selected.length; i++) {
          final pos = team.selected[i].position;
          grouped.putIfAbsent(pos, () => []).add(i);
        }
        return SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.of(context).padding.bottom + 24,
            ),
            children: [
            _BudgetHeader(team: team),
            const SizedBox(height: 16),
            ...grouped.entries.map(
              (entry) => _PositionSection(
                title: entry.key,
                children: entry.value
                    .map(
                      (i) => _PlayerTile(
                        index: i,
                        onRemove: () => team.removePlayer(team.selected[i].id),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Get.snackbar('Saved', 'Your squad is saved locally.');
              },
              style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
              icon: const Icon(Icons.save_alt),
              label: const Text('Save squad'),
            ),
            ],
          ),
        );
      }),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  final TeamController team;
  const _BudgetHeader({required this.team});

  @override
  Widget build(BuildContext context) {
    return _HeaderCard(
      title: 'Budget',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('\$${team.usedBudgetMillions.toStringAsFixed(1)}m used'),
              Text('Remaining: \$${team.remainingBudgetMillions.toStringAsFixed(1)}m'),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: team.usedBudgetPercent),
          ),
        ],
      ),
    );
  }
}

class _PositionSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _PositionSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ...children,
      ],
    );
  }
}

class _PlayerTile extends StatelessWidget {
  final int index;
  final VoidCallback onRemove;
  const _PlayerTile({required this.index, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final TeamController team = Get.find<TeamController>();
    final p = team.selected[index];
    return Card(
      color: AppTheme.surfaceSoft,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        isThreeLine: true,
        leading: CircleAvatar(child: Text(p.name.substring(0, 1))),
        title: Text(p.name),
        subtitle: Text('${p.position} • ${p.teamCode} • ${p.countryCode}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('\$${p.priceMillions.toStringAsFixed(1)}m'),
            const SizedBox(width: 8),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle, color: Colors.redAccent),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _HeaderCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}


