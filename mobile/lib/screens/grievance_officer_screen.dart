import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../i18n/tr_text.dart';
import '../ui/legal_page.dart';

class GrievanceOfficerScreen extends StatelessWidget {
  const GrievanceOfficerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Grievance Officer',
      children: [
        LegalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LegalHeading('Grievance Redressal'),
              SizedBox(height: 8),
              LegalBody('Effective date: 1 June 2026'),
              LegalBody('Last updated: 1 June 2026'),
              SizedBox(height: 12),
              LegalBody(
                'VP Nexues is committed to addressing concerns raised by delivery partners. If you have a complaint, concern, or request related to the VP Nexues Delivery Partner app, your account, payouts, privacy, or platform conduct, you can reach our Grievance Officer using the details below.',
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        LegalSection(
          title: 'Grievance Officer contact',
          icon: LucideIcons.contact,
          children: [
            LegalInfoRow(label: 'Name', value: 'Grievance Officer, VP Nexues'),
            LegalInfoRow(label: 'Email', value: 'grievance@vpnexues.com'),
            LegalInfoRow(label: 'Support', value: 'support@vpnexues.com'),
            LegalInfoRow(label: 'In-app', value: 'Help & Support section in the VP Nexues Partner app'),
            LegalInfoRow(label: 'Working hours', value: 'Monday to Saturday, 10:00 AM – 6:00 PM (IST)'),
            SizedBox(height: 4),
            LegalNote(
              'For urgent safety issues during an active delivery, use the in-app SOS/emergency option or local emergency services first.',
            ),
          ],
        ),
        LegalSection(
          title: 'Response timeline',
          icon: LucideIcons.clock3,
          children: [
            LegalBullet('We aim to acknowledge your grievance within 48 hours of receiving it.'),
            LegalBullet('We aim to resolve or provide a substantive response within 15 days, depending on the nature of the issue.'),
            LegalBullet('Complex cases (such as payment disputes, document verification, or law-enforcement requests) may take longer; we will keep you informed where possible.'),
          ],
        ),
        LegalSection(
          title: 'How to raise a grievance',
          icon: LucideIcons.messageSquareWarning,
          children: [
            LegalBody('Please include the following details so we can assist you quickly:'),
            SizedBox(height: 8),
            LegalBullet('Your registered name and mobile number.'),
            LegalBullet('The issue category (account, payout, order, privacy, safety, or other).'),
            LegalBullet('A clear description of the concern and when it happened.'),
            LegalBullet('Relevant order ID, payout reference, or screenshots (if available).'),
            LegalBullet('The resolution you are seeking.'),
          ],
        ),
        LegalSection(
          title: 'Escalation',
          icon: LucideIcons.arrowUpCircle,
          children: [
            LegalBody(
              'If you are not satisfied with the initial response, reply to the same support thread or email with the subject line "Grievance Escalation" and your original ticket/reference details. Your case will be reviewed by the VP Nexues support escalation team.',
            ),
            SizedBox(height: 8),
            LegalBody(
              'For privacy-related requests (access, correction, or deletion), you may also write to privacy@vpnexues.com.',
            ),
          ],
        ),
      ],
    );
  }
}
