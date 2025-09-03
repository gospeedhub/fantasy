// import 'package:flutter/material.dart';
// import '../../theme/theme.dart';
// import 'package:get/get.dart';
// import '../../widgets/main_bottom_nav.dart';
// import '../../models/player_model.dart';
// import '../../services/player_repository.dart';
// import '../../controllers/team_controller.dart';

// class FantasyTeamBuilderScreen extends StatefulWidget {
//   const FantasyTeamBuilderScreen({super.key});

//   @override
//   State<FantasyTeamBuilderScreen> createState() => _FantasyTeamBuilderScreenState();
// }

// class _FantasyTeamBuilderScreenState extends State<FantasyTeamBuilderScreen> {
//   final PlayerRepository repo = const PlayerRepository();
//   final TeamController team = Get.find<TeamController>();
//   String _positionFilter = 'All';
//   final TextEditingController _search = TextEditingController();

//   List<PlayerModel> get _allPlayers => repo.getAllPlayers();
//   List<PlayerModel> get _filtered {
//     final q = _search.text.trim().toLowerCase();
//     return _allPlayers.where((p) {
//       final matchesQuery = q.isEmpty || p.name.toLowerCase().contains(q);
//       final matchesPos = _positionFilter == 'All' || p.position == _positionFilter;
//       final notAlreadyAdded = !team.isInTeam(p.id);
//       return matchesQuery && matchesPos && notAlreadyAdded;
//     }).toList();
//   }

//   @override
//   Widget build(BuildContext context) {
//     final accent = AppTheme.accentColor;
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Build your team'),
//         centerTitle: true,
//       ),
//       floatingActionButton: FloatingActionButton.extended(
//         onPressed: () => Get.toNamed('/team-preview'),
//         backgroundColor: accent,
//         foregroundColor: Colors.black,
//         icon: const Icon(Icons.visibility),
//         label: const Text('Preview team'),
//       ),
//       bottomNavigationBar: const MainBottomNav(currentIndex: 1),
//       body: Obx(() => SingleChildScrollView(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             _BudgetBar(team: team),
//             const SizedBox(height: 12),
//             Row(
//               children: [
//                 Expanded(
//                   child: TextField(
//                     controller: _search,
//                     onChanged: (_) => setState(() {}),
//                     decoration: const InputDecoration(
//                       hintText: 'Search by name',
//                       prefixIcon: Icon(Icons.search),
//                     ),
//                   ),
//                 ),
//                 const SizedBox(width: 8),
//                 _PosFilter(
//                   value: _positionFilter,
//                   onChanged: (v) => setState(() => _positionFilter = v),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 12),
//             if (_filtered.isEmpty)
//               Container(
//                 width: double.infinity,
//                 padding: const EdgeInsets.all(20),
//                 decoration: BoxDecoration(
//                   color: AppTheme.surfaceSoft,
//                   borderRadius: BorderRadius.circular(16),
//                   border: Border.all(color: Colors.black12),
//                 ),
//                 child: const Center(child: Text('No players match your filters.')),
//               ),
//             if (_filtered.isNotEmpty)
//             ListView.separated(
//               physics: const NeverScrollableScrollPhysics(),
//               shrinkWrap: true,
//               itemCount: _filtered.length,
//               separatorBuilder: (_, __) => const SizedBox(height: 12),
//               itemBuilder: (context, i) {
//                 final p = _filtered[i];
//               return _PlayerRow(player: p, team: team, onAdded: () {
//                 Get.snackbar('Added', '${p.name} added to team');
//                 setState(() {});
//               });
//               },
//             ),
//             const SizedBox(height: 80),
//           ],
//         ),
//       )),
//     );
//   }

//   // Pitch preview moved to dedicated TeamPreviewScreen
// }

// class _PlayerRow extends StatelessWidget {
//   final PlayerModel player;
//   final TeamController team;
//   final VoidCallback? onAdded;
//   const _PlayerRow({required this.player, required this.team, this.onAdded});

//   @override
//   Widget build(BuildContext context) {
//     final isInTeam = team.isInTeam(player.id);
//     return Container(
//       decoration: BoxDecoration(
//         color: AppTheme.surfaceSoft,
//         borderRadius: BorderRadius.circular(16),
//         border: Border.all(color: Colors.black12),
//       ),
//       padding: const EdgeInsets.all(12),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.center,
//         children: [
//           ClipRRect(
//             borderRadius: BorderRadius.circular(12),
//             child: Container(
//               width: 72,
//               height: 72,
//               color: AppTheme.accentColor.withOpacity(0.08),
//               child: const Icon(Icons.person, size: 36),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(player.name, style: Theme.of(context).textTheme.titleMedium),
//                 const SizedBox(height: 2),
//                 Text('${player.position} • ${player.teamCode} • ${player.countryCode}', style: TextStyle(color: AppTheme.textSecondary)),
//                 const SizedBox(height: 6),
//                 Row(
//                   children: [
//                     Container(
//                       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//                       decoration: BoxDecoration(
//                         color: AppTheme.accentColor.withOpacity(0.08),
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                       child: Text('\u0024${player.priceMillions.toStringAsFixed(1)}m'),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 8),
//                 OutlinedButton(
//                   onPressed: () {},
//                   child: const Text('View statistics'),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 12),
//           ElevatedButton.icon(
//             onPressed: isInTeam
//                 ? null
//                 : () {
//                     team.addPlayer(player);
//                     if (onAdded != null) onAdded!();
//                   },
//             icon: const Icon(Icons.add),
//             label: Text(isInTeam ? 'Added' : 'Add'),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _PosFilter extends StatelessWidget {
//   final String value;
//   final ValueChanged<String> onChanged;
//   const _PosFilter({required this.value, required this.onChanged});

//   @override
//   Widget build(BuildContext context) {
//     final options = const ['All', 'Guard', 'Forward', 'Midfielder', 'Defender', 'Goalkeeper'];
//     return DropdownButtonHideUnderline(
//       child: Container(
//         decoration: BoxDecoration(
//           color: AppTheme.surfaceSoft,
//           borderRadius: BorderRadius.circular(12),
//           border: Border.all(color: Colors.black12),
//         ),
//         padding: const EdgeInsets.symmetric(horizontal: 8),
//         child: DropdownButton<String>(
//           value: options.contains(value) ? value : 'All',
//           items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
//           onChanged: (v) => v != null ? onChanged(v) : null,
//         ),
//       ),
//     );
//   }
// }

// class _BudgetBar extends StatelessWidget {
//   final TeamController team;
//   const _BudgetBar({required this.team});

//   @override
//   Widget build(BuildContext context) {
//     final used = team.usedBudgetMillions;
//     final total = TeamController.totalBudgetMillions;
//     final remaining = team.remainingBudgetMillions;
//     return Container(
//       width: double.infinity,
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: AppTheme.surfaceSoft,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: Colors.black12),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Text('Budget', style: Theme.of(context).textTheme.titleMedium),
//               Text('\u0024${used.toStringAsFixed(1)}m / \u0024${total.toStringAsFixed(0)}m'),
//             ],
//           ),
//           const SizedBox(height: 8),
//           ClipRRect(
//             borderRadius: BorderRadius.circular(8),
//             child: LinearProgressIndicator(value: team.usedBudgetPercent),
//           ),
//           const SizedBox(height: 6),
//           Text('Remaining: \u0024${remaining.toStringAsFixed(1)}m', style: TextStyle(color: AppTheme.textSecondary)),
//         ],
//       ),
//     );
//   }
// }
