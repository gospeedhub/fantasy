import 'package:flutter/material.dart';
import 'legal_document_screen.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalDocumentScreen(
      title: 'Terms of Service',
      lastUpdated: '2026-01-20',
      sections: [
        LegalDocumentSection(
          title: '1. Agreement to Terms',
          content:
              'These Terms of Service constitute a legally binding agreement made between you, whether personally or on behalf of an entity ("you") and GoSpeed Hub ("we," "us" or "our"), concerning your access to and use of the GoSpeed Hub Platform.\n\nBy accessing the App, you agree that you have read, understood, and agree to be bound by all of these Terms of Service. If you do not agree with all of these terms of service, then you are expressly prohibited from using the app and you must discontinue use immediately.',
        ),
        LegalDocumentSection(
          title: '2. Intellectual Property Rights',
          content:
              'Unless otherwise indicated, the App is our proprietary property and all source code, databases, functionality, software, app designs, audio, video, text, photographs, and graphics on the App (collectively, the "Content") are owned or controlled by us or licensed to us, and are protected by copyright and trademark laws.',
        ),
        LegalDocumentSection(
          title: '3. User Representations',
          content:
              'By using the App, you represent and warrant that:\n\n1.  All registration information you submit (email, name, profile picture) will be true, accurate, current, and complete.\n2.  You will maintain the accuracy of such information.\n3.  You are not a minor in the jurisdiction in which you reside (or have parental permission).\n4.  You will not access the App through automated or non-human means to manipulate rankings or points.\n5.  You will not use the App for any illegal or unauthorized purpose.',
        ),
        LegalDocumentSection(
          title: '4. Fantasy League Rules and Points System',
          content:
              'As a user of our fantasy sports features:\n\n1.  Points System: Users earn points based on the real-world performance of football players and correct predictions. These points are used solely for ranking users on leaderboards.\n2.  No Monetary Value: "Points", "referral bonuses", or any other in-app metrics have no real-world monetary value and cannot be exchanged for cash or currency.\n3.  No Gambling: This App is strictly for entertainment and informational purposes. We do not facilitate any form of real-money gambling, betting, or wagering.\n4.  Fair Play: We reserve the right to disqualify any user or team found to be exploiting bugs or engaging in collusive behavior to manipulate leaderboards.',
        ),
        LegalDocumentSection(
          title: '5. Prohibited Activities',
          content:
              'You may not access or use the App for any purpose other than that for which we make the App available. Specifically, you agree not to:\n*   Use any automated system, including "robots," "spiders," or "offline readers," to access the App.\n*   Attempt to bypass any measures of the App designed to prevent or restrict access to the App, or any portion of the App.\n*   Harass, annoy, intimidate, or threaten any of our employees or agents engaged in providing any portion of the App to you.',
        ),
        LegalDocumentSection(
          title: '6. User Generated Content',
          content:
              'The App allows you to create a user profile and build fantasy teams ("User Content").\n*   You represent and warrant that your User Content (e.g., your Profile Picture or Team Name) is not obscene, violent, harassing, or otherwise objectionable.\n*   We reserve the right to remove any User Content that violates these terms or is reported as inappropriate.',
        ),
        LegalDocumentSection(
          title: '7. Mobile Application License',
          content:
              '1.  Use License: We grant you a revocable, non-exclusive, non-transferable, limited right to install and use the mobile application on wireless electronic devices owned or controlled by you.\n2.  App Store Terms: You must comply with applicable third-party terms of agreement when using the mobile application (e.g., Google Play Store Terms of Service).',
        ),
        LegalDocumentSection(
          title: '8. Disclaimer',
          content:
              'The app is provided on an as-is and as-available basis. We do not guarantee that the app will be error-free or that the data (such as player stats or match scores) will always be accurate or real-time.',
        ),
        LegalDocumentSection(
          title: '9. Limitation of Liability',
          content:
              'In no event will we be liable to you for any direct, indirect, consequential, exemplary, incidental, special, or punitive damages, including lost profit, lost data, or other damages arising from your use of the app.',
        ),
        LegalDocumentSection(
          title: '10. Contact Us',
          content:
              'In order to resolve a complaint or to receive further information regarding use of the App, please contact us at:\n\nGoSpeed Hub\n[support@gospeedhub.com]',
        ),
      ],
    );
  }
}
