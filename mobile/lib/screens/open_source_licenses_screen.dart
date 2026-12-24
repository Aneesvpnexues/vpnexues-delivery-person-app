import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../i18n/tr_text.dart';
import '../ui/design.dart';
import '../ui/legal_page.dart';

class OpenSourceLicensesScreen extends StatelessWidget {
  const OpenSourceLicensesScreen({super.key});

  static const _libraries = [
    'Flutter & Dart SDK',
    'firebase_core / firebase_auth',
    'supabase_flutter',
    'dio / http',
    'flutter_map / latlong2',
    'geolocator',
    'flutter_secure_storage / shared_preferences',
    'flutter_local_notifications',
    'image_picker / mobile_scanner',
    'url_launcher',
    'lucide_icons_flutter / flutter_svg',
  ];

  @override
  Widget build(BuildContext context) {
    return LegalPage(
      title: 'Open-source licences',
      children: [
        const LegalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LegalHeading('Open-source software'),
              SizedBox(height: 8),
              LegalBody(
                'The VP Nexues Delivery Partner app is built with Flutter and uses open-source libraries. We are grateful to the developers and communities who maintain these projects.',
              ),
              SizedBox(height: 8),
              LegalBody(
                'The licences below include the notices required by the open-source packages included in this app.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LegalSection(
          title: 'Key libraries',
          icon: LucideIcons.packageOpen,
          children: [
            LegalBody('This app includes open-source software such as:'),
            SizedBox(height: 8),
            for (final name in _libraries) LegalBullet(name),
            SizedBox(height: 4),
            LegalBody(
              'The full list of packages and their licence texts is available in the built-in licence view.',
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () {
              showLicensePage(
                context: context,
                applicationName: 'VP Nexues Partner',
                applicationVersion: '1.0.0+3',
                applicationLegalese: '© 2026 VP Nexues. All rights reserved.',
              );
            },
            icon: const Icon(LucideIcons.scrollText, size: 18),
            label: const Text(
              'VIEW ALL LICENCES',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: C.green,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const LegalSection(
          title: 'Notice',
          icon: LucideIcons.info,
          children: [
            LegalBody(
              'Open-source licences apply to their respective components. VP Nexues trademarks, branding, and proprietary app content are not covered by those open-source licences.',
            ),
          ],
        ),
      ],
    );
  }
}
