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

const bool kSkipAuthForReview = bool.fromEnvironment('SKIP_AUTH_FOR_REVIEW', defaultValue: false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 2. Initialize Firebase
  // In review mode we skip Firebase/network auth dependencies where possible.
  if (!kSkipAuthForReview) {
    await Firebase.initializeApp();
  }
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs)..reviewMode = kSkipAuthForReview;
  final state = AppState(api, reviewMode: kSkipAuthForReview);
  runApp(PartnerApp(state: state));
  if (kSkipAuthForReview) {
    state.startReviewSession();
  } else {
    state.boot();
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