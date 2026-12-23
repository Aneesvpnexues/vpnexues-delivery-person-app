import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../i18n/tr_text.dart';
import '../ui/legal_page.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Privacy Policy',
      children: [
        LegalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LegalHeading('VP Nexues Delivery Partner App'),
              SizedBox(height: 8),
              LegalBody('Effective date: 1 June 2026'),
              LegalBody('Last updated: 1 June 2026'),
              SizedBox(height: 12),
              LegalBody(
                'VP Nexues ("VP Nexues", "we", "us", "our") operates the VP Nexues Delivery Partner mobile application (the "App"). This Privacy Policy explains how we collect, use, share, store, and protect information when delivery partners ("you", "your") register, use, or interact with the App.',
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        LegalSection(
          title: '1. Information we collect',
          children: [
            LegalSubheading('A. Information you provide'),
            LegalBullet('Account and profile details: full name, mobile number, email address, profile photo/selfie, city/hub, and language preference.'),
            LegalBullet('Identity and verification documents: Aadhaar, PAN, driving licence, vehicle RC, vehicle insurance, PUCC, police verification, and other KYC/onboarding documents required by law or company policy.'),
            LegalBullet('Vehicle details: vehicle type, registration number, and related document details.'),
            LegalBullet('Payout details: bank account details, IFSC, account holder name, UPI ID, and payout-related information.'),
            LegalBullet('Support and communications: messages, support tickets, call/chat records where applicable, SOS/emergency contact details, feedback, and ratings.'),
            SizedBox(height: 10),
            LegalSubheading('B. Information collected automatically'),
            LegalBullet('Device and app information: device model, OS version, app version, device identifiers, IP address, crash logs, and diagnostic data.'),
            LegalBullet('Location information: precise or approximate location when required for delivery operations, such as going online, receiving orders, navigation, pickup/delivery tracking, and safety features. Location collection depends on your device permissions and app settings.'),
            LegalBullet('Usage information: login/activity timestamps, order actions, delivery status updates, app interactions, and notification logs.'),
            SizedBox(height: 10),
            LegalSubheading('C. Information from others'),
            LegalBullet('Customers, merchants, and platform partners: order details, pickup/drop locations, delivery instructions, and contact information necessary to complete deliveries. Customer contact details may be masked where supported.'),
            LegalBullet('Service providers: payment/payout processors, SMS/OTP providers, mapping services, cloud hosting, analytics, and verification vendors may provide status or transaction information.'),
          ],
        ),
        LegalSection(
          title: '2. How we use your information',
          icon: LucideIcons.fileCheck2,
          children: [
            LegalBody('We use your information to:'),
            SizedBox(height: 8),
            LegalBullet('Create and manage your delivery partner account.'),
            LegalBullet('Verify identity, eligibility, documents, and vehicle compliance.'),
            LegalBullet('Assign, manage, and track orders and deliveries.'),
            LegalBullet('Process earnings, payouts, incentives, and related records.'),
            LegalBullet('Provide customer support, safety/SOS features, and fraud prevention.'),
            LegalBullet('Send service messages, OTPs, notifications, and important updates.'),
            LegalBullet('Improve app performance, reliability, and user experience.'),
            LegalBullet('Comply with legal, regulatory, tax, insurance, and law-enforcement obligations.'),
            LegalBullet('Enforce our terms, policies, and partner agreements.'),
          ],
        ),
        LegalSection(
          title: '3. How we share your information',
          icon: LucideIcons.share2,
          children: [
            LegalBody('We do not sell your personal information. We may share information with:'),
            SizedBox(height: 8),
            LegalBullet('Customers/recipients as needed for delivery: limited details such as your name, photo, vehicle details, location/status, and masked contact details where applicable.'),
            LegalBullet('Service providers: hosting, cloud storage, SMS/OTP, maps/navigation, analytics, crash reporting, payment/payout, KYC/verification, and support vendors.'),
            LegalBullet('Business/legal entities: affiliates, auditors, insurers, legal advisors, or authorities when required by law, legal process, safety concerns, fraud investigation, or business protection.'),
            LegalBullet('Business transfers: in case of merger, acquisition, restructuring, or asset transfer, subject to applicable law.'),
          ],
        ),
        LegalSection(
          title: '4. Legal basis / consent',
          icon: LucideIcons.scale,
          children: [
            LegalBody(
              'Where required by applicable law, we process your information based on your consent, performance of a contract, compliance with legal obligations, legitimate business interests, or protection of vital interests (such as safety/SOS situations).',
            ),
          ],
        ),
        LegalSection(
          title: '5. Data retention',
          icon: LucideIcons.database,
          children: [
            LegalBody(
              'We retain personal information only as long as necessary for the purposes described in this policy, including account management, legal/regulatory compliance, dispute resolution, fraud prevention, tax/accounting, and enforcement of agreements. Retention periods may vary by data type and legal requirement.',
            ),
          ],
        ),
        LegalSection(
          title: '6. Data security',
          icon: LucideIcons.lock,
          children: [
            LegalBody(
              'We use reasonable administrative, technical, and physical safeguards to protect personal information. However, no system is completely secure, and we cannot guarantee absolute security.',
            ),
          ],
        ),
        LegalSection(
          title: '7. Your choices and rights',
          icon: LucideIcons.userCog,
          children: [
            LegalBody('Depending on applicable law, you may have rights to:'),
            SizedBox(height: 8),
            LegalBullet('Access, correct, or update certain profile information.'),
            LegalBullet('Request deletion or restriction of certain data, subject to legal/operational requirements.'),
            LegalBullet('Withdraw consent where processing is based on consent.'),
            LegalBullet('Object to certain processing, where applicable.'),
            LegalBullet('Request information about how your data is processed.'),
            SizedBox(height: 8),
            LegalBody(
              'To exercise these rights, contact us using the details below. We may need to verify your identity before responding.',
            ),
          ],
        ),
        LegalSection(
          title: '8. Location permissions',
          icon: LucideIcons.mapPin,
          children: [
            LegalBody(
              'You can control location permissions through your device settings. Disabling location may affect core delivery features, including going online, receiving orders, navigation, and delivery tracking.',
            ),
          ],
        ),
        LegalSection(
          title: '9. Children’s privacy',
          icon: LucideIcons.baby,
          children: [
            LegalBody(
              'The App is intended for delivery partners who are legally eligible to work. We do not knowingly collect personal information from children.',
            ),
          ],
        ),
        LegalSection(
          title: '10. Third-party services',
          icon: LucideIcons.blocks,
          children: [
            LegalBody(
              'The App may use third-party services (such as maps, SMS/OTP, payment, or analytics providers). Their processing is governed by their own policies and terms where applicable.',
            ),
          ],
        ),
        LegalSection(
          title: '11. Grievance officer / contact us',
          icon: LucideIcons.contact,
          children: [
            LegalBody('For privacy questions, concerns, or complaints, contact:'),
            SizedBox(height: 8),
            LegalInfoRow(label: 'Grievance Officer', value: 'Grievance Officer, VP Nexues'),
            LegalInfoRow(label: 'Email', value: 'grievance@vpnexues.com'),
            LegalInfoRow(label: 'Privacy', value: 'privacy@vpnexues.com'),
            LegalInfoRow(label: 'Support', value: 'support@vpnexues.com'),
            LegalInfoRow(label: 'In-app', value: 'Help & Support section in the VP Nexues Partner app'),
            LegalInfoRow(label: 'Response time', value: 'Acknowledgement within 48 hours; response within 15 days'),
          ],
        ),
        LegalSection(
          title: '12. Changes to this policy',
          icon: LucideIcons.refreshCw,
          children: [
            LegalBody(
              'We may update this Privacy Policy from time to time. We will notify you through the App or other appropriate channels when required. The "Last updated" date will reflect the latest version.',
            ),
          ],
        ),
      ],
    );
  }
}
