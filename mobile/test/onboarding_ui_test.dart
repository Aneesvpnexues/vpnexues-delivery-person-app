import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/login_screen.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/screens/signup_screen.dart';
import 'package:vpnexues_partner/screens/support_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/theme.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs));
}

Widget _app(Widget child) => MaterialApp(theme: buildTheme(), home: child);

Future<void> _pumpRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _reset(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final font in [
      'Inter-Regular',
      'Inter-Medium',
      'Inter-SemiBold',
      'Inter-Bold',
      'Inter-ExtraBold',
      'Inter-Black',
    ]) {
      final bytes = await File('assets/fonts/$font.ttf').readAsBytes();
      final loader = FontLoader('Inter')
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  });

  testWidgets('welcome screen uses official branding and the produce hero', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(SplashScreen(state: state)));

    expect(find.text('VP NEXUES'), findsOneWidget);
    expect(find.text('DELIVERY PARTNER'), findsOneWidget);
    expect(find.byKey(const Key('welcome-headline')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('welcome-headline')))
          .textSpan!
          .toPlainText(),
      'Fresh deliveries,\nmade easy',
    );
    expect(
      find.text(
        'Deliver farm-fresh fruits and vegetables to every doorstep with speed, care, and confidence.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('welcome-hero-artwork')), findsOneWidget);
    expect(find.byKey(const Key('welcome-hero-asset')), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Already a partner?'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);

    Image logo() => tester.widget<Image>(
      find.descendant(
        of: find.byKey(const Key('welcome-logo')),
        matching: find.byType(Image),
      ),
    );
    Image hero() =>
        tester.widget<Image>(find.byKey(const Key('welcome-hero-asset')));
    expect(logo().image, isA<AssetImage>());
    expect(
      (logo().image as AssetImage).assetName,
      'assets/vpnexues_official_logo.png',
    );
    expect(
      (hero().image as AssetImage).assetName,
      'assets/images/welcome_hero.png',
    );
  });

  testWidgets('welcome actions keep signup and login destinations', (
    tester,
  ) async {
    final state = await _state();
    state.cities = [
      {'id': 'city_1', 'name': 'Kozhikode', 'state': 'KL'},
    ];

    await tester.pumpWidget(_app(SplashScreen(state: state)));
    await tester.ensureVisible(find.byKey(const Key('welcome-get-started')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('welcome-get-started')));
    await _pumpRoute(tester);
    expect(find.byType(SignupScreen), findsOneWidget);

    await _reset(tester);
    await tester.pumpWidget(_app(SplashScreen(state: state)));
    await tester.ensureVisible(find.byKey(const Key('welcome-sign-in')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('welcome-sign-in')));
    await _pumpRoute(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('booting welcome screen shows the spinner instead of actions', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const SplashScreen(loading: true)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key('welcome-get-started')), findsNothing);
    expect(find.byKey(const Key('welcome-sign-in')), findsNothing);
  });

  testWidgets('login screen exposes only OTP sign-in affordances', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(
      find.textContaining('securely access your partner account'),
      findsOneWidget,
    );
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    expect(find.text('Forgot password?'), findsNothing);
    expect(find.text('SEND OTP'), findsOneWidget);
    expect(find.text('SECURE PHONE VERIFICATION'), findsOneWidget);
    expect(find.text('New to VP Nexues?'), findsOneWidget);
    expect(find.text('CREATE PARTNER ACCOUNT'), findsOneWidget);
  });
  testWidgets('login offers Firebase OTP only, without legacy controls', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    expect(find.text('SEND OTP'), findsOneWidget);
    expect(find.text('SECURE PHONE VERIFICATION'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    expect(find.text('One-time code'), findsNothing);
    expect(find.text('Forgot password?'), findsNothing);
    expect(find.text('Fingerprint unlock'), findsNothing);
  });

  testWidgets('pre-login help gives account support guidance', (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.tap(find.text('Need help?'));
    await tester.pump();
    expect(find.text('Need help signing in?'), findsOneWidget);
    expect(
      find.textContaining('registered to your partner account'),
      findsOneWidget,
    );
    expect(find.byType(SupportScreen), findsNothing);
  });

  testWidgets('login registration action opens signup', (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.ensureVisible(find.text('CREATE PARTNER ACCOUNT'));
    await tester.tap(find.text('CREATE PARTNER ACCOUNT'));
    await _pumpRoute(tester);
    expect(find.byType(SignupScreen), findsOneWidget);
  });
  testWidgets('welcome and login fit common phone sizes', (tester) async {
    final state = await _state();
    addTearDown(tester.view.reset);

    for (final size in [
      const Size(320, 620),
      const Size(360, 800),
      const Size(390, 844),
      const Size(412, 915),
      const Size(480, 960),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final screen in [
        SplashScreen(state: state),
        LoginScreen(state: state),
      ]) {
        await tester.pumpWidget(_app(screen));
        await tester.pump(const Duration(milliseconds: 50));
        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason: '$size ${screen.runtimeType}: $exception',
        );
      }
    }
  });

  testWidgets(
    'welcome stays scrollable and overflow-free at large text scale',
    (tester) async {
      final state = await _state();
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.5)),
              child: SplashScreen(state: state),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('welcome-sign-in')));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('welcome-sign-in')), findsOneWidget);
    },
  );

  testWidgets('invalid login phone is shown inline and clears on edit', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.tap(find.text('SEND OTP'));
    await tester.pump();
    expect(find.byKey(const Key('mobile-error')), findsOneWidget);
    expect(
      find.text('Enter a valid mobile number for the selected country.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.pump();
    expect(find.byKey(const Key('mobile-error')), findsNothing);
  });
  testWidgets('login stays stable with keyboard and scaled text', (
    tester,
  ) async {
    final state = await _state();
    addTearDown(tester.view.reset);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: LoginScreen(state: state),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.text('SEND OTP'), findsOneWidget);
  });
}
