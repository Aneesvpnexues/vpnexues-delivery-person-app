import 'dart:convert';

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

class PartnerApp extends StatefulWidget {
  const PartnerApp({super.key, required this.state});

  /// Canonical app title used by the localized build (HEAD).
  static const String title = 'VP Nexues Partner';

  /// Compact branding retained from origin/anees.
  static const String legacyTitle = 'VPNEXUES Partner';

  final AppState state;

  @override
  State<PartnerApp> createState() => _PartnerAppState();
}

class _PartnerAppState extends State<PartnerApp> {
  Locale? _locale;

  @override
  void initState() {
    super.initState();
    _locale = widget.state.locale;
    widget.state.addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(covariant PartnerApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
      _locale = widget.state.locale;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  /// Only rebuild the app shell when the language actually changes; every
  /// other AppState notification is handled by the screens that care.
  void _onStateChanged() {
    final next = widget.state.locale;
    if (next != _locale && mounted) {
      setState(() => _locale = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The title is the canonical 'VP Nexues Partner' from both sides; the
    // shorter 'VPNEXUES Partner' label remains available as legacyTitle.
    return MaterialApp(
      title: PartnerApp.title,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Screens use a fixed 412x915 design canvas, so very large phone
      // font sizes push text out of its boxes. Cap the text scale at 1.0.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.0,
        child: child!,
      ),
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: SessionLifecycle(
        state: widget.state,
        child: RootGate(state: widget.state),
      ),
    );
  }
}