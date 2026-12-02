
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

  await _initializeFirebase();

  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs);
  final state = AppState(api);

  runApp(PartnerApp(state: state));
  state.boot();
}

/// Initializes Firebase without blocking app startup.
///
/// On web, `Firebase.initializeApp()` throws when no `FirebaseOptions` are
/// provided ("FirebaseOptions cannot be null when creating the default app"),
/// which used to abort `main()` before `runApp()` and leave a blank white page.
/// Firebase is only needed for phone OTP, so a failure here is logged and the
/// rest of the app still boots.
///
/// To enable phone OTP, configure the project and pass the generated options:
///   dart pub global activate flutterfire_cli
///   flutterfire configure
/// then use:
///   await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp();
  } catch (error, stackTrace) {
    debugPrint(
      'Firebase is not configured; continuing without it. '
      'Phone sign-in will be unavailable.\n$error\n$stackTrace',
    );
  }
}

class PartnerApp extends StatelessWidget {
  const PartnerApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'VP Nexues Partner',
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
