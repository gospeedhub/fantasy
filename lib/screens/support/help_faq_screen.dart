import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../routes/app_router.dart';

class HelpFAQScreen extends StatelessWidget {
  const HelpFAQScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'Help & FAQ',
        showSearch: false,
        showStats: false,
        showProfile: true,
        showBackWhenNoStack: true,
        fallbackBackRoute: AppRoutes.settings,
      ),
      body: Scrollbar(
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
                  Text(
                    'Frequently Asked Questions',
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 20,
                        tablet: 24,
                        desktop: 28,
                      ),
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 24),

                  _buildSectionHeader(context, 'Account Management'),
                  _buildFAQItem(
                    context,
                    'How do I reset my password?',
                    'If you are signed out, tap Forgot Password on the login screen, enter your email, and complete the verification code (OTP) flow to set a new password.\n\nIf you are signed in and use email/password, go to the Profile tab and tap Change password.',
                  ),
                  _buildFAQItem(
                    context,
                    'How can I delete my account?',
                    'Open the Profile tab, scroll to Delete account, and confirm. This permanently removes your account and associated data and cannot be undone.',
                  ),
                  _buildFAQItem(
                    context,
                    'How do I sign in with Google or email?',
                    'Use the options on the login and register screens. Google sign-in uses your Google account; email registration creates a password-based account you can manage from Profile.',
                  ),
                  _buildFAQItem(
                    context,
                    'How do I update my name or profile photo?',
                    'Go to the Profile tab. Use the display name and profile picture actions there. Settings (opened from Profile) is for app preferences such as appearance or notifications.',
                  ),
                  _buildFAQItem(
                    context,
                    'Where are notification settings?',
                    'From Profile, open Settings. On mobile devices you can adjust push notification preferences there. On web, notification options may differ from the mobile app.',
                  ),
                  _buildFAQItem(
                    context,
                    'Where do I find Privacy Policy, Terms, or data deletion info?',
                    'From Profile, open Settings, then use the Legal & Privacy section (Privacy Policy, Terms of Service, Data Deletion Policy).',
                  ),

                  _buildSectionHeader(context, 'General Support'),
                  _buildFAQItem(
                    context,
                    'How do I build or change my fantasy team?',
                    'Use the My Team tab to create, edit, and manage your squad, including drafts and saved teams.',
                  ),
                  _buildFAQItem(
                    context,
                    'Where are match predictions?',
                    'From Home, use the Predictions shortcuts or banners. Enter or update picks on the Predictions screens; any countdown or deadline shown there tells you when the window closes.',
                  ),
                  _buildFAQItem(
                    context,
                    'Can I change my season winner pick after I submit?',
                    'No. Your season winner prediction is locked as soon as you submit it for the first time. You cannot edit the team, goals, or top scorer pick afterward. Weekly match predictions still follow their own windows and rules shown on those screens.',
                  ),
                  _buildFAQItem(
                    context,
                    'Where can I see points, rankings, or performance?',
                    'From Home and the main navigation, open leaderboards, points analysis, team performance, awards, or related stats screens to review scores and standings.',
                  ),
                  _buildFAQItem(
                    context,
                    'How do referrals work?',
                    'Open the Referrals tab to see your stats, invites, and network. Use the in-app invite options to share your link or code with friends.',
                  ),
                  _buildFAQItem(
                    context,
                    'Why does the app need the internet?',
                    'Scores, teams, predictions, and your account load from online services. Use a stable connection; if something looks outdated, revisit Home or refresh the screen if available.',
                  ),
                  _buildFAQItem(
                    context,
                    'The app feels slow or data looks wrong. What should I try?',
                    'Check your connection, fully close and reopen the app, and sign out and back in if needed. If a screen keeps failing, use Contact Support (from Settings) and describe what you were doing.',
                  ),

                  _buildSectionHeader(context, 'App Info'),
                  _buildFAQItem(
                    context,
                    'What is GoSpeed Hub?',
                    'GoSpeed Hub is a fantasy football companion: build a team, follow the season, make predictions, compete on leaderboards, and use referrals. More detail is on the About App screen in Settings.',
                  ),
                  _buildFAQItem(
                    context,
                    'How do I contact support or give feedback?',
                    'Open Profile, then Settings, and tap Contact Support or About App for contact details and product information.',
                  ),
                  _buildFAQItem(
                    context,
                    'Is the app free to use?',
                    'Yes. GoSpeed Hub is free to use. Some features require internet access and depend on live match and league data.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0, bottom: 16.0),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppTheme.accentColor,
        ),
      ),
    );
  }

  Widget _buildFAQItem(BuildContext context, String question, String answer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: ExpansionTile(
        title: Text(
          question,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            answer,
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
