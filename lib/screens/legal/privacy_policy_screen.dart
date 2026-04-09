import 'package:flutter/material.dart';
import 'legal_document_screen.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalDocumentScreen(
      title: 'Privacy Policy',
      lastUpdated: '2026-01-20',
      sections: [
        LegalDocumentSection(
          title: '1. Introduction',
          content:
              'Welcome to GoSpeed Hub ("we," "our," or "us"). We are committed to protecting your personal information and your right to privacy. If you have any questions or concerns about our policy, or our practices with regards to your personal information, please contact us at [support@gospeedhub.com].\n\nWhen you use our mobile application ("App") and uses our services, you trust us with your personal information. We take your privacy very seriously. In this privacy policy, we seek to explain to you in the clearest way possible what information we collect, how we use it, and what rights you have in relation to it.',
        ),
        LegalDocumentSection(
          title: '2. Information We Collect',
          content:
              'We collect information that you voluntarily provide to us when registering at the App or participating in activities on the App.\n\nThe personal information that we collect depends on the context of your interactions with us and the App, the choices you make, and the products and features you use. The personal information we collect is limited to the following:\n\n*   Personal Information Provided by You: We collect names, email addresses, usernames, passwords, and profile pictures.\n*   Social Logins: We provide you with the option to register using your Google account. If you choose to register in this way, we will collect the information described in the section called "HOW DO WE HANDLE YOUR SOCIAL LOGINS" below.\n\n### Other Information Collected Automatically\n\nWe automatically collect certain information when you visit, use or navigate the App. This information does not reveal your specific identity (like your name or contact information) but includes:\n\n*   Device Data: We collect device data such as your IP address, device application identification numbers, hardware model, operating system version, and system configuration information.\n*   Usage Data: We collect information about how and when you use our App (such as logs of pages visited and features used) for internal analytics and error reporting via Firebase.\n\nNote: We do not collect precise geolocation data (GPS), contact lists, or financial information within the App.',
        ),
        LegalDocumentSection(
          title: '3. How We Use Your Information',
          content:
              'We use personal information collected via our App for the following specific business purposes:\n\n*   To facilitate account creation and logon: We use your email or Google account details to create and manage your user account.\n*   To enable App features: We use your username and profile picture to display you on leaderboards, leagues, and prediction contests.\n*   To send administrative information: We use your email to send you important product updates, security alerts, and password reset codes.\n*   To protect our Services: We use device data and IP addresses to monitor for and prevent fraud, abuse, and security breaches.\n*   To improve our App: We use aggregated usage data to understand user behavior and fix crashes.',
        ),
        LegalDocumentSection(
          title: '4. Will Your Information Be Shared With Anyone?',
          content:
              'We only share information with third parties in the following limited circumstances:\n\n*   Third-Party Service Providers: We use trusted third-party services to operate our App. Specifically:\n    *   Firebase (Google): We use Firebase for secure authentication (logging you in), database hosting (storing your fantasy team data), and analytics/crash reporting.\n*   Legal Obligations: We may disclose your information where we are legally required to do so in order to comply with applicable law, governmental requests, a judicial proceeding, court order, or legal process.\n*   Business Transfers: We may share or transfer your information in connection with, or during negotiations of, any merger, sale of company assets, financing, or acquisition of all or a portion of our business to another company.\n\nWe do not sell your personal information to third parties or advertisers.',
        ),
        LegalDocumentSection(
          title: '5. Do We Use Cookies and Other Tracking Technologies?',
          content:
              'We may use cookies and similar tracking technologies (like web beacons and pixels) solely for authentication and security purposes.',
        ),
        LegalDocumentSection(
          title: '6. How Do We Handle Your Social Logins?',
          content:
              'Our App offers you the ability to register and login using your Google account. When you choose to do this, we receive only the basic profile information needed to create your account: your name, email address, and profile picture.\n\nWe use this information only to create your account and identify you within the App. We do not control, and are not responsible for, other uses of your personal information by your third-party social media provider.',
        ),
        LegalDocumentSection(
          title: '7. How Long Do We Keep Your Information?',
          content:
              'We keep your personal information only for as long as you have an active account with us. If you delete your account, we will delete or anonymize your personal information from our active databases, except for your display name which is retained within the referral system for reports and visualization for users you have referred or who referred you. This data retention is necessary to maintain the integrity of referral networks.',
        ),
        LegalDocumentSection(
          title: '8. How Do We Keep Your Information Safe?',
          content:
              'We have implemented appropriate technical and organizational security measures designed to protect the security of any personal information we process. Usage of Firebase Authentication ensures industry-standard security for your login credentials. However, please remember that we cannot guarantee that the internet itself is 100% secure.',
        ),
        LegalDocumentSection(
          title: '9. What Are Your Privacy Rights?',
          content:
              'You have the right to review, change, or terminate your account at any time.\n\nAccount Information\n\nIf you would like to review or change the information in your account or terminate your account, you can:\n\n1.  Log into the GoSpeed Hub app.\n2.  Navigate to the Profile screen.\n3.  Use the Edit Profile option to update your details.\n4.  Use the Delete Account option in Settings to permanently remove your account and data.\n\nUpon your request to terminate your account, we will deactivate or delete your account and information from our active databases.',
        ),
        LegalDocumentSection(
          title: '10. Updates to This Policy',
          content:
              'We may update this privacy policy from time to time. The updated version will be indicated by an updated "Revised" date. We encourage you to review this privacy policy frequently to be informed of how we are protecting your information.',
        ),
        LegalDocumentSection(
          title: '11. Contact Us',
          content:
              'If you have questions or comments about this policy, you may email us at [support@gospeedhub.com].',
        ),
      ],
    );
  }
}
