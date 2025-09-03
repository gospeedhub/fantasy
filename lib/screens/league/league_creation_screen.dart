import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_controller.dart';
import '../../theme/theme.dart';

class LeagueCreationScreen extends StatefulWidget {
  const LeagueCreationScreen({super.key});

  @override
  State<LeagueCreationScreen> createState() => _LeagueCreationScreenState();
}

class _LeagueCreationScreenState extends State<LeagueCreationScreen> {
  final LeagueController _leagueController = Get.find<LeagueController>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  bool _isPublic = true;
  int _maxParticipants = 20;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: true, // body & bottom bar move above keyboard
      appBar: AppBar(
        title: const Text('Create League'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
      ),

      // BODY — scrollable content (no CTA button here)
      body: SafeArea(
        top: true,
        bottom: false, // bottom is handled by bottomNavigationBar SafeArea
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + mq.viewInsets.bottom, // add keyboard padding only
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Your League',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Set up a new fantasy league for you and your friends',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
              const SizedBox(height: 30),

              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'League Name *',
                  hintText: 'Enter league name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.emoji_events_outlined),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  hintText: 'Tell others about your league...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description_outlined),
                ),
              ),
              const SizedBox(height: 16),

              Card(
                child: SwitchListTile(
                  title: const Text('Public League'),
                  subtitle: const Text('Anyone can join with the invite code'),
                  value: _isPublic,
                  onChanged: (value) => setState(() => _isPublic = value),
                  secondary: Icon(
                    _isPublic ? Icons.public : Icons.lock,
                    color: _isPublic ? Colors.green : Colors.orange,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<int>(
                value: _maxParticipants,
                decoration: const InputDecoration(
                  labelText: 'Maximum Participants',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.people_outline),
                ),
                items: [10, 15, 20, 25, 30].map((count) {
                  return DropdownMenuItem(
                    value: count,
                    child: Text('$count players'),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _maxParticipants = value!),
              ),

              const SizedBox(height: 20),

              // League settings info
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'League Settings',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 8),
                      _buildSettingRow('Budget', '50 points per team'),
                      _buildSettingRow('Formation',
                          '11 players (1 GK, 3-5 DEF, 3-6 MID, 1-3 FWD)'),
                      _buildSettingRow(
                          'Player Costs', 'GK: 1pt, DEF: 2pts, MID: 3pts, FWD: 5pts'),
                      _buildSettingRow('Status', 'Drafting phase initially'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24), // breathing room at the end of the list
            ],
          ),
        ),
      ),

      // CTA — anchored, safe-area-aware, never overflows
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            20 + mq.padding.bottom, // include only device bottom safe area
          ),
          child: Obx(
            () => SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    _leagueController.isLoading.value ? null : _createLeague,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _leagueController.isLoading.value
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text(
                        'Create League',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _createLeague() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Get.snackbar(
        'Error',
        'Please enter a league name',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    if (name.length > 50) {
      Get.snackbar(
        'Error',
        'League name must be 50 characters or less',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    _leagueController.createLeague(
      name: name,
      description: _descriptionController.text.trim(),
      isPublic: _isPublic,
      maxParticipants: _maxParticipants,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}
