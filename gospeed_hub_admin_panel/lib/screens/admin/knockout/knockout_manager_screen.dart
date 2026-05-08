import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../controllers/admin/knockout_manager_controller.dart';
import '../../../models/football/knockout_match_model.dart';
import '../../../models/football/knockout_team_model.dart';
import '../../../services/admin/knockout_admin_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/fifa_teams_data.dart';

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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () => _showAddTeamDialog(context),
              label: const Text('Add Team'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.teams.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.group_outlined,
                      size: 80,
                      color: Colors.grey.shade300,
                    ),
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
                    ElevatedButton.icon(
                      onPressed: () => controller.seedTeams(),
                      label: const Text('Add Official 48 Teams Automatically'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _showAddTeamDialog(context),
                      label: const Text('Add Manual Team'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            } else {
              return ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: controller.teams.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, indent: 72),
                itemBuilder: (context, index) {
                  final team = controller.teams[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey.shade100,
                        backgroundImage: team.flagUrl.isNotEmpty
                            ? NetworkImage(team.flagUrl)
                            : null,
                        child: team.flagUrl.isEmpty
                            ? Icon(
                                Icons.shield_outlined,
                                color: Colors.grey.shade400,
                                size: 20,
                              )
                            : null,
                      ),
                      title: Text(
                        team.name,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Colors.blueGrey.shade900,
                        ),
                      ),
                      subtitle: Text(
                        team.code,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.blueGrey.shade400,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: Colors.blueGrey,
                              size: 18,
                            ),
                            onPressed: () => _showEditTeamDialog(context, team),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Edit',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 18,
                            ),
                            onPressed: () => _confirmDeleteTeam(context, team),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Delete',
                          ),
                        ],
                      ),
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
      middleText:
          'Are you sure you want to delete ${team.name}? This will remove them from ALL matches they are currently in.',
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
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Please enter team name'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: codeController,
                    decoration: InputDecoration(
                      labelText: 'Team Code',
                      hintText: 'e.g. ARG',
                      prefixIcon: const Icon(Icons.code),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty)
                        return 'Please enter team code';
                      if (value.length < 2 || value.length > 4)
                        return 'Code should be 2-4 characters';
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
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value != null &&
                          value.isNotEmpty &&
                          !value.startsWith('http')) {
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
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1), // Deep Blue
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () {
                          if (formKey.currentState!.validate()) {
                            controller.updateTeam(
                              team.copyWith(
                                name: nameController.text.trim(),
                                code: codeController.text.trim().toUpperCase(),
                                flagUrl: urlController.text.trim(),
                              ),
                            );
                            Get.back();
                          }
                        },
                        child: const Text(
                          'Save Changes',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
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
                  Autocomplete<FifaTeamData>(
                    displayStringForOption: (option) => option.name,
                    optionsBuilder: (TextEditingValue textEditingValue) {
                      if (textEditingValue.text.isEmpty)
                        return const Iterable<FifaTeamData>.empty();
                      return FifaTeamData.allTeams.where(
                        (team) => team.name.toLowerCase().contains(
                          textEditingValue.text.toLowerCase(),
                        ),
                      );
                    },
                    onSelected: (FifaTeamData selection) {
                      nameController.text = selection.name;
                      codeController.text = selection.code;
                      urlController.text = selection.flagUrl;
                    },
                    fieldViewBuilder:
                        (context, controller, focusNode, onFieldSubmitted) {
                          // Sync our external controller with the internal one
                          controller.addListener(() {
                            nameController.text = controller.text;
                          });
                          return TextFormField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              labelText: 'Search/Enter Team Name',
                              hintText: 'e.g. Argentina',
                              prefixIcon: const Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'Please enter team name'
                                : null,
                          );
                        },
                    optionsViewBuilder: (context, onSelected, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxHeight: 300,
                              maxWidth: 450,
                            ),
                            child: ListView.separated(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final option = options.elementAt(index);
                                return ListTile(
                                  leading: Image.network(
                                    option.flagUrl,
                                    width: 30,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.flag),
                                  ),
                                  title: Text(
                                    option.name,
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: Text(
                                    option.code,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onTap: () => onSelected(option),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: codeController,
                    decoration: InputDecoration(
                      labelText: 'Team Code',
                      hintText: 'e.g. ARG',
                      prefixIcon: const Icon(Icons.code),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty)
                        return 'Please enter team code';
                      if (value.length < 2 || value.length > 4)
                        return 'Code should be 2-4 characters';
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
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                    validator: (value) {
                      if (value != null &&
                          value.isNotEmpty &&
                          !value.startsWith('http')) {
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
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1), // Deep Blue
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                        child: const Text(
                          'Add Team',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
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

    return Obx(() {
      // Force dependencies at the top level
      if (controller.isLoading.value)
        return const Center(child: CircularProgressIndicator());
      if (controller.matches.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.account_tree_outlined,
                size: 80,
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 16),
              Text(
                'Bracket Not Initialized',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.blueGrey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Start the FIFA 2026 Tournament by generating the bracket slots.',
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => _showInitConfirmation(context),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('GENERATE TOURNAMENT BRACKET'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return ListView.separated(
        controller: controller.scrollController,
        padding: const EdgeInsets.all(16.0),
        itemCount: rounds.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final round = rounds[index];
          final roundMatches = controller.matches
              .where((m) => m.round == round)
              .toList();
          return Card(
            key: controller.getRoundKey(round),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Obx(() {
              final isExpanded = controller.expandedRounds[round] ?? false;
              return ExpansionTile(
                key: PageStorageKey('round_${round.name}'),
                controller: controller.getExpansionController(round),
                initiallyExpanded: isExpanded,
                onExpansionChanged: (val) =>
                    controller.setRoundExpanded(round, val),
                title: Text(
                  _formatRoundName(round),
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueGrey.shade900,
                  ),
                ),
                children: roundMatches
                    .map(
                      (match) =>
                          _MatchListTile(match: match, controller: controller),
                    )
                    .toList(),
              );
            }),
          );
        },
      );
    });
  }

  void _showInitConfirmation(BuildContext context) {
    Get.dialog(
      AlertDialog(
        title: Text(
          'Initialize Tournament?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'This will generate all match slots for the FIFA 2026 Knockout stage. '
          'This should only be done once at the start of the tournament.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () {
              Get.back();
              controller.manualInitialize();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
            ),
            child: const Text('GENERATE NOW'),
          ),
        ],
      ),
    );
  }

  String _formatRoundName(BracketRound round) {
    switch (round) {
      case BracketRound.r32:
        return 'Round 32';
      case BracketRound.r16:
        return 'Round 16';
      case BracketRound.qf:
        return 'Quarter Finals';
      case BracketRound.sf:
        return 'Semi Finals';
      case BracketRound.finalMatch:
        return 'Final';
      case BracketRound.thirdPlace:
        return 'Third Place';
      default:
        return round.toString().split('.').last.toUpperCase();
    }
  }
}

class _MatchListTile extends StatefulWidget {
  final KnockoutMatch match;
  final KnockoutManagerController controller;
  const _MatchListTile({required this.match, required this.controller});

  @override
  State<_MatchListTile> createState() => _MatchListTileState();
}

class _MatchListTileState extends State<_MatchListTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late Animation<Color?> _flashAnimation;
  Worker? _highlightWorker;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _flashAnimation = ColorTween(
      begin: Colors.amber.shade200,
      end: Colors.white,
    ).animate(CurvedAnimation(parent: _flashController, curve: Curves.easeOut));

    // Start at end position so default color is white
    _flashController.value = 1.0;

    // Listen for highlight changes
    _highlightWorker = ever(widget.controller.highlightedMatchId, (String? id) {
      if (id == widget.match.id) {
        _flashController.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _highlightWorker?.dispose();
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _flashAnimation,
      builder: (context, child) {
        return Container(
          key: widget.controller.getMatchKey(widget.match.id),
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          decoration: BoxDecoration(
            color: _flashAnimation.value ?? Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: child,
        );
      },
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.blueGrey.shade50.withOpacity(0.3),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.blue.shade800,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getMatchDisplayName(widget.match),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.blueGrey.shade800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                if (widget.match.winnerId != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.green.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 10,
                          color: Colors.green.shade700,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'COMPLETED',
                          style: GoogleFonts.poppins(
                            color: Colors.green.shade700,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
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
                        selectedTeam: widget.match.team1,
                        teams: widget.controller.getAvailableTeams(
                          widget.match,
                          true,
                        ),
                        round: widget.match.round,
                        onGoToPrev: () {
                          if (widget.match.round == BracketRound.r32) {
                            DefaultTabController.of(context).animateTo(0);
                          } else {
                            final source = widget.controller.findSourceMatch(
                              widget.match.id,
                              true,
                            );

                            if (source != null) {
                              widget.controller.navigateToMatch(
                                source.id,
                                source.round,
                              );
                            } else {
                              ToastService.showInfo(
                                'Source match not found. Ensure the bracket is initialized.',
                              );
                            }
                          }
                        },
                        onSelected: (team) => widget.controller.updateMatch(
                          widget.match.copyWith(team1: team),
                          manualAssignTeam: team,
                          isSlot1: true,
                        ),
                        onClear: () => widget.controller.updateMatch(
                          widget.match.copyWith(clearTeam1: true),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _TeamSelector(
                        label: 'TEAM 2',
                        selectedTeam: widget.match.team2,
                        teams: widget.controller.getAvailableTeams(
                          widget.match,
                          false,
                        ),
                        round: widget.match.round,
                        onGoToPrev: () {
                          if (widget.match.round == BracketRound.r32) {
                            DefaultTabController.of(context).animateTo(0);
                          } else {
                            final source = widget.controller.findSourceMatch(
                              widget.match.id,
                              false,
                            );

                            if (source != null) {
                              widget.controller.navigateToMatch(
                                source.id,
                                source.round,
                              );
                            } else {
                              ToastService.showInfo(
                                'Source match not found. Ensure the bracket is initialized.',
                              );
                            }
                          }
                        },
                        onSelected: (team) => widget.controller.updateMatch(
                          widget.match.copyWith(team2: team),
                          manualAssignTeam: team,
                          isSlot1: false,
                        ),
                        onClear: () => widget.controller.updateMatch(
                          widget.match.copyWith(clearTeam2: true),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.match.team1 != null &&
                    widget.match.team2 != null) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.emoji_events_outlined,
                        size: 12,
                        color: Colors.blueGrey.shade400,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Select Winner for Match ${widget.match.positionIndex}',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.blueGrey.shade700,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 36,
                        child: _WinnerButton(
                          team: widget.match.team1!,
                          isSelected:
                              widget.match.winnerId == widget.match.team1!.id,
                          onPressed: () {
                            if (widget.match.winnerId ==
                                widget.match.team1!.id) {
                              widget.controller.updateMatch(
                                widget.match.copyWith(clearWinner: true),
                              );
                            } else {
                              widget.controller.updateMatch(
                                widget.match.copyWith(
                                  winnerId: widget.match.team1!.id,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 140,
                        height: 36,
                        child: _WinnerButton(
                          team: widget.match.team2!,
                          isSelected:
                              widget.match.winnerId == widget.match.team2!.id,
                          onPressed: () {
                            if (widget.match.winnerId ==
                                widget.match.team2!.id) {
                              widget.controller.updateMatch(
                                widget.match.copyWith(clearWinner: true),
                              );
                            } else {
                              widget.controller.updateMatch(
                                widget.match.copyWith(
                                  winnerId: widget.match.team2!.id,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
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

  const _WinnerButton({
    required this.team,
    required this.isSelected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? Colors.green.shade600 : Colors.white,
        foregroundColor: isSelected ? Colors.white : Colors.blueGrey.shade700,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        side: BorderSide(
          color: isSelected ? Colors.green.shade700 : Colors.grey.shade300,
          width: 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isSelected) ...[
            const Icon(Icons.check_circle, size: 12, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              team.name,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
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
  final VoidCallback onGoToPrev;
  final BracketRound round;

  const _TeamSelector({
    required this.label,
    required this.selectedTeam,
    required this.teams,
    required this.onSelected,
    required this.onClear,
    required this.onGoToPrev,
    required this.round,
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
            backgroundImage: selectedTeam!.flagUrl.isNotEmpty
                ? NetworkImage(selectedTeam!.flagUrl)
                : null,
            child: selectedTeam!.flagUrl.isEmpty
                ? Icon(Icons.shield_outlined, color: Colors.grey.shade400)
                : null,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  selectedTeam!.name,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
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
                  child: Icon(
                    Icons.close,
                    size: 12,
                    color: Colors.red.shade700,
                  ),
                ),
              ),
            ],
          ),
        ] else
          const CircleAvatar(
            radius: 24,
            backgroundColor: Colors.black12,
            child: Icon(Icons.add, color: Colors.grey),
          ),
        const SizedBox(height: 4),
        if (teams.isEmpty && selectedTeam == null)
          Column(
            children: [
              GestureDetector(
                onTap: () {
                  if (round == BracketRound.r32) {
                    ToastService.showWarning(
                      'No teams are available to assign. Please add more teams in the "Teams" tab.',
                    );
                  } else {
                    ToastService.showInfo(
                      'The previous round matches feeding this slot are not yet completed.',
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    round == BracketRound.r32
                        ? 'No teams left'
                        : 'Pending prev. round',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              TextButton(
                onPressed: onGoToPrev,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                ),
                child: Text(
                  round == BracketRound.r32 ? 'Add Team' : 'Go to Source Match',
                  style: const TextStyle(fontSize: 10, color: Colors.blue),
                ),
              ),
            ],
          )
        else if (selectedTeam == null)
          DropdownButton<KnockoutTeam>(
            isDense: true,
            alignment: Alignment.center,
            hint: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  selectedTeam == null ? 'Assign' : 'Change',
                  style: const TextStyle(fontSize: 12),
                ),
                const Icon(Icons.arrow_drop_down, size: 16),
              ],
            ),
            underline: const SizedBox(),
            icon: const SizedBox.shrink(),
            onChanged: (team) {
              if (team != null) onSelected(team);
            },
            items: teams
                .map(
                  (team) => DropdownMenuItem(
                    value: team,
                    child: Text(
                      team.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}
