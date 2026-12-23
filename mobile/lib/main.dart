import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/api_client.dart';
import 'core/delivery_order_listener.dart';
import 'core/firebase_startup.dart';
import 'core/session_lifecycle.dart';
import 'l10n/generated/app_localizations.dart';
import 'screens/root_gate.dart';
import 'state/app_state.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const localDemoEnabled = bool.fromEnvironment(
    'DELIVERY_LOCAL_DEMO',
    // Demo settings live only in memory. Normal debug builds should exercise
    // authenticated persistence unless the developer explicitly opts in.
    defaultValue: false,
  );
  if (kDebugMode && localDemoEnabled) {
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(ApiClient.localDemo(prefs));
    runApp(PartnerApp(state: state));
    WidgetsBinding.instance.addPostFrameCallback((_) => state.boot());
    return;
  }

  // Firebase is optional at startup. A missing or invalid client configuration
  // must never stop the app from restoring a stored partner session.
  final firebase = await initializeFirebaseSafely();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(ApiClient(prefs));
  state.applyFirebaseStartup(firebase);
  runApp(PartnerApp(state: state));

  // Start boot after the first frame so the splash UI paints immediately.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    state.boot();
  });

  // Initialize Supabase in the background (realtime delivery-order requests).
  // Do not block app startup on this network/config step.
  () async {
    try {
      final raw = await rootBundle.loadString('assets/config/supabase.json');
      final cfg = jsonDecode(raw) as Map<String, dynamic>;
      final url = (cfg['SUPABASE_URL'] ?? '').toString().trim();
      final key = (cfg['SUPABASE_ANON_KEY'] ?? '').toString().trim();
      if (url.isNotEmpty && key.isNotEmpty) {
        await Supabase.initialize(url: url, publishableKey: key);
        // If session was restored before Supabase was ready, attach listener now.
        if (state.partner != null && state.online) {
          try {
            await DeliveryOrderListener.instance.setOnline(
              true,
              partnerId: (state.partner?['id'] ?? '').toString(),
            );
          } catch (e) {
            debugPrint('Delivery order listener setup after Supabase init failed: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Supabase init failed: $e');
    }
  }();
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
          darkTheme: buildDarkTheme(),
          themeMode: state.isDarkMode ? ThemeMode.dark : ThemeMode.light,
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
