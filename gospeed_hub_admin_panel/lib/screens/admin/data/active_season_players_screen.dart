import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/firestore_admin_service.dart';
import '../../../services/admin/master_data_service.dart';
import '../../../services/toast_service.dart';
import '../../../models/football/master_reference_model.dart';
import '../../../models/football/active_player_model.dart';
import '../../../widgets/admin/document_editor_dialog.dart';

class ActiveSeasonPlayersScreen extends StatefulWidget {
  final VoidCallback onBack;
  const ActiveSeasonPlayersScreen({super.key, required this.onBack});

  @override
  State<ActiveSeasonPlayersScreen> createState() =>
      _ActiveSeasonPlayersScreenState();
}

class _ActiveSeasonPlayersScreenState extends State<ActiveSeasonPlayersScreen> {
  final FirestoreAdminService _firestoreService =
      Get.find<FirestoreAdminService>();
  final MasterDataService _masterService = Get.find<MasterDataService>();
  String _searchQuery = '';
  String? _selectedTeamId;
  List<Map<String, dynamic>> _activeTeams = [];
  late Stream<List<Map<String, dynamic>>> _playersStream;

  @override
  void initState() {
    super.initState();
    _initStream();
    _loadTeams();
  }

  void _initStream() {
    _playersStream = _firestoreService.getActivePlayersStream(
      teamId: _selectedTeamId,
    );
  }

  Future<void> _loadTeams() async {
    _firestoreService.getActiveTeamsStream().first.then((teams) {
      if (mounted) {
        setState(() => _activeTeams = teams);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          _buildHeader(),
          _buildFilters(),
          Expanded(
            child: Stack(
              children: [
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _playersStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final players = (snapshot.data ?? []).where((p) {
                      return (p['name'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(_searchQuery.toLowerCase());
                    }).toList();

                    if (players.isEmpty) return _buildEmptyState();

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      itemCount: players.length,
                      itemBuilder: (context, index) {
                        final p = PremierLeaguePlayer.fromJson(players[index]);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey[200]!),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundImage:
                                  p.photoUrl != null && p.photoUrl!.isNotEmpty
                                  ? NetworkImage(p.photoUrl!)
                                  : null,
                              child: p.photoUrl == null || p.photoUrl!.isEmpty
                                  ? const Icon(Icons.person)
                                  : null,
                            ),
                            title: Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text('${p.teamName} • ${p.position}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.analytics_outlined,
                                    color: Colors.teal,
                                  ),
                                  onPressed: () => _showPlayerStatsDialog(p),
                                  tooltip: 'Season Statistics',
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: Colors.blue,
                                  ),
                                  onPressed: () =>
                                      _showEditPlayerDialog(players[index]),
                                  tooltip: 'Edit details',
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => _handleRemovePlayer(p),
                                  tooltip: 'Remove from season',
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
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
                'Manage Season Players',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'Assign and reconcile active player rosters',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[100]!)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Constrained Search
              SizedBox(
                width: 350,
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search Player...',
                    prefixIcon: const Icon(Icons.search),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Constrained Team Filter
              SizedBox(
                width: 250,
                child: DropdownButtonFormField<String>(
                  value: _selectedTeamId,
                  isExpanded: true,
                  hint: const Text('All Teams'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All Teams'),
                    ),
                    ..._activeTeams.map(
                      (t) => DropdownMenuItem(
                        value: t['id'].toString(),
                        child: Text(t['name']),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedTeamId = val;
                      _initStream();
                    });
                  },
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
              ),
              const Spacer(),
              // Top-Right Add Button
              ElevatedButton.icon(
                onPressed: _showAddPlayerWorkflow,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text(
                  'Add Player',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_search, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            _selectedTeamId == null
                ? 'Select a team or search for players.'
                : 'No players in this team yet.',
            style: TextStyle(color: Colors.grey[600]),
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

  void _showAddPlayerWorkflow() async {
    // Step 1: Select Team
    final String? teamId = await Get.dialog<String>(
      _SelectTeamForAssignmentDialog(teams: _activeTeams),
    );

    if (teamId == null) return;

    final teamData = _activeTeams.firstWhere(
      (t) => t['id'].toString() == teamId,
    );

    // Step 2: Search Player
    Get.dialog(
      _AddPlayerFromReferenceDialog(
        onManualEntry: () =>
            _openReviewEditor({}, teamId, teamData['name'], isManual: true),
        onPlayerSelected: (masterPlayer) {
          Get.back(); // Close search
          _openReviewEditor(masterPlayer.toJson(), teamId, teamData['name']);
        },
      ),
    );
  }

  void _openReviewEditor(
    Map<String, dynamic> initialData,
    String teamId,
    String teamName, {
    bool isManual = false,
  }) async {
    // Show a loading indicator while fetching the "True Source" schema
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    try {
      // Step 1: Fetch the Dynamic Skeleton (True Source)
      final skeleton = await _masterService.getCollectionSchema('players');

      Get.back(); // Close loading

      // Step 2: Build the complete data model by merging
      final Map<String, dynamic> finalData = Map<String, dynamic>.from(
        skeleton,
      );

      // If manual entry, generate a temporary high-range ID
      if (isManual) {
        finalData['id'] = DateTime.now().millisecondsSinceEpoch;
        finalData['name'] = '';
      }

      // Layer in the search results or existing partial data
      initialData.forEach((key, value) {
        if (value != null) finalData[key] = value;
      });

      // Step 3: Enforce destination integrity and lock it
      finalData['teamId'] = teamId;
      finalData['teamName'] = teamName;

      // Step 4: Open the editor
      Get.dialog(
        GenericDocumentEditorDialog(
          collection: 'players',
          documentId: finalData['id']?.toString() ?? 'new',
          initialData: finalData,
          title: isManual ? 'Create New Player ' : 'Review Player Assignment',
          readonlyFields: const ['teamId', 'teamName', 'id'],
          onSave: (updates, deletions) async {
            try {
              // Commit the assignment using the master service
              await _masterService.assignPlayerToTeam(
                finalData['id'],
                int.parse(teamId),
                manualData: isManual ? finalData : null,
              );

              // Apply any additional manual overrides from the form
              if (updates.isNotEmpty) {
                await _masterService.updateDocument(
                  collection: 'players',
                  id: finalData['id'].toString(),
                  updates: updates,
                );
              }
            } catch (e) {
              rethrow;
            }
          },
        ),
      );
    } catch (e) {
      if (Get.isDialogOpen ?? false) Get.back(); // Close loading if open
      ToastService.showError(
        'Could not fetch player schema: $e. Using fallback.',
      );
      // Fallback logic could go here if server is down
    }
  }

  void _showEditPlayerDialog(Map<String, dynamic> playerData) {
    Get.dialog(
      GenericDocumentEditorDialog(
        collection: 'players',
        documentId: playerData['id'].toString(),
        initialData: playerData,
        title: 'Edit Player: ${playerData['name']}',
      ),
    );
  }

  void _showPlayerStatsDialog(PremierLeaguePlayer player) {
    final statsPath = 'players/${player.id}/statistics';

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          padding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Statistics: ${player.name}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Season: 2025/26',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Get.back(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 32),
              Expanded(
                child: StreamBuilder<Map<String, dynamic>?>(
                  stream: _firestoreService.getPlayerStatisticsStream(
                    player.id,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final stats = snapshot.data;
                    if (stats == null) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'No statistics recorded for this player.',
                              style: TextStyle(color: Colors.grey),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () => _initStats(player.id),
                              child: const Text('Initialize Statistics'),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: ListView(
                            children: stats.entries
                                .where(
                                  (e) =>
                                      e.key != 'id' &&
                                      e.key != 'updatedAt' &&
                                      e.key != 'createdAt',
                                )
                                .map((e) {
                                  return ListTile(
                                    title: Text(e.key.capitalizeFirst!),
                                    trailing: Text(
                                      e.value.toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    dense: true,
                                  );
                                })
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Get.dialog(
                                GenericDocumentEditorDialog(
                                  collection: statsPath,
                                  documentId: '2025_26',
                                  initialData: stats,
                                  title: 'Edit Stats: ${player.name}',
                                  onSave: (updates, deletions) async {
                                    await _masterService.updateDocument(
                                      collection: statsPath,
                                      id: '2025_26',
                                      updates: updates,
                                      deletions: deletions,
                                    );
                                    Get.back(); // Close Editor
                                    Get.back(); // Close Stats List
                                  },
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit),
                            label: const Text('Modify Statistics'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _initStats(String playerId) async {
    try {
      await _masterService.updateDocument(
        collection: 'players/$playerId/statistics',
        id: '2025_26',
        updates: {
          'season': '2025/26',
          'goals': 0,
          'assists': 0,
          'appearances': 0,
        },
      );
      ToastService.showSuccess('Stats initialized.');
    } catch (e) {
      ToastService.showError('Failed to initialize: $e');
    }
  }

  Future<void> _handleRemovePlayer(PremierLeaguePlayer player) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Remove Player'),
        content: Text(
          'Are you sure you want to remove ${player.name} from the active season?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _masterService.removePlayerFromSeason(int.parse(player.id));
        ToastService.showSuccess('${player.name} removed.');
      } catch (e) {
        ToastService.showError(e.toString());
      }
    }
  }
}

class _AddPlayerFromReferenceDialog extends StatefulWidget {
  final Function(MasterPlayer) onPlayerSelected;
  final VoidCallback onManualEntry;
  const _AddPlayerFromReferenceDialog({
    required this.onPlayerSelected,
    required this.onManualEntry,
  });

  @override
  State<_AddPlayerFromReferenceDialog> createState() =>
      _AddPlayerFromReferenceDialogState();
}

class _AddPlayerFromReferenceDialogState
    extends State<_AddPlayerFromReferenceDialog> {
  final MasterDataService _masterService = Get.find<MasterDataService>();
  final TextEditingController _searchController = TextEditingController();

  List<MasterPlayer> _results = [];
  bool _isLoading = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (query.length >= 3) {
        _performSearch(query);
      } else {
        setState(() => _results = []);
      }
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() => _isLoading = true);
    try {
      final players = await _masterService.searchMasterPlayers(query);
      setState(() => _results = players);
    } catch (e) {
      ToastService.showError('Search failed');
    } finally {
      setState(() => _isLoading = false);
    }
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Player',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Search players pool or add manually',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    Get.back(); // Close search
                    widget.onManualEntry();
                  },
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Manual', style: TextStyle(fontSize: 13)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: Colors.blue.withOpacity(0.05),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.close),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search squad members (e.g. Salah)...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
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
                          Text(
                            'Searching players pool...',
                            style: TextStyle(color: Colors.grey),
                          ),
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
    if (_searchController.text.length < 3) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_search, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 12),
            const Text('Type to search', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_rounded, size: 48, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'No matching players found',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'Not in the Players pool? Add them manually.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Get.back(); // Close search
                widget.onManualEntry();
              },
              icon: const Icon(Icons.add),
              label: const Text('Add Manually'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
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

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final p = _results[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[100]!),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey[200],
              backgroundImage: NetworkImage(p.photo),
            ),
            title: Text(
              p.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(p.nationality ?? 'Unknown Nationality'),
            onTap: () => widget.onPlayerSelected(p),
          ),
        );
      },
    );
  }
}

class _SelectTeamForAssignmentDialog extends StatelessWidget {
  final List<Map<String, dynamic>> teams;
  const _SelectTeamForAssignmentDialog({required this.teams});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 500),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Select Destination Team',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Which team are you adding this player to?',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: teams.length,
                itemBuilder: (context, index) {
                  final team = teams[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey[100]!),
                    ),
                    child: ListTile(
                      leading: Image.network(
                        team['logoUrl'] ?? '',
                        width: 32,
                        errorBuilder: (_, __, ___) => const Icon(Icons.shield),
                      ),
                      title: Text(
                        team['name'] ?? 'Unknown',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () => Get.back(result: team['id']?.toString()),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
