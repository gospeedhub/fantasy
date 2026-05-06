import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../controllers/admin/knockout_manager_controller.dart';
import '../../../models/football/knockout_match_model.dart';
import '../../../models/football/knockout_team_model.dart';
import '../../../services/admin/knockout_admin_service.dart';
import '../../../services/toast_service.dart';

class KnockoutManagerScreen extends StatelessWidget {
  const KnockoutManagerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(KnockoutManagerController());

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'FIFA World Cup 2026 Knockout Manager',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.group), text: 'Teams'),
              Tab(icon: Icon(Icons.account_tree), text: 'Bracket'),
            ],
          ),
          actions: [
            IconButton(
              onPressed: () => controller.refreshData(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          return TabBarView(
            children: [
              _TeamsTab(controller: controller),
              _BracketTab(controller: controller),
            ],
          );
        }),
      ),
    );
  }
}

class _TeamsTab extends StatelessWidget {
  final KnockoutManagerController controller;
  const _TeamsTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: () => _showAddTeamDialog(context),
            label: const Text('Add Team'),
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.teams.isEmpty) {
              return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.group_outlined, size: 80, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        'No Teams Added Yet',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Start by adding teams for the FIFA 2026 Knockout.',
                        style: GoogleFonts.poppins(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      OutlinedButton.icon(
                        onPressed: () => _showAddTeamDialog(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Your First Team'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                );
            } else {
              return ListView.builder(
                  itemCount: controller.teams.length,
                  itemBuilder: (context, index) {
                    final team = controller.teams[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.shade100,
                        backgroundImage: team.flagUrl.isNotEmpty ? NetworkImage(team.flagUrl) : null,
                        child: team.flagUrl.isEmpty ? Icon(Icons.shield_outlined, color: Colors.grey.shade400) : null,
                      ),
                      title: Text(team.name, style: GoogleFonts.poppins(fontWeight: FontWeight.w500)),
                      subtitle: Text(team.id),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                            onPressed: () => _showEditTeamDialog(context, team),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => _confirmDeleteTeam(context, team),
                          ),
                        ],
                      ),
                    );
                  },
                );
            }
          }),
        ),
      ],
    );
  }

  void _confirmDeleteTeam(BuildContext context, KnockoutTeam team) {
    Get.defaultDialog(
      title: 'Delete Team',
      middleText: 'Are you sure you want to delete ${team.name}? This will remove them from ALL matches they are currently in.',
      onConfirm: () async {
        Get.back();
        await controller.deleteTeam(team.id);
      },
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: Colors.red,
    );
  }

  void _showEditTeamDialog(BuildContext context, KnockoutTeam team) {
    final nameController = TextEditingController(text: team.name);
    final codeController = TextEditingController(text: team.code);
    final urlController = TextEditingController(text: team.flagUrl);
    final formKey = GlobalKey<FormState>();

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Edit Team',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueGrey.shade900,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Team Name',
                      hintText: 'e.g. Argentina',
                      prefixIcon: const Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) => value == null || value.isEmpty ? 'Please enter team name' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: codeController,
                    decoration: InputDecoration(
                      labelText: 'Team Code',
                      hintText: 'e.g. ARG',
                      prefixIcon: const Icon(Icons.code),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Please enter team code';
                      if (value.length < 2 || value.length > 4) return 'Code should be 2-4 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: urlController,
                    decoration: InputDecoration(
                      labelText: 'Badge/Flag URL',
                      hintText: 'https://...',
                      prefixIcon: const Icon(Icons.link),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value != null && value.isNotEmpty && !value.startsWith('http')) {
                        return 'Please enter a valid URL';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Get.back(),
                        child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1), // Deep Blue
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          if (formKey.currentState!.validate()) {
                            controller.updateTeam(team.copyWith(
                              name: nameController.text.trim(),
                              code: codeController.text.trim().toUpperCase(),
                              flagUrl: urlController.text.trim(),
                            ));
                            Get.back();
                          }
                        },
                        child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showAddTeamDialog(BuildContext context) {
    final nameController = TextEditingController();
    final codeController = TextEditingController();
    final urlController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add New Team',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueGrey.shade900,
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Team Name',
                    hintText: 'e.g. Argentina',
                    prefixIcon: const Icon(Icons.flag_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: (value) => value == null || value.isEmpty ? 'Please enter team name' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: codeController,
                  decoration: InputDecoration(
                    labelText: 'Team Code',
                    hintText: 'e.g. ARG',
                    prefixIcon: const Icon(Icons.code),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Please enter team code';
                    if (value.length < 2 || value.length > 4) return 'Code should be 2-4 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: urlController,
                  decoration: InputDecoration(
                    labelText: 'Badge/Flag URL',
                    hintText: 'https://...',
                    prefixIcon: const Icon(Icons.link),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  validator: (value) {
                    if (value != null && value.isNotEmpty && !value.startsWith('http')) {
                      return 'Please enter a valid URL';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Get.back(),
                      child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D47A1), // Deep Blue
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (formKey.currentState!.validate()) {
                          controller.addTeam(
                            nameController.text.trim(), 
                            codeController.text.trim(), 
                            urlController.text.trim(),
                          );
                          Get.back();
                        }
                      },
                      child: const Text('Add Team', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

class _BracketTab extends StatelessWidget {
  final KnockoutManagerController controller;
  const _BracketTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    final rounds = [
      BracketRound.r32,
      BracketRound.r16,
      BracketRound.qf,
      BracketRound.sf,
      BracketRound.finalMatch,
    ];

    return Obx(() => ListView(
          children: rounds.map((round) {
            final roundMatches = controller.matches.where((m) => m.round == round).toList();
            return ExpansionTile(
              initiallyExpanded: round == BracketRound.r32,
              title: Text(_formatRoundName(round), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.blueGrey.shade900)),
              children: roundMatches.map((match) => _MatchListTile(match: match, controller: controller)).toList(),
            );
          }).toList(),
        ));
  }

  String _formatRoundName(BracketRound round) {
    switch (round) {
      case BracketRound.r32: return 'Round 32';
      case BracketRound.r16: return 'Round 16';
      case BracketRound.qf: return 'Quarter Finals';
      case BracketRound.sf: return 'Semi Finals';
      case BracketRound.finalMatch: return 'Final';
      case BracketRound.thirdPlace: return 'Third Place';
      default: return round.toString().split('.').last.toUpperCase();
    }
  }
}

class _MatchListTile extends StatelessWidget {
  final KnockoutMatch match;
  final KnockoutManagerController controller;
  const _MatchListTile({required this.match, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 3,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blueGrey.shade50,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _getMatchDisplayName(match),
                  style: GoogleFonts.poppins(
                    fontSize: 12, 
                    fontWeight: FontWeight.bold, 
                    color: Colors.blueGrey.shade700
                  ),
                ),
                if (match.winnerId != null)
                  GestureDetector(
                    onTap: () => controller.clearWinner(match),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade600, 
                        borderRadius: BorderRadius.circular(20)
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.emoji_events, size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            'WINNER SET', 
                            style: GoogleFonts.poppins(
                              color: Colors.white, 
                              fontSize: 10, 
                              fontWeight: FontWeight.bold
                            )
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.close, size: 12, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _TeamSelector(
                        label: 'TEAM 1',
                        selectedTeam: match.team1,
                        teams: controller.getAvailableTeams(match.round, match.team1?.id),
                        onSelected: (team) => controller.updateMatch(match.copyWith(team1: team)),
                        onClear: () => controller.updateMatch(match.copyWith(clearTeam1: true)),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('VS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
                    ),
                    Expanded(
                      child: _TeamSelector(
                        label: 'TEAM 2',
                        selectedTeam: match.team2,
                        teams: controller.getAvailableTeams(match.round, match.team2?.id),
                        onSelected: (team) => controller.updateMatch(match.copyWith(team2: team)),
                        onClear: () => controller.updateMatch(match.copyWith(clearTeam2: true)),
                      ),
                    ),
                  ],
                ),
                if (match.team1 != null && match.team2 != null) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.emoji_events_outlined, size: 14, color: Colors.blueGrey.shade400),
                      const SizedBox(width: 6),
                      Text(
                        'SELECT MATCH WINNER',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.blueGrey.shade600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _WinnerButton(
                          team: match.team1!,
                          isSelected: match.winnerId == match.team1!.id,
                          onPressed: () {
                            if (match.winnerId == match.team1!.id) {
                              controller.updateMatch(match.copyWith(clearWinner: true));
                            } else {
                              controller.updateMatch(match.copyWith(winnerId: match.team1!.id));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _WinnerButton(
                          team: match.team2!,
                          isSelected: match.winnerId == match.team2!.id,
                          onPressed: () {
                            if (match.winnerId == match.team2!.id) {
                              controller.updateMatch(match.copyWith(clearWinner: true));
                            } else {
                              controller.updateMatch(match.copyWith(winnerId: match.team2!.id));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getMatchDisplayName(KnockoutMatch match) {
    // Extract match number from ID like 'r32_m1'
    final parts = match.id.split('_m');
    if (parts.length == 2) {
      return 'MATCH ${parts[1]}';
    }
    return match.id.toUpperCase();
  }
}

class _WinnerButton extends StatelessWidget {
  final KnockoutTeam team;
  final bool isSelected;
  final VoidCallback onPressed;

  const _WinnerButton({required this.team, required this.isSelected, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: isSelected ? Colors.green.shade600 : null,
        foregroundColor: isSelected ? Colors.white : Colors.green.shade700,
        side: BorderSide(color: Colors.green.shade600),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isSelected) ...[
            const Icon(Icons.check_circle, size: 16, color: Colors.white),
            const SizedBox(width: 8),
          ],
          Text(
            team.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _TeamSelector extends StatelessWidget {
  final String label;
  final KnockoutTeam? selectedTeam;
  final List<KnockoutTeam> teams;
  final Function(KnockoutTeam) onSelected;
  final VoidCallback onClear;

  const _TeamSelector({
    required this.label,
    required this.selectedTeam,
    required this.teams,
    required this.onSelected,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (selectedTeam != null) ...[
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.grey.shade100,
            backgroundImage: selectedTeam!.flagUrl.isNotEmpty ? NetworkImage(selectedTeam!.flagUrl) : null,
            child: selectedTeam!.flagUrl.isEmpty ? Icon(Icons.shield_outlined, color: Colors.grey.shade400) : null,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  selectedTeam!.name,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close, size: 12, color: Colors.red.shade700),
                ),
              ),
            ],
          ),
        ]
 else
          const CircleAvatar(
            radius: 24,
            backgroundColor: Colors.black12,
            child: Icon(Icons.add, color: Colors.grey),
          ),
        const SizedBox(height: 4),
        if (teams.isEmpty)
          Column(
            children: [
              GestureDetector(
                onTap: () {
                  ToastService.showWarning('No teams are available to assign. Please add more teams in the "Teams" tab.');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'No teams left',
                    style: GoogleFonts.poppins(fontSize: 10, color: Colors.amber.shade900, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  DefaultTabController.of(context).animateTo(0);
                },
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0)),
                child: const Text('Add Team', style: TextStyle(fontSize: 10, color: Colors.blue)),
              ),
            ],
          )
        else
          DropdownButton<KnockoutTeam>(
            hint: Text(selectedTeam == null ? 'Assign' : 'Change', style: const TextStyle(fontSize: 10)),
            underline: const SizedBox(),
            icon: const Icon(Icons.arrow_drop_down, size: 16),
            onChanged: (team) {
              if (team != null) onSelected(team);
            },
            items: teams
                .map((team) => DropdownMenuItem(
                      value: team,
                      child: Text(team.name, style: const TextStyle(fontSize: 12)),
                    ))
                .toList(),
          ),
      ],
    );
  }
}
