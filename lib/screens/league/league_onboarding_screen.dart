import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/app_state_controller.dart';
import '../../theme/theme.dart';
import '../../routes/app_router.dart';
import '../../widgets/main_bottom_nav.dart';

class LeagueOnboardingScreen extends StatefulWidget {
  const LeagueOnboardingScreen({super.key});

  @override
  State<LeagueOnboardingScreen> createState() => _LeagueOnboardingScreenState();
}

class _LeagueOnboardingScreenState extends State<LeagueOnboardingScreen> {
  final AppStateController app = Get.find<AppStateController>();

  final TextEditingController _joinCode = TextEditingController();
  final TextEditingController _leagueName = TextEditingController();
  final TextEditingController _leagueCode = TextEditingController();
  bool _isPublic = true;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Join a League'),
        actions: [
          TextButton(
            onPressed: () => Get.offNamed(AppRoutes.home),
            child: const Text('Skip'),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _HeroPanel(),
            const SizedBox(height: 20),
            Text('Get started', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            _Card(
              title: 'Join with code',
              subtitle: 'Enter an invite code to join a private league.',
              child: Column(
                children: [
                  TextField(
                    controller: _joinCode,
                    decoration: const InputDecoration(
                      labelText: 'Invite code',
                      prefixIcon: Icon(Icons.key_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final code = _joinCode.text.trim();
                        if (code.isEmpty) return;
                        app.joinExistingLeague(code: code);
                        Get.offAllNamed(AppRoutes.home);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                      icon: const Icon(Icons.login),
                      label: const Text('Join'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _Card(
              title: 'Create a league',
              subtitle: 'Start a league for friends or make it public.',
              child: Column(
                children: [
                  TextField(
                    controller: _leagueName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'League name',
                      prefixIcon: Icon(Icons.emoji_events_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _leagueCode,
                    decoration: const InputDecoration(
                      labelText: 'Invite code (auto-share with friends)',
                      prefixIcon: Icon(Icons.share_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    value: _isPublic,
                    onChanged: (v) => setState(() => _isPublic = v),
                    title: const Text('Public league'),
                    subtitle: const Text('Let anyone discover and join your league'),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final name = _leagueName.text.trim();
                        final code = _leagueCode.text.trim();
                        if (name.isEmpty || code.isEmpty) return;
                        app.createLeague(name: name, code: code, isPublic: _isPublic);
                        Get.offAllNamed(AppRoutes.home);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Create league'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const MainBottomNav(currentIndex: 0),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [accent, accent.withOpacity(0.75)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(Icons.groups_2, size: 64, color: Colors.black87),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Join a League', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.black, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                 Text('Create your league with friends or join a public one to compete.', style: const TextStyle(color: Colors.black87)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _Card({required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}


