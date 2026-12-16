import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api_client.dart';
import 'core/session_lifecycle.dart';
import 'l10n/generated/app_localizations.dart';
import 'screens/root_gate.dart';
import 'state/app_state.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Start Firebase init immediately, but don't block first paint on it.
  final firebaseReady = Firebase.initializeApp();
  final prefs = await SharedPreferences.getInstance();

  final api = ApiClient(prefs);
  final state = AppState(api);
  runApp(PartnerApp(state: state));

  // Start boot after the first frame so the splash UI paints immediately.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    state.boot();
  });

  // Ensure Firebase finishes initializing for OTP flows.
  try {
    await firebaseReady;
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }
}

class PartnerApp extends StatelessWidget {
  const PartnerApp({super.key, required this.state});

  /// Canonical app title used by the localized build (HEAD).
  static const String title = 'VP Nexues Partner';

  /// Compact branding retained from origin/anees.
  static const String legacyTitle = 'VPNEXUES Partner';

  final AppState state;

  @override
  Widget build(BuildContext context) {
    // Rebuilds the whole app when AppState notifies (e.g. after the user
    // applies a new language and loadMe() refreshes the settings).
    // The title is the canonical 'VP Nexues Partner' from both sides; the
    // shorter 'VPNEXUES Partner' label remains available as legacyTitle.
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: title,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          // Screens use a fixed 412x915 design canvas, so very large phone
          // font sizes push text out of its boxes. Cap the text scale at 1.0.
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: child!,
          ),
          locale: state.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SessionLifecycle(
            state: state,
            child: RootGate(state: state),
          ),
        );
      },
    );
  }
}