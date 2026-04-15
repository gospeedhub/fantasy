import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../routes/app_router.dart';

class AboutAppScreen extends StatelessWidget {
  const AboutAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: const MainAppBar(
        title: 'About App',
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
                children: [
                  const SizedBox(height: 48),
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'lib/assets/applogo/icon.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'GoSpeed Hub',
                    style: GoogleFonts.bebasNeue(
                      fontSize: 32,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),

                  const SizedBox(height: 32),
                  // Intro
                  Text(
                    'GoSpeed Hub is your ultimate companion for the football fantasy league season. Built by passionate fans for fans, our mission is to enhance your fantasy sports experience with intuitive tools and competitive gameplay.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurface,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Our Mission
                  _buildSectionTitle(context, 'Our Mission'),
                  const SizedBox(height: 12),
                  Text(
                    'We believe that fantasy sports is about strategy, competition, and fun. Our goal is to provide a seamless platform for managing your dream team and claiming bragging rights.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // What We Offer
                  _buildSectionTitle(context, 'What We Offer'),
                  const SizedBox(height: 16),
                  _buildFeatureTile(
                    context,
                    'Team Building',
                    'Build your dream squad using real-world players.',
                  ),
                  _buildFeatureTile(
                    context,
                    'Live Updates',
                    'Stay engaged with up-to-date league standings and fixtures.',
                  ),
                  _buildFeatureTile(
                    context,
                    'Predictions',
                    'Test your knowledge by predicting match outcomes and competing on the leaderboard.',
                  ),
                  _buildFeatureTile(
                    context,
                    'Competitions',
                    'Join leagues and see how you stack up against other users.',
                  ),

                  const SizedBox(height: 32),

                  // Contact Us
                  _buildSectionTitle(context, 'Contact Us'),
                  const SizedBox(height: 12),
                  Text(
                    'We love hearing from our community. If you have feedback, suggestions, or just want to say hello, reach out to us:',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoTile(context, 'Email', 'ifemwireless@gmail.com'),

                  const SizedBox(height: 64),
                  Text(
                    '© 2026 GoSpeed Hub. All rights reserved.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: Responsive.responsiveFontSize(
          context,
          mobile: 18,
          tablet: 20,
          desktop: 22,
        ),
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _buildFeatureTile(
    BuildContext context,
    String title,
    String description,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withOpacity(0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: AppTheme.accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(BuildContext context, String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SelectableText(
            value,
            style: GoogleFonts.poppins(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
