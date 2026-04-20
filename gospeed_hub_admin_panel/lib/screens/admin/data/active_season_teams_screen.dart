import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../services/admin/firestore_admin_service.dart';
import '../../../services/admin/master_data_service.dart';
import '../../../services/toast_service.dart';
import '../../../models/football/master_reference_model.dart';
import '../../../models/football/active_team_model.dart';
import '../../../widgets/admin/document_editor_dialog.dart';

class ActiveSeasonTeamsScreen extends StatefulWidget {
  final VoidCallback onBack;
  const ActiveSeasonTeamsScreen({super.key, required this.onBack});

  @override
  State<ActiveSeasonTeamsScreen> createState() =>
      _ActiveSeasonTeamsScreenState();
}

class _ActiveSeasonTeamsScreenState extends State<ActiveSeasonTeamsScreen> {
  final FirestoreAdminService _firestoreService =
      Get.find<FirestoreAdminService>();
  final MasterDataService _masterService = Get.find<MasterDataService>();
  String _searchQuery = '';
  late Stream<List<Map<String, dynamic>>> _teamsStream;

  @override
  void initState() {
    super.initState();
    _teamsStream = _firestoreService.getActiveTeamsStream();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          _buildHeader(),
          _buildSearchField(),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _teamsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final teams = (snapshot.data ?? []).where((t) {
                  return (t['name'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(_searchQuery.toLowerCase());
                }).toList();

                if (teams.isEmpty) return _buildEmptyState();

                return _buildTeamsList(teams);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onBack,
          ),
          const SizedBox(width: 8),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Manage Season Teams',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'Manage the 20 active teams in the Premier League',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          const Spacer(),
          _buildTeamCountIndicator(),
        ],
      ),
    );
  }

  Widget _buildTeamCountIndicator() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _firestoreService.getActiveTeamsStream(),
      builder: (context, snapshot) {
        final count = snapshot.data?.length ?? 0;
        final isFull = count == 20;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isFull
                ? Colors.green.withOpacity(0.1)
                : Colors.orange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count / 20 Teams',
            style: TextStyle(
              color: isFull ? Colors.green : Colors.orange,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchField() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: TextField(
        onChanged: (val) => setState(() => _searchQuery = val),
        decoration: InputDecoration(
          hintText: 'Search active teams...',
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.grey[50],
        ),
      ),
    );
  }

  Widget _buildTeamsList(List<Map<String, dynamic>> teams) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: teams.length,
      itemBuilder: (context, index) {
        final team = PremierLeagueTeam.fromJson(teams[index]);
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: _buildTeamLogo(team.logoUrl),
            title: Text(
              team.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${team.shortName} • ${team.stadium}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.swap_horiz, color: Colors.orange),
                  onPressed: () => _showReplaceTeamDialog(team),
                  tooltip: 'Replace team',
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                  onPressed: () => _showEditTeamDialog(teams[index]),
                  tooltip: 'Edit details',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTeamLogo(String url) {
    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: url.isNotEmpty
          ? Image.network(
              url,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.shield, color: Colors.grey),
            )
          : const Icon(Icons.shield, color: Colors.grey),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shield_outlined, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isEmpty
                ? 'No teams added to the active season yet.'
                : 'No teams match "$_searchQuery"',
            style: TextStyle(color: Colors.grey[600], fontSize: 16),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey[200],
              foregroundColor: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  void _showReplaceTeamDialog(PremierLeagueTeam oldTeam) {
    Get.dialog(
      _AddTeamFromReferenceDialog(
        onTeamSelected: (newMasterTeam) async {
          final confirmed = await Get.dialog<bool>(
            AlertDialog(
              title: const Text('Confirm Team Swap'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Replace ${oldTeam.name} with ${newMasterTeam.name}?'),
                  const SizedBox(height: 12),
                  Text(
                    'IMPORTANT: All players currently assigned to ${oldTeam.name} will be removed from the active season.',
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Get.back(result: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Replace Team'),
                ),
              ],
            ),
          );

          if (confirmed == true) {
            // Show logical progress indicator
            Get.dialog(
              const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.orange),
                        SizedBox(height: 20),
                        Text(
                          'Team replacement is in progress',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'This may take a moment.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              barrierDismissible: false,
            );

            try {
              final result = await _masterService.replaceTeam(
                int.parse(oldTeam.id),
                newMasterTeam.id,
              );
              
              Get.back(); // Dismiss loading dialog

              if (result['success'] == true) {
                ToastService.showSuccess(
                  'Replaced ${oldTeam.name} with ${newMasterTeam.name}. ${result['playersRemovedCount']} players removed, ${result['newPlayersCount'] ?? 0} new players seeded.',
                );
                Get.back(); // Dismiss the selection dialog
              }
            } catch (e) {
              Get.back(); // Dismiss loading dialog
              ToastService.showError(e.toString());
            }
          }
        },
      ),
    );
  }

  void _showEditTeamDialog(Map<String, dynamic> teamData) {
    Get.dialog(
      GenericDocumentEditorDialog(
        collection: 'teams',
        documentId: teamData['id'].toString(),
        initialData: teamData,
        title: 'Edit Team: ${teamData['name']}',
      ),
    );
  }
}

class _AddTeamFromReferenceDialog extends StatefulWidget {
  final Function(MasterTeam) onTeamSelected;
  const _AddTeamFromReferenceDialog({required this.onTeamSelected});

  @override
  State<_AddTeamFromReferenceDialog> createState() =>
      _AddTeamFromReferenceDialogState();
}

class _AddTeamFromReferenceDialogState
    extends State<_AddTeamFromReferenceDialog> {
  final MasterDataService _masterService = Get.find<MasterDataService>();
  final TextEditingController _searchController = TextEditingController();
  
  List<MasterTeam> _masterList = [];
  List<MasterTeam> _filteredResults = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
    try {
      final teams = await _masterService.getAllMasterTeams();
      setState(() {
        _masterList = teams;
        _filteredResults = []; // Start empty
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ToastService.showError('Failed to load team data');
    }
  }

  void _filterTeams(String query) {
    if (query.length < 2) {
      setState(() => _filteredResults = []);
      return;
    }

    final filtered = _masterList.where((team) {
      return team.name.toLowerCase().contains(query.toLowerCase());
    }).toList();

    setState(() => _filteredResults = filtered);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Select a Replacement Team',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search English teams (e.g. Arsenal)...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              onChanged: _filterTeams,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('Warming up teams...', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : _buildResultsList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    if (_searchController.text.length < 2) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            const Text('Type to search',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (_filteredResults.isEmpty) {
      return const Center(
        child: Text('No matching teams found ',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      itemCount: _filteredResults.length,
      itemBuilder: (context, index) {
        final team = _filteredResults[index];
        return ListTile(
          leading: Image.network(
            team.logo, 
            width: 32,
            errorBuilder: (_, __, ___) => const Icon(Icons.shield, size: 24),
          ),
          title: Text(team.name, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(team.country),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          onTap: () => widget.onTeamSelected(team),
        );
      },
    );
  }
}
