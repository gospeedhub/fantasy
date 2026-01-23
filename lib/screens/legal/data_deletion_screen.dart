import 'package:flutter/material.dart';
import 'legal_document_screen.dart';

class DataDeletionScreen extends StatelessWidget {
  const DataDeletionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalDocumentScreen(
      title: 'User Data Deletion Policy',
      lastUpdated: '2026-01-20',
      sections: [
        LegalDocumentSection(
          title: '1. Our Commitment',
          content:
              'At GoSpeed Hub, we respect your right to control your personal data. In accordance with applicable laws and app store guidelines, we provide a simple and automated way for users to request the deletion of their accounts and associated data.',
        ),
        LegalDocumentSection(
          title: '2. How to Delete Your Data',
          content:
              'You can delete your account and all associated data directly within the mobile application.\n\nSteps to Delete Account\n\n1.  Open the GoSpeed Hub application and log in.\n2.  Navigate to the Profile screen.\n3.  Tap on the Settings or Edit Profile icon.\n4.  Select the Delete Account option.\n5.  You will be shown a confirmation dialog warning you that this action is irreversible.\n6.  Confirm your choice. You may be asked to re-authenticate for security purposes.\n7.  Once confirmed, your account will be immediately signed out and scheduled for deletion.',
        ),
        LegalDocumentSection(
          title: '3. What Data is Deleted?',
          content:
              'When you complete the account deletion process, the following data is permanently removed from our active systems:\n\n*   Account Credentials: Your email address, username, and password.\n*   Profile Information: Your profile picture and display name.\n*   Social Connections: Any links to Google accounts.\n*   Game Data: Your fantasy teams, points history, predictions, and referral connections.',
        ),
        LegalDocumentSection(
          title: '4. Data That May Be Retained',
          content:
              'In some cases, we may retain limited data after account deletion for technical or security reasons:\n\n*   Security Logs: We may retain server logs (IP addresses, access timestamps) for a limited period to prevent abuse and protect our systems.\n*   Anonymized Analytics: We may retain aggregated, anonymized data (that cannot be linked back to you) to analyze overall app performance and feature usage.',
        ),
        LegalDocumentSection(
          title: '5. Contact Us',
          content:
              'If you have trouble deleting your account through the app or have questions about our data deletion practices, please contact us:\n\nEmail: [support@gospeedhub.com]\nSubject: Data Deletion Request',
        ),
      ],
    );
  }
}
