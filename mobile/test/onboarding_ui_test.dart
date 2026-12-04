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

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: buildTheme(),
  home: Builder(
    builder: (context) => reduceMotion
        ? MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child,
          )
        : child,
  ),
);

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

  testWidgets('welcome screen shows the branded hero and both actions', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(SplashScreen(state: state)));

    expect(find.text('VP NEXUES'), findsOneWidget);
    expect(find.text('Delivery Partner App'), findsOneWidget);
    expect(find.text('DELIVER FRESH. DELIVER JOY.'), findsOneWidget);
    expect(find.text('Fresh Deliveries'), findsOneWidget);
    expect(
      find.text(
        'Every journey brings something good.\n'
        'Your next delivery starts here.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('welcome-hero-card')), findsNothing);
    expect(find.byKey(const Key('welcome-hero-artwork')), findsOneWidget);
    expect(find.byKey(const Key('welcome-title-accent')), findsOneWidget);
    expect(find.byKey(const Key('delivery-rider-art')), findsOneWidget);
    expect(find.text('GET STARTED'), findsOneWidget);
    expect(find.text('I ALREADY HAVE AN ACCOUNT'), findsOneWidget);

    Image logo() => tester.widget<Image>(
      find.descendant(
        of: find.byKey(const Key('welcome-logo')),
        matching: find.byType(Image),
      ),
    );
    Image rider() =>
        tester.widget<Image>(find.byKey(const Key('delivery-rider-art')));
    expect(logo().image, isA<AssetImage>());
    expect(
      (logo().image as AssetImage).assetName,
      'assets/vpnexues_official_logo.png',
    );
    expect(
      (rider().image as AssetImage).assetName,
      'assets/vpnexues_delivery_hero.png',
    );
  });

  testWidgets('welcome logo fades and scales in over 600ms', (tester) async {
    final state = await _state();
    await tester.pumpWidget(_app(SplashScreen(state: state)));

    double logoScale() => tester
        .widget<Transform>(find.byKey(const Key('welcome-logo-scale')))
        .transform
        .storage[0];
    double logoOpacity() => tester
        .widget<Opacity>(find.byKey(const Key('welcome-logo-fade')))
        .opacity;

    expect(logoOpacity(), 0);
    expect(logoScale(), closeTo(.94, .001));
    await tester.pump(const Duration(milliseconds: 300));
    expect(logoOpacity(), greaterThan(0));
    expect(logoOpacity(), lessThan(1));
    expect(logoScale(), greaterThan(.94));
    await tester.pump(const Duration(milliseconds: 300));
    expect(logoOpacity(), 1);
    expect(logoScale(), closeTo(1, .001));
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

  testWidgets('booting welcome screen shows the spinner instead of actions', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const SplashScreen(loading: true)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('GET STARTED'), findsNothing);
    expect(find.text('I ALREADY HAVE AN ACCOUNT'), findsNothing);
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
    final errors = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final message = details.exceptionAsString();
      if (!message.contains('HTTP') && !message.contains('Request failed')) {
        errors.add(message.split('\n').first);
      }
    };
    addTearDown(() => FlutterError.onError = previous);
    addTearDown(tester.view.reset);

    for (final size in [
      const Size(360, 800),
      const Size(390, 844),
      const Size(412, 915),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final screen in [
        SplashScreen(state: state),
        LoginScreen(state: state),
      ]) {
        await tester.pumpWidget(_app(screen));
        await tester.pump(const Duration(milliseconds: 50));
        expect(errors, isEmpty, reason: '$size ${screen.runtimeType}: $errors');
      }
    }

    FlutterError.onError = previous;
  });

  testWidgets('welcome hero floats subtly and respects reduced motion', (
    tester,
  ) async {
    final state = await _state();
    await tester.pumpWidget(_app(SplashScreen(state: state)));
    await tester.pump(const Duration(milliseconds: 700));

    final rider = find.byKey(const Key('delivery-rider-art'));
    expect(rider, findsOneWidget);
    expect(find.byKey(const Key('delivery-pin')), findsNothing);

    final floatBefore = tester.getRect(rider);
    await tester.pump(const Duration(milliseconds: 1300));
    final floatAfter = tester.getRect(rider);
    expect(floatAfter.left, closeTo(floatBefore.left, 0.5));
    expect((floatAfter.top - floatBefore.top).abs(), greaterThan(5));
    expect((floatAfter.top - floatBefore.top).abs(), lessThan(9));

    await _reset(tester);
    await tester.pumpWidget(
      _app(SplashScreen(state: state), reduceMotion: true),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final staticBefore = tester.getRect(rider);
    await tester.pump(const Duration(milliseconds: 1800));
    final staticAfter = tester.getRect(rider);
    expect(staticAfter.left, closeTo(staticBefore.left, 0.5));
    expect(staticAfter.top, closeTo(staticBefore.top, 0.5));
  });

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
