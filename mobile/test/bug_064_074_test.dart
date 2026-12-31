import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/firebase_phone_auth.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/document_upload_screen.dart';
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/order_detail_screen.dart';
import 'package:vpnexues_partner/screens/otp_screen.dart';
import 'package:vpnexues_partner/screens/set_password_screen.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/design.dart';
import 'package:vpnexues_partner/ui/theme.dart';

Future<void> _loadInter() async {
  for (final f in [
    'Inter-Regular',
    'Inter-Medium',
    'Inter-SemiBold',
    'Inter-Bold',
    'Inter-ExtraBold',
    'Inter-Black',
  ]) {
    final bytes = await File('assets/fonts/$f.ttf').readAsBytes();
    final loader = FontLoader('Inter')
      ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

class _FakeOtpService extends PhoneOtpService {
  int sendCalls = 0;
  final List<int?> seenResendTokens = [];

  @override
  Future<FirebasePhoneSendResult> sendCode({
    required String phoneNumber,
    int? resendToken,
    void Function(FirebasePhoneOtpResult result)? onAutoVerified,
  }) async {
    sendCalls += 1;
    seenResendTokens.add(resendToken);
    return FirebasePhoneSendResult(
      verificationId: 'vid-$sendCalls',
      resendToken: 100 + sendCalls,
    );
  }
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('BUG-064 & BUG-066: OtpScreen renders immediately with pending send and Resend requests a fresh code', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(ApiClient(prefs));
    final otpSvc = _FakeOtpService();
    final initialCompleter = Completer<FirebasePhoneSendResult>();

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: OtpScreen(
        state: state,
        phone: '+919014893247',
        purpose: 'signup',
        initialSendFuture: initialCompleter.future,
        otpService: otpSvc,
      ),
    ));
    await tester.pump();

    // BUG-064: Page opens immediately while initial OTP send is still in flight.
    expect(find.text('Verify mobile'), findsOneWidget);
    expect(find.text('Sending verification code to your mobile…'), findsOneWidget);

    initialCompleter.complete(const FirebasePhoneSendResult(verificationId: 'vid-0', resendToken: 99));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sending verification code to your mobile…'), findsNothing);

    // BUG-066: Wait out 60s cooldown then tap Resend -> must omit old resendToken (null).
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(find.text('Resend'));
    await tester.pump();

    expect(otpSvc.sendCalls, 1);
    expect(otpSvc.seenResendTokens, [null]);
    expect(find.text('Resend in 60s'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('BUG-067: Create Password prompts for empty confirm password instead of mismatch', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(ApiClient(prefs));

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SetPasswordScreen(state: state),
    ));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'Strong@123');
    await tester.pump();

    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Please enter the confirm password'), findsWidgets);
    expect(find.text("The two passwords don't match"), findsNothing);
    expect(find.text('Passwords do not match'), findsNothing);

    ScaffoldMessenger.of(
      tester.element(find.byType(SetPasswordScreen)),
    ).clearSnackBars();
    await tester.pumpAndSettle();

    // Only when both fields are populated and differ does mismatch appear.
    await tester.enterText(fields.at(1), 'Different@1');
    await tester.pump();
    await tester.ensureVisible(find.text('SAVE & CONTINUE'));
    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text("The two passwords don't match"), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('BUG-068 & BUG-069: Revisiting uploaded Aadhaar shows status and Delete option', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    var deleteCalled = false;
    final client = MockClient((req) async {
      if (req.method == 'DELETE' && req.url.path.endsWith('/v1/documents/aadhaar')) {
        deleteCalled = true;
        return http.Response('{"ok":true}', 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: DocumentUploadScreen(
        state: state,
        type: 'aadhaar',
        existing: const {
          'id': 'doc-1',
          'type': 'aadhaar',
          'status': 'in_review',
          'numberMasked': 'XXXX XXXX 1234',
        },
      ),
    ));
    await tester.pumpAndSettle();

    // BUG-068: Saved Aadhaar shows 'In review' + 'Aadhaar card uploaded', not 'Not selected'.
    expect(find.text('In review'), findsOneWidget);
    expect(find.text('Aadhaar card uploaded'), findsOneWidget);
    expect(find.text('Not selected'), findsNothing);

    // BUG-069: Replace photo and Delete icon are visible and deleting removes the document.
    expect(find.text('Replace photo'), findsOneWidget);
    final deleteBtn = find.byIcon(LucideIcons.trash2);
    expect(deleteBtn, findsOneWidget);

    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    expect(find.text('Delete Aadhaar card?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(deleteCalled, isTrue);
    expect(find.text('Not selected'), findsOneWidget);
    expect(find.text('Take photo / Gallery'), findsOneWidget);
  });

  testWidgets('BUG-070: SOS Emergency contact validation renders inline inside the modal without SnackBar overlap', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.method == 'GET' && req.url.path.endsWith('/v1/emergency-contacts')) {
        return http.Response('[]', 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SosScreen(state: state),
    ));
    await _pumpFrames(tester);

    await tester.ensureVisible(find.text('ADD'));
    await tester.tap(find.text('ADD'));
    await _pumpFrames(tester);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1234566');
    await tester.enterText(fields.at(1), '1234567890');
    await tester.tap(find.text('SAVE CONTACT'));
    await _pumpFrames(tester, 4);

    final modal = find.byType(Modal);
    expect(
      find.descendant(of: modal, matching: find.textContaining('letters only')),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('BUG-071 & BUG-072: OrderDetailScreen spaces actions and handles 403 on Call gracefully', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders/ord-1')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-1',
            'orderCode': 'VPN-02077',
            'status': 'assigned',
            'customerName': 'Trial Customer',
            'customerPhoneMasked': '+91 ••••• 00000',
            'dropAddress': '12, Demo Street',
            'payBasePaise': 4500,
            'payDistancePaise': 1800,
            'tipPaise': 2000,
            'crates': [],
            'timeline': [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-1/call')) {
        return http.Response('{}', 403);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: OrderDetailScreen(state: state, orderId: 'ord-1'),
    ));
    await tester.pumpAndSettle();

    // BUG-071: Clear spacing between primary button and bottom link.
    final acceptRect = tester.getRect(find.byType(Btn).last);
    final secondaryRect = tester.getRect(find.text('Report a problem with this order'));
    expect(secondaryRect.top - acceptRect.bottom, greaterThanOrEqualTo(18.0));

    // BUG-072: 403 from /call falls back cleanly to masked number notice instead of "Request failed (403)".
    await tester.tap(find.byIcon(LucideIcons.phone));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('403'), findsNothing);
    expect(
      find.text('Masked calling via +91 ••••• 00000 is not active on this server yet.'),
      findsOneWidget,
    );
  });

  testWidgets('BUG-073 & BUG-074: HandOverScreen handles 403 on Call Trial and displays delivery code error inline without overlap', (tester) async {
    await tester.runAsync(_loadInter);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/orders/ord-1')) {
        return http.Response(
          jsonEncode({
            'id': 'ord-1',
            'orderCode': 'VPN-02077',
            'status': 'arrived',
            'customerName': 'Trial Customer',
            'customerPhoneMasked': '+91 ••••• 00000',
            'crates': [
              {'id': 'c1', 'position': 1, 'label': 'Crate 1', 'trialQr': 'TRIAL-1'},
              {'id': 'c2', 'position': 2, 'label': 'Crate 2', 'trialQr': 'TRIAL-2'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path.endsWith('/v1/orders/ord-1/call')) {
        return http.Response('{}', 403);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(ApiClient(prefs, httpClient: client));
    tester.view.physicalSize = const Size(kDesignW, kDesignH + 45);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HandOverScreen(state: state, orderId: 'ord-1'),
    ));
    await tester.pumpAndSettle();

    // BUG-074: Wrong code shows inline error cleanly without SnackBar overlap.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1');
    await tester.enterText(fields.at(1), '2');
    await tester.enterText(fields.at(2), '4');
    await tester.enterText(fields.at(3), '5');
    await tester.pump();

    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pump();

    const errText = 'Delivery code is incorrect. Trial orders use 7391.';
    expect(find.text(errText), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    final errRect = tester.getRect(find.text(errText));
    final sectionHeaderRect = tester.getRect(find.text('CUSTOMER NOT ANSWERING?'));
    expect(errRect.bottom, lessThanOrEqualTo(sectionHeaderRect.top));

    // BUG-073: Tapping Call Trial when backend returns 403 does not display 403 error.
    await tester.tap(find.text('Call Trial'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('403'), findsNothing);
    expect(
      find.text('Masked calling via +91 ••••• 00000 is not active on this server yet.'),
      findsOneWidget,
    );
  });
}
