import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/login_screen.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/screens/signup_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/theme.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(
      prefs,
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          return http.Response(
            '[]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return http.Response(
          '{}',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }),
    ),
  );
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

  testWidgets('welcome screen uses the old branding and calls to action', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(SplashScreen(state: state)));

    expect(find.text('VP NEXUES'), findsOneWidget);
    expect(find.text('Delivery partner app'), findsOneWidget);
    expect(find.text('Fresh Deliveries'), findsOneWidget);
    expect(find.text('Delivery Partner App'), findsOneWidget);
    expect(find.text('GET STARTED'), findsOneWidget);
    expect(find.text('I ALREADY HAVE AN ACCOUNT'), findsOneWidget);
  });

  testWidgets('welcome actions keep signup and login destinations', (
    tester,
  ) async {
    final state = await _state();
    state.cities = [
      {'id': 'city_1', 'name': 'Kozhikode', 'state': 'KL'},
    ];

    await tester.pumpWidget(_app(SplashScreen(state: state)));
    await tester.ensureVisible(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('GET STARTED'));
    await _pumpRoute(tester);
    expect(find.byType(SignupScreen), findsOneWidget);

    await _reset(tester);
    await tester.pumpWidget(_app(SplashScreen(state: state)));
    await tester.ensureVisible(find.text('I ALREADY HAVE AN ACCOUNT'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('I ALREADY HAVE AN ACCOUNT'));
    await _pumpRoute(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('booting root gate shows the welcome screen immediately', (
    tester,
  ) async {
    final state = await _state();
    state.booting = true;
    await tester.pumpWidget(_app(RootGate(state: state)));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('GET STARTED'), findsOneWidget);
  });

  testWidgets('login screen exposes the old password and OTP tabs', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(
      find.text("Log in to see today's deliveries and payouts."),
      findsOneWidget,
    );
    expect(find.text('Mobile number'), findsWidgets);
    expect(find.text('Password'), findsWidgets);
    expect(find.text('One-time code'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('LOG IN'), findsOneWidget);
    expect(find.text('Log in with fingerprint'), findsOneWidget);
    expect(find.text('Keep me logged in on this phone'), findsOneWidget);
    expect(find.text('Need help?'), findsOneWidget);
    expect(find.text('CREATE A PARTNER ACCOUNT'), findsOneWidget);
  });

  testWidgets('login switches to the one-time code tab', (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));

    await tester.tap(find.text('One-time code'));
    await tester.pumpAndSettle();

    expect(find.text('SEND CODE'), findsOneWidget);
    expect(
      find.text("We'll text a 6-digit one-time code to this number."),
      findsOneWidget,
    );
    expect(find.text('Your password'), findsNothing);
    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('login registration action opens signup', (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.ensureVisible(find.text('CREATE A PARTNER ACCOUNT'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('CREATE A PARTNER ACCOUNT'));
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
      await tester.ensureVisible(find.text('I ALREADY HAVE AN ACCOUNT'));
      expect(tester.takeException(), isNull);
      expect(find.text('I ALREADY HAVE AN ACCOUNT'), findsOneWidget);
    },
  );

  testWidgets('invalid login phone shows an old-style toast validation', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.tap(find.text('LOG IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('Enter a valid international mobile number'),
      findsOneWidget,
    );
  });

  testWidgets('login requires a password when using the password tab', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(LoginScreen(state: state)));
    await tester.enterText(find.byType(TextField).first, '9876543210');
    await tester.tap(find.text('LOG IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Enter your password'), findsOneWidget);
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
    expect(find.text('LOG IN'), findsOneWidget);
  });
}
