import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/master_data_service.dart';
import '../../../services/toast_service.dart';
import '../../../widgets/admin/document_editor_dialog.dart';
import '../../../models/football/active_team_model.dart';

class ActiveSeasonFixturesScreen extends StatefulWidget {
  final VoidCallback onBack;
  const ActiveSeasonFixturesScreen({super.key, required this.onBack});

  @override
  State<ActiveSeasonFixturesScreen> createState() => _ActiveSeasonFixturesScreenState();
}

class _ActiveSeasonFixturesScreenState extends State<ActiveSeasonFixturesScreen> {
  final MasterDataService _masterService = Get.find<MasterDataService>();
  
  int _selectedGameweek = 1;
  List<Map<String, dynamic>> _fixtures = [];
  bool _isLoading = true;
  String? _fixtureSchemaPath;

  @override
  void initState() {
    super.initState();
    _loadCurrentGameweek();
    _loadSchemaPath();
  }

  Future<void> _loadCurrentGameweek() async {
    // Usually we would fetch the actual current GW from a service, 
    // for now we'll default to 1 and let user switch.
    _loadFixtures(1);
  }

  Future<void> _loadSchemaPath() async {
    try {
      _fixtureSchemaPath = await _masterService.getFixturesSchemaPath();
    } catch (e) {
      print('Error loading schema path: $e');
    }
  }

  Future<void> _loadFixtures(int week) async {
    setState(() {
      _isLoading = true;
      _selectedGameweek = week;
    });

    try {
      final fixtures = await _masterService.getFixturesByGameweek(week);
      setState(() {
        _fixtures = fixtures;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ToastService.showError('Failed to load fixtures: $e');
    }
  }

  Future<bool> _confirmAction(String title, String message) async {
    return await Get.dialog<bool>(
      AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentColor, foregroundColor: Colors.white),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ?? false;
  }

  void _openEditDialog(Map<String, dynamic> fixture) async {
    if (_fixtureSchemaPath == null) {
      await _loadSchemaPath();
    }

    Get.dialog(
      GenericDocumentEditorDialog(
        collection: _fixtureSchemaPath!,
        documentId: fixture['id'].toString(),
        initialData: fixture,
        title: 'Edit Fixture ${fixture['id']}',
        readonlyFields: const ['id', 'matchId', 'homeTeamId', 'awayTeamId'],
        onSave: (updates, deletions) async {
          final confirmed = await _confirmAction(
            'Confirm Update',
            'Are you sure you want to update fixture ${fixture['id']}? This will affect prediction locks and results.'
          );
          
          if (confirmed) {
            await _masterService.updateDocument(
              collection: _fixtureSchemaPath!,
              id: fixture['id'].toString(),
              updates: updates,
            );
            
            // Update local state silently to avoid full screen reload
            if (mounted) {
              setState(() {
                final index = _fixtures.indexWhere((f) => 
                  f['id'].toString() == fixture['id'].toString()
                );
                if (index != -1) {
                  // Apply changes to the local map
                  _fixtures[index] = { ..._fixtures[index], ...updates };
                }
              });
              ToastService.showSuccess('Fixture updated successfully');
            }
          }
        },
      ),
    );
  }

  void _handleDeleteFixture(Map<String, dynamic> fixture) async {
    final fixtureId = fixture['id'].toString();
    final confirmed = await _confirmAction(
      'Delete Fixture',
      'Are you sure you want to delete fixture $fixtureId (${fixture['homeTeamName']} vs ${fixture['awayTeamName']})? This action cannot be undone and may affect active user predictions.'
    );

    if (confirmed) {
      if (_fixtureSchemaPath == null) {
        await _loadSchemaPath();
      }

      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
        barrierColor: Colors.black12,
      );

      try {
        await _masterService.deleteDocument(
          collection: _fixtureSchemaPath!,
          id: fixtureId,
        );

        Get.back(); // Close loading

        if (mounted) {
          setState(() {
            _fixtures.removeWhere((f) => f['id'].toString() == fixtureId);
          });
          ToastService.showSuccess('Fixture deleted successfully');
        }
      } catch (e) {
        Get.back(); // Close loading
        ToastService.showError('Failed to delete fixture: $e');
      }
    }
  }

  Future<Map<String, PremierLeagueTeam>?> _showTeamSelectionDialog() async {
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.1),
    );
    
    try {
      final teams = await _masterService.getActiveSeasonTeams();
      Get.back(); // Close loading

      if (teams.isEmpty) {
        ToastService.showError('No active teams found. Please add teams to the season first.');
        return null;
      }

      PremierLeagueTeam? selectedHome;
      PremierLeagueTeam? selectedAway;

      return await Get.dialog<Map<String, PremierLeagueTeam>>(
        StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('New Fixture: Select Teams', style: TextStyle(fontWeight: FontWeight.bold)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Select teams from the active season pool to ensure correct linking.', 
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<PremierLeagueTeam>(
                    decoration: const InputDecoration(labelText: 'Home Team', border: OutlineInputBorder()),
                    value: selectedHome,
                    items: teams.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
                    onChanged: (val) => setState(() => selectedHome = val),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<PremierLeagueTeam>(
                    decoration: const InputDecoration(labelText: 'Away Team', border: OutlineInputBorder()),
                    value: selectedAway,
                    items: teams.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
                    onChanged: (val) => setState(() => selectedAway = val),
                  ),
                  if (selectedHome != null && selectedHome == selectedAway)
                    const Padding(
                      padding: EdgeInsets.only(top: 8.0),
                      child: Text('Home and Away teams must be different', style: TextStyle(color: Colors.red, fontSize: 12)),
                    ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: (selectedHome != null && selectedAway != null && selectedHome != selectedAway)
                      ? () => Get.back(result: {'home': selectedHome!, 'away': selectedAway!})
                      : null,
                  style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentColor, foregroundColor: Colors.white),
                  child: const Text('Continue'),
                ),
              ],
            );
          }
        ),
      );
    } catch (e) {
      Get.back();
      ToastService.showError('Failed to load active teams: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _showManualFixtureDetailsDialog(PremierLeagueTeam home, PremierLeagueTeam away) async {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 7));
    TimeOfDay selectedTime = const TimeOfDay(hour: 15, minute: 0);
    final TextEditingController venueController = TextEditingController(text: home.stadium);
    final TextEditingController refereeController = TextEditingController();

    return await Get.dialog<Map<String, dynamic>>(
      StatefulBuilder(
        builder: (context, setState) {
          final DateTime combined = DateTime(
            selectedDate.year, selectedDate.month, selectedDate.day,
            selectedTime.hour, selectedTime.minute,
          );

          return AlertDialog(
            title: const Text('Match Details', style: TextStyle(fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('Kickoff Date'),
                    subtitle: Text(DateFormat('EEE, MMM d, yyyy').format(selectedDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setState(() => selectedDate = picked);
                    },
                  ),
                  ListTile(
                    title: const Text('Kickoff Time'),
                    subtitle: Text(selectedTime.format(context)),
                    trailing: const Icon(Icons.access_time),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                      );
                      if (picked != null) setState(() => selectedTime = picked);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: venueController,
                    decoration: const InputDecoration(labelText: 'Venue', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: refereeController,
                    decoration: const InputDecoration(labelText: 'Referee (Optional)', border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Get.back(result: {
                  'kickoff': combined,
                  'venue': venueController.text,
                  'referee': refereeController.text,
                }),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentColor, foregroundColor: Colors.white),
                child: const Text('Create Match'),
              ),
            ],
          );
        }
      ),
    );
  }

  void _openAddMatchDialog() async {
    if (_fixtureSchemaPath == null) {
      await _loadSchemaPath();
    }

    // Step 1: Select Teams
    final selection = await _showTeamSelectionDialog();
    if (selection == null) return;

    final home = selection['home']!;
    final away = selection['away']!;

    // Step 2: Simplified Match Details
    final details = await _showManualFixtureDetailsDialog(home, away);
    if (details == null) return;

    final kickoff = details['kickoff'] as DateTime;
    final String fixtureId = DateTime.now().millisecondsSinceEpoch.toString();
    
    // Extract season year from path (e.g. fixtures/2025_26/matches -> 2025)
    String season = "2025"; 
    try {
      final parts = _fixtureSchemaPath!.split('/');
      if (parts.length > 1) {
        season = parts[1].split('_')[0];
      }
    } catch (_) {}

    // Step 3: Construct Production-Grade Object
    final Map<String, dynamic> finalMatchData = {
      'id': fixtureId,
      'matchId': fixtureId,
      'gameweek': _selectedGameweek,
      'week': _selectedGameweek,
      'status': 'NS',
      'kickoff': kickoff.toIso8601String(),
      'date': kickoff.toIso8601String(),
      'finalizationStatus': 'PENDING',
      'homeTeamId': home.id,
      'homeTeamName': home.name,
      'homeTeamLogo': home.logoUrl,
      'awayTeamId': away.id,
      'awayTeamName': away.name,
      'awayTeamLogo': away.logoUrl,
      'venue': details['venue'],
      'referee': details['referee'],
      // Support nested structure for immediate list display logos
      'homeTeam': {
        'name': home.name,
        'logoUrl': home.logoUrl,
      },
      'awayTeam': {
        'name': away.name,
        'logoUrl': away.logoUrl,
      },
      'leagueId': 39,
      'leagueLogoUrl': 'https://media.api-sports.io/football/leagues/39.png',
      'homeTeamScore': 0,
      'awayTeamScore': 0,
      'season': int.tryParse(season) ?? 2025,
      'isManual': true,
    };

    final confirmed = await _confirmAction(
      'Confirm Match Creation',
      'Manually adding ${home.name} vs ${away.name} to GW $_selectedGameweek for ${DateFormat('MMM d, HH:mm').format(kickoff)}. Proceed?'
    );

    if (confirmed) {
      Get.dialog(
        const Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
        barrierColor: Colors.black12,
      );

      try {
        await _masterService.updateDocument(
          collection: _fixtureSchemaPath!,
          id: fixtureId,
          updates: finalMatchData,
        );
        
        Get.back(); // Close loading indicator
        
        // Update local state silently to avoid full screen reload
        if (mounted) {
          setState(() {
            _fixtures.add(finalMatchData);
            // Optional: keep list sorted by date if desired
            _fixtures.sort((a, b) => 
              DateTime.parse(a['kickoff']).compareTo(DateTime.parse(b['kickoff']))
            );
          });
          ToastService.showSuccess('Match created successfully');
        }
      } catch (e) {
        Get.back();
        ToastService.showError('Failed to create match: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          _buildHeader(),
          _buildGameweekSelector(),
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : _fixtures.isEmpty 
                  ? _buildEmptyState()
                  : _buildFixturesList(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      color: Colors.white,
      child: Row(
        children: [
          IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back),
            color: Colors.black87,
          ),
          const SizedBox(width: 8),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gameweek Fixtures',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              Text(
                'Manage match days and schedule manually.',
                style: TextStyle(color: Colors.black54, fontSize: 14),
              ),
            ],
          ),
          const Spacer(),
          ElevatedButton.icon(
            onPressed: _openAddMatchDialog,
            icon: const Icon(Icons.add_task),
            label: const Text('Add Match'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameweekSelector() {
    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: 38,
        itemBuilder: (context, index) {
          final gw = index + 1;
          final isSelected = gw == _selectedGameweek;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              selected: isSelected,
              label: Text('Week $gw'),
              onSelected: (val) => _loadFixtures(gw),
              backgroundColor: Colors.grey[100],
              selectedColor: AppTheme.accentColor.withOpacity(0.1),
              labelStyle: TextStyle(
                color: isSelected ? AppTheme.accentColor : Colors.black87,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: isSelected ? AppTheme.accentColor : Colors.transparent),
              ),
              showCheckmark: false,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFixturesList() {
    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: _fixtures.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final fixture = _fixtures[index];
        return _buildFixtureCard(fixture);
      },
    );
  }

  Widget _buildFixtureCard(Map<String, dynamic> fixture) {
    final kickoff = DateTime.parse(fixture['kickoff']);
    final formattedDate = DateFormat('EEE, MMM d • HH:mm').format(kickoff.toLocal());
    final status = fixture['status'] ?? 'NS';
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Home Team
              Expanded(
                child: Column(
                  children: [
                    _buildTeamInfo(fixture['homeTeamName'], fixture['homeTeam']?['logoUrl']),
                  ],
                ),
              ),
              
              // Middle Score/Status area
              SizedBox(
                width: 140, // Increased width slightly to accommodate "Upcoming" text
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (status == 'NS' || status.toLowerCase() == 'upcoming')
                      Text(
                        'Upcoming',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[600],
                          letterSpacing: 0.5,
                        ),
                      )
                    else ...[
                      Text(
                        '${fixture['homeTeamScore'] ?? 0} - ${fixture['awayTeamScore'] ?? 0}',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      _buildStatusBadge(status),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      formattedDate,
                      style: TextStyle(color: Colors.grey[500], fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              
              // Away Team
              Expanded(
                child: Column(
                  children: [
                    _buildTeamInfo(fixture['awayTeamName'], fixture['awayTeam']?['logoUrl'], isReverse: true),
                  ],
                ),
              ),
              
              const VerticalDivider(width: 32),
              
              // Actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => _openEditDialog(fixture),
                    icon: const Icon(Icons.edit_note, color: Colors.blueGrey, size: 26),
                    tooltip: 'Edit Fixture Details',
                  ),
                  IconButton(
                    onPressed: () => _handleDeleteFixture(fixture),
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                    tooltip: 'Delete Fixture',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamInfo(String name, String? logo, {bool isReverse = false}) {
    final children = [
      if (logo != null)
        Image.network(logo, width: 40, height: 40, errorBuilder: (c, e, s) => const Icon(Icons.shield, size: 40, color: Colors.grey)),
      const SizedBox(width: 12, height: 12),
      Expanded(
        child: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          textAlign: isReverse ? TextAlign.left : TextAlign.right,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ];

    return Row(
      mainAxisAlignment: isReverse ? MainAxisAlignment.start : MainAxisAlignment.end,
      children: isReverse ? children : children.reversed.toList(),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color = Colors.grey;
    String label = status;

    if (status == 'LIVE' || status == '1H' || status == '2H') {
      color = Colors.red;
      label = 'LIVE';
    } else if (status == 'FT' || status == 'FINISHED') {
      color = Colors.green;
      label = 'FINAL';
    } else if (status == 'NS') {
      color = Colors.blue;
      label = 'UPCOMING';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.calendar_today_outlined, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text('No fixtures found for this gameweek.', style: TextStyle(color: Colors.black45)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(onPressed: _openAddMatchDialog, child: const Text('Create Match')),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _loadFixtures(_selectedGameweek),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
