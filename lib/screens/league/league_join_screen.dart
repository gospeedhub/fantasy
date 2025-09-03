import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/league_controller.dart';
import '../../theme/theme.dart';

class LeagueJoinScreen extends StatefulWidget {
  const LeagueJoinScreen({super.key});

  @override
  State<LeagueJoinScreen> createState() => _LeagueJoinScreenState();
}

class _LeagueJoinScreenState extends State<LeagueJoinScreen> {
  final LeagueController _leagueController = Get.find<LeagueController>();
  final TextEditingController _inviteCodeController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: true, // let body reposition with keyboard
      appBar: AppBar(
        title: const Text('Join League'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
      ),

      // Scrollable body so nothing overflows
      body: SafeArea(
        top: true,
        bottom: false, // bottom handled by bottomNavigationBar SafeArea
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + mq.viewInsets.bottom, // add keyboard inset only for the body
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Join a League',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the invite code to join an existing league',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
              const SizedBox(height: 30),

              TextField(
                controller: _inviteCodeController,
                decoration: const InputDecoration(
                  labelText: 'Invite Code *',
                  hintText: 'Enter 6-character invite code',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                buildCounter: (context,
                        {required currentLength, required isFocused, maxLength}) =>
                    null,
              ),
              const SizedBox(height: 16),

              // Info card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue[600]),
                          const SizedBox(width: 8),
                          Text(
                            'How to join a league',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow('1', 'Ask the league owner for the invite code'),
                      _buildInfoRow('2', 'Enter the 6-character code above'),
                      _buildInfoRow('3', 'Tap "Join League" to become a member'),
                      _buildInfoRow('4', 'Start drafting your team with 50 points'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // League rules preview
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'League Rules',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      _buildRuleRow('Budget', '50 points per team'),
                      _buildRuleRow('Formation', '11 players required'),
                      _buildRuleRow('Player Costs',
                          'GK: 1pt, DEF: 2pts, MID: 3pts, FWD: 5pts'),
                      _buildRuleRow('Substitutes', 'Up to 6 bench players'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24), // breathing room at end of content
            ],
          ),
        ),
      ),

      // CTA anchored at bottom; SafeArea prevents any bottom overflow
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          // DO NOT add mq.padding.bottom here; SafeArea already handles device inset.
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Obx(
            () => SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    _leagueController.isLoading.value ? null : _joinLeague,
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
                        'Join League',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String number, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppTheme.accentColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  Widget _buildRuleRow(String label, String value) {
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

  void _joinLeague() {
    final inviteCode = _inviteCodeController.text.trim().toUpperCase();
    if (inviteCode.isEmpty) {
      Get.snackbar(
        'Error',
        'Please enter an invite code',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    if (inviteCode.length != 6) {
      Get.snackbar(
        'Error',
        'Invite code must be 6 characters long',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    _leagueController.joinLeagueByCode(inviteCode);
  }

  @override
  void dispose() {
    _inviteCodeController.dispose();
    super.dispose();
  }
}
