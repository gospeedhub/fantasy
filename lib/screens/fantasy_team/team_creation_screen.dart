import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';
import '../../services/auth_service.dart';
import '../../controllers/team_controller.dart';
import '../../routes/app_router.dart';
import 'team_builder_screen.dart';

class TeamCreationScreen extends StatefulWidget {
  const TeamCreationScreen({super.key});

  @override
  State<TeamCreationScreen> createState() => _TeamCreationScreenState();
}

class _TeamCreationScreenState extends State<TeamCreationScreen> {
  final TextEditingController _teamNameController = TextEditingController();
  final TeamController _teamController = Get.find<TeamController>();
  final AuthService _authService = Get.find<AuthService>();

  String? _teamNameError;
  bool _rulesAccepted = false;

  @override
  void dispose() {
    _teamNameController.dispose();
    super.dispose();
  }

  Future<void> _handleCreateTeam() async {
    final teamName = _teamNameController.text.trim();

    if (teamName.isEmpty) {
      setState(() {
        _teamNameError = 'Please enter a team name';
      });
      return;
    }

    if (teamName.length < 3) {
      setState(() {
        _teamNameError = 'Name must be at least 3 characters';
      });
      return;
    }

    _teamController.clearTeamForNewSelection();
    _teamController.teamName.value = teamName;
    _teamController.selectedManagerName.value =
        _authService.user.value?.displayName ?? 'Manager';

    await _teamController.autoSaveDraftTeam();

    Get.to(() => const TeamBuilderScreen(bottomNavIndex: 0));
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.user.value;
    final displayName = user?.displayName ?? 'Manager';
    final photoUrl = user?.photoURL;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'Create Team',
        showLeading: true,
        showSearch: false,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.teamManagement,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: Responsive.responsivePadding(context),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  // Header
                  Text(
                    'Team Registration',
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Set up your team identity and review the team selection rules.',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Manager Info Tile (Compact)
                  Card(
                    elevation: 0,
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: Theme.of(context).dividerColor.withOpacity(0.1),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundImage: photoUrl != null
                            ? NetworkImage(photoUrl)
                            : null,
                        backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                        child: photoUrl == null
                            ? Icon(Icons.person, color: AppTheme.primaryColor)
                            : null,
                      ),
                      title: Text(
                        displayName,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'Team Manager',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: Icon(
                        Icons.verified,
                        color: Colors.blue,
                        size: 20,
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Team Name Input
                  Text(
                    'Team Details',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _teamNameController,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Team Name',
                      hintText: 'e.g. London United',
                      prefixIcon: const Icon(Icons.shield_outlined),
                      errorText: _teamNameError,
                      filled: true,
                      fillColor: Theme.of(
                        context,
                      ).inputDecorationTheme.fillColor,
                      border: Theme.of(context).inputDecorationTheme.border,
                      enabledBorder: Theme.of(
                        context,
                      ).inputDecorationTheme.enabledBorder,
                      focusedBorder: Theme.of(
                        context,
                      ).inputDecorationTheme.focusedBorder,
                    ),
                    onChanged: (_) {
                      if (_teamNameError != null) {
                        setState(() => _teamNameError = null);
                      }
                    },
                  ),

                  const SizedBox(height: 32),

                  // Rules Card
                  Text(
                    'Team Selection Rules',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: Theme.of(context).dividerColor.withOpacity(0.1),
                      ),
                    ),
                    color: Theme.of(context).cardColor,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildRuleRow(
                            context,
                            icon: Icons.groups_outlined,
                            text:
                                'squad size of 16 players (11 Starters + 5 Subs)',
                          ),
                          const Divider(height: 24),
                          _buildRuleRow(
                            context,
                            icon: Icons.sports_soccer_outlined,
                            text:
                                'Position Limits:\n• 2 Goalkeepers\n• 5 Defenders\n• 5 Midfielders\n• 4 Forwards',
                          ),
                          const Divider(height: 24),
                          _buildRuleRow(
                            context,
                            icon: Icons.schema_outlined,
                            text:
                                'Formation & Position limits are strictly enforced.',
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Rules Acceptance Checkbox
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'I have read and understood the Team Selection Rules.',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    value: _rulesAccepted,
                    activeColor: AppTheme.primaryColor,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (value) {
                      setState(() {
                        _rulesAccepted = value ?? false;
                      });
                    },
                  ),

                  const SizedBox(height: 24),

                  // Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _rulesAccepted ? _handleCreateTeam : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        disabledBackgroundColor: Theme.of(
                          context,
                        ).disabledColor,
                        foregroundColor: Colors.white,
                        elevation: _rulesAccepted ? 2 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Create Team',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRuleRow(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.accentColor),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
