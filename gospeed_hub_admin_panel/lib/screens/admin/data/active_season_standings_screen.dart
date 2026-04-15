import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../theme/theme.dart';
import '../../../services/admin/firestore_admin_service.dart';
import '../../../widgets/admin/document_editor_dialog.dart';
import '../../../services/toast_service.dart';

class ActiveSeasonStandingsScreen extends StatefulWidget {
  final VoidCallback onBack;
  const ActiveSeasonStandingsScreen({super.key, required this.onBack});

  @override
  State<ActiveSeasonStandingsScreen> createState() => _ActiveSeasonStandingsScreenState();
}

class _ActiveSeasonStandingsScreenState extends State<ActiveSeasonStandingsScreen> {
  final FirestoreAdminService _firestoreService = Get.find<FirestoreAdminService>();
  late Stream<List<Map<String, dynamic>>> _standingsStream;

  @override
  void initState() {
    super.initState();
    _standingsStream = _firestoreService.getStandingsStream();
  }
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _standingsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final standings = snapshot.data ?? [];
                if (standings.isEmpty) return _buildEmptyState();

                return _buildStandingsTable(standings);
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
                'League Standings',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'Manage league table positions and team records',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildStandingsTable(List<Map<String, dynamic>> standings) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey[200]!),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: MaterialStateProperty.all(Colors.grey[50]),
            columnSpacing: 24,
            columns: const [
              DataColumn(label: Text('Pos', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Team', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('P', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('W', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('D', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('L', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('GF', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('GA', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('GD', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Pts', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Form', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: standings.map((s) {
              return DataRow(
                cells: [
                  DataCell(Text(s['position']?.toString() ?? '-')),
                  DataCell(
                    Row(
                      children: [
                        if (s['teamLogoUrl'] != null)
                          Image.network(s['teamLogoUrl'], width: 24, height: 24)
                        else
                          const Icon(Icons.shield, size: 24, color: Colors.grey),
                        const SizedBox(width: 12),
                        Text(s['teamName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  DataCell(Text(s['played']?.toString() ?? s['gamesPlayed']?.toString() ?? '0')),
                  DataCell(Text(s['won']?.toString() ?? s['wins']?.toString() ?? '0')),
                  DataCell(Text(s['drawn']?.toString() ?? s['draws']?.toString() ?? '0')),
                  DataCell(Text(s['lost']?.toString() ?? s['losses']?.toString() ?? '0')),
                  DataCell(Text(s['goalsFor']?.toString() ?? s['gf']?.toString() ?? '0')),
                  DataCell(Text(s['goalsAgainst']?.toString() ?? s['ga']?.toString() ?? '0')),
                  DataCell(Text(s['goalDifference']?.toString() ?? s['gd']?.toString() ?? '0')),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        s['points']?.toString() ?? '0',
                        style: TextStyle(color: AppTheme.accentColor, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  DataCell(_buildFormIndicator(s['form']?.toString() ?? '')),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                          onPressed: () => _editStanding(s),
                          tooltip: 'Edit record',
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildFormIndicator(String form) {
    if (form.isEmpty) return const Text('-', style: TextStyle(color: Colors.grey));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: form.split('').map((result) {
        Color color;
        switch (result.toUpperCase()) {
          case 'W':
            color = Colors.green;
            break;
          case 'D':
            color = Colors.orange;
            break;
          case 'L':
            color = Colors.red;
            break;
          default:
            color = Colors.grey;
        }

        return Container(
          margin: const EdgeInsets.only(right: 4),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              result,
              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.table_rows_outlined, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text(
            'No standings data available for this season.',
            style: TextStyle(color: Colors.grey),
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

  void _editStanding(Map<String, dynamic> standing) {
    Get.dialog(
      GenericDocumentEditorDialog(
        collection: 'standings/2025_26/teams',
        documentId: standing['teamId']?.toString() ?? standing['id']?.toString() ?? '',
        initialData: standing,
        title: 'Edit Standing: ${standing['teamName']}',
      ),
    );
  }

 
}
