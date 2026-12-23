import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../i18n/tr_text.dart';
import '../ui/legal_page.dart';

class PartnerTermsScreen extends StatelessWidget {
  const PartnerTermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalPage(
      title: 'Partner Terms of Service',
      children: [
        LegalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LegalHeading('VP Nexues Delivery Partner Terms'),
              SizedBox(height: 8),
              LegalBody('Effective date: 1 June 2026'),
              LegalBody('Last updated: 1 June 2026'),
              SizedBox(height: 12),
              LegalBody(
                'These Partner Terms of Service ("Terms") govern your access to and use of the VP Nexues Delivery Partner app (the "App") and your participation as an independent delivery partner ("Partner", "you") on the VP Nexues platform ("VP Nexues", "we", "us"). By registering, accessing, or using the App, you agree to these Terms.',
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        LegalSection(
          title: '1. Eligibility and registration',
          icon: LucideIcons.userCheck,
          children: [
            LegalBody('To use the App, you must:'),
            SizedBox(height: 8),
            LegalBullet('Be legally eligible to work and enter into a contract in India.'),
            LegalBullet('Be at least 18 years old (or the minimum legal age required for the vehicle you operate).'),
            LegalBullet('Hold a valid mobile number, identity documents, and any licences or permits required for deliveries and your vehicle.'),
            LegalBullet('Provide accurate, complete, and up-to-date information during registration and verification.'),
            SizedBox(height: 8),
            LegalBody(
              'VP Nexues may verify your identity, documents, vehicle, background, and bank details before or during your use of the platform. You may be asked to resubmit documents when they expire or when required by law or policy.',
            ),
          ],
        ),
        LegalSection(
          title: '2. Your account',
          icon: LucideIcons.keyRound,
          children: [
            LegalBullet('You are responsible for maintaining the confidentiality of your login credentials and OTPs.'),
            LegalBullet('Do not share your account, device access, or verification codes with anyone else.'),
            LegalBullet('You are responsible for activity that happens through your account, except where caused by our failure to provide reasonable security.'),
            LegalBullet('Notify VP Nexues support immediately if you suspect unauthorised access or misuse of your account.'),
          ],
        ),
        LegalSection(
          title: '3. Partner services and deliveries',
          icon: LucideIcons.bike,
          children: [
            LegalBody('As a Partner, you may receive pickup and delivery requests through the App. You agree to:'),
            SizedBox(height: 8),
            LegalBullet('Accept and complete orders you commit to, unless there is a genuine safety, legal, or operational reason not to.'),
            LegalBullet('Handle goods with care, follow pickup/delivery instructions, and maintain food/product safety and hygiene.'),
            LegalBullet('Use only the vehicle and documents registered and approved for your account.'),
            LegalBullet('Not tamper with, consume, misuse, or unlawfully retain any customer order or payment.'),
            LegalBullet('Follow applicable traffic, transport, labour, tax, and local laws while delivering.'),
          ],
        ),
        LegalSection(
          title: '4. Earnings, fees, and payouts',
          icon: LucideIcons.wallet,
          children: [
            LegalBullet('Earnings, incentives, penalties, and deductions (if any) are shown in the App and may vary by city, time, demand, distance, or campaign.'),
            LegalBullet('Payouts are made to the bank/UPI details you provide and are subject to successful verification and applicable settlement cycles.'),
            LegalBullet('You are responsible for reviewing your earnings and payout details and reporting discrepancies through in-app support promptly.'),
            LegalBullet('You are responsible for taxes or statutory contributions applicable to your earnings, unless the law requires VP Nexues to collect or deduct them.'),
            LegalBullet('VP Nexues may adjust payouts for cancellations, fraud, customer refunds, chargebacks, or incorrect payments where permitted by law and platform policy.'),
          ],
        ),
        LegalSection(
          title: '5. Conduct and platform integrity',
          icon: LucideIcons.badgeCheck,
          children: [
            LegalBody('You must not:'),
            SizedBox(height: 8),
            LegalBullet('Provide false documents or information, impersonate another person, or create duplicate accounts.'),
            LegalBullet('Harass, threaten, abuse, or discriminate against customers, merchants, or support staff.'),
            LegalBullet('Engage in fraud, fake GPS/location manipulation, order manipulation, or misuse of offers/incentives.'),
            LegalBullet('Use the App for any unlawful purpose or in a way that harms the platform, users, or public safety.'),
          ],
        ),
        LegalSection(
          title: '6. Safety and emergencies',
          icon: LucideIcons.siren,
          children: [
            LegalBullet('Your safety comes first. Do not take risks that endanger you or others to complete a delivery.'),
            LegalBullet('Use the in-app SOS or emergency features only for genuine emergencies.'),
            LegalBullet('Report accidents, safety incidents, or lost/damaged orders through the App or support as soon as possible.'),
            LegalBullet('Insurance or accident cover, where offered, is subject to the specific terms, eligibility, and exclusions communicated by VP Nexues or the insurer.'),
          ],
        ),
        LegalSection(
          title: '7. Suspension and termination',
          icon: LucideIcons.shieldAlert,
          children: [
            LegalBody('VP Nexues may suspend or terminate your access if:'),
            SizedBox(height: 8),
            LegalBullet('You violate these Terms, applicable law, or platform policies.'),
            LegalBullet('We detect fraud, safety risks, document issues, or repeated poor service.'),
            LegalBullet('We are required to do so by law, a regulator, or a law-enforcement request.'),
            SizedBox(height: 8),
            LegalBody(
              'You may stop using the App at any time. Outstanding obligations (including settlement of dues, return of company property, or cooperation with lawful investigations) may survive termination.',
            ),
          ],
        ),
        LegalSection(
          title: '8. Intellectual property and app use',
          icon: LucideIcons.fileText,
          children: [
            LegalBullet('The App, branding, content, and software are owned by VP Nexues or its licensors.'),
            LegalBullet('We grant you a limited, personal, non-transferable, revocable permission to use the App for partner services.'),
            LegalBullet('You may not copy, modify, reverse engineer, resell, or misuse the App except as permitted by law.'),
          ],
        ),
        LegalSection(
          title: '9. Disclaimers and liability',
          icon: LucideIcons.scale,
          children: [
            LegalBody(
              'The App is provided on an "as available" basis. We work to keep the platform reliable, but we do not guarantee uninterrupted or error-free operation, or a minimum number of orders.',
            ),
            SizedBox(height: 8),
            LegalBody(
              'To the extent permitted by law, VP Nexues is not liable for indirect, incidental, special, or consequential losses arising from your use of the App. Nothing in these Terms limits liability that cannot be limited under applicable law.',
            ),
          ],
        ),
        LegalSection(
          title: '10. Changes to these Terms',
          icon: LucideIcons.refreshCw,
          children: [
            LegalBody(
              'We may update these Terms from time to time. When we make material changes, we will notify you through the App or another appropriate channel. Continued use of the App after the effective date means you accept the updated Terms.',
            ),
          ],
        ),
        LegalSection(
          title: '11. Contact',
          icon: LucideIcons.mail,
          children: [
            LegalBody('For questions about these Terms or your partner account, contact:'),
            SizedBox(height: 8),
            LegalInfoRow(label: 'Support', value: 'support@vpnexues.com'),
            LegalInfoRow(label: 'In-app', value: 'Help & Support section in the VP Nexues Partner app'),
            LegalInfoRow(label: 'Grievance', value: 'grievance@vpnexues.com'),
          ],
        ),
      ],
    );
  }
}
