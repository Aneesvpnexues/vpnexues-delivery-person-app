import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/screens/verification_dashboard_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Map<String, dynamic> documents({
  List<Map<String, dynamic>> records = const [],
  List<String> required = const ['license', 'selfie'],
  int? verifiedCount,
  int? requiredCount,
}) => {
  'documents': records,
  'requiredDocuments': required,
  'verifiedCount':
      verifiedCount ?? records.where((d) => d['status'] == 'verified').length,
  'requiredCount': requiredCount ?? required.length,
  'missing': required
      .where((type) => !records.any((d) => d['type'] == type))
      .toList(),
};

Future<AppState> makeState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: client),
  );
  await state.api.setTokens({
    'accessToken': 'test-access-token',
    'refreshToken': 'test-refresh-token',
    'expiresIn': 300,
  });
  state.partner = {
    'id': 'partner-1',
    'status': 'onboarding',
    'kycStatus': 'in_review',
  };
  return state;
}

http.Response response(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'Content-Type': 'application/json'},
);

void main() {
  testWidgets(
    'shows backend statuses, missing requirements and computed progress',
    (tester) async {
      final state = await makeState(
        MockClient(
          (request) async => response(
            200,
            documents(
              records: [
                {
                  'type': 'license',
                  'status': 'in_review',
                  'submittedAt': '2026-11-20T10:00:00Z',
                },
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: VerificationDashboardScreen(state: state)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your application is under review'), findsOneWidget);
      expect(find.text('In review'), findsWidgets);
      expect(find.text('Selfie'), findsOneWidget);
      expect(find.text('Missing'), findsOneWidget);
      expect(find.text('0 of 2 required documents verified'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'rejection reason and action button are shown from backend data',
    (tester) async {
      final state = await makeState(
        MockClient(
          (request) async => response(
            200,
            documents(
              records: [
                {
                  'type': 'license',
                  'status': 'rejected',
                  'rejectionReason': 'Image is not readable',
                },
              ],
              required: ['license'],
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: VerificationDashboardScreen(state: state)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Image is not readable'), findsOneWidget);
      expect(find.text('Resubmit'), findsOneWidget);
      expect(find.text('Needs action'), findsOneWidget);
    },
  );

  testWidgets('distinguishes expired and upcoming expiry dates', (tester) async {
    final expiry = DateTime.now().add(const Duration(days: 12));
    final date =
        '${expiry.year.toString().padLeft(4, '0')}-${expiry.month.toString().padLeft(2, '0')}-${expiry.day.toString().padLeft(2, '0')}';
    final state = await makeState(
      MockClient(
        (request) async => response(
          200,
          documents(
            required: ['expired_doc', 'renewal_doc'],
            records: [
              {'type': 'expired_doc', 'status': 'expired', 'validUntil': '2020-01-01'},
              {'type': 'renewal_doc', 'status': 'verified', 'validUntil': date, 'expiringSoon': true},
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: VerificationDashboardScreen(state: state)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('Expiring soon'), findsOneWidget);
    expect(find.text('Renew'), findsOneWidget);
    expect(find.text('1 of 2 required documents verified'), findsOneWidget);
  });

  testWidgets('resubmit action opens the existing upload screen', (tester) async {
    final state = await makeState(
      MockClient(
        (request) async => response(
          200,
          documents(
            required: ['license'],
            records: [
              {'type': 'license', 'status': 'rejected', 'rejectionReason': 'Retake the photo'},
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: VerificationDashboardScreen(state: state)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resubmit'));
    await tester.pumpAndSettle();
    expect(find.text('SUBMIT FOR REVIEW'), findsOneWidget);
  });

  testWidgets('initial API error is recoverable using retry', (tester) async {
    var calls = 0;
    final state = await makeState(
      MockClient((request) async {
        calls++;
        if (calls == 1) {
          return response(503, {
            'error': {'code': 'OFFLINE', 'message': 'Server unavailable'},
          });
        }
        return response(200, documents(required: [], records: []));
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: VerificationDashboardScreen(state: state)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verification details unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      find.text('No required documents were returned for this account.'),
      findsOneWidget,
    );
    expect(calls, 2);
  });

  testWidgets('refresh reloads both profile and verification data', (
    tester,
  ) async {
    var documentCalls = 0;
    final state = await makeState(
      MockClient((request) async {
        if (request.url.path == '/v1/documents') {
          documentCalls++;
          return response(200, documents(required: [], records: []));
        }
        if (request.url.path == '/v1/me') {
          return response(200, {
            'id': 'partner-1',
            'fullName': 'Test Partner',
            'status': 'onboarding',
            'kycStatus': 'not_started',
          });
        }
        return response(200, {});
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: VerificationDashboardScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Refresh verification status'));
    await tester.pumpAndSettle();

    expect(documentCalls, 2);
    expect(state.kycStatus, 'not_started');
  });

  testWidgets(
    'My Documents opens the dashboard and does not default to Aadhaar',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = await makeState(
        MockClient(
          (request) async => response(
            200,
            documents(
              records: [
                {'type': 'passport', 'status': 'in_review'},
              ],
              required: ['passport'],
            ),
          ),
        ),
      );
      await tester.pumpWidget(MaterialApp(home: DocsScreen(state: state)));
      await tester.pumpAndSettle();

      expect(find.text('passport'), findsOneWidget);
      expect(find.text('Aadhaar card'), findsNothing);
      await tester.tap(find.text('Verification dashboard'));
      await tester.pumpAndSettle();
      expect(find.byType(VerificationDashboardScreen), findsOneWidget);
    },
  );

  testWidgets(
    'account switch clears prior document data before loading new identity',
    (tester) async {
      var calls = 0;
      final state = await makeState(
        MockClient((request) async {
          calls++;
          final reason = calls == 1
              ? 'Partner one reason'
              : 'Partner two reason';
          return response(
            200,
            documents(
              records: [
                {
                  'type': 'license',
                  'status': 'rejected',
                  'rejectionReason': reason,
                },
              ],
              required: ['license'],
            ),
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: VerificationDashboardScreen(state: state)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Partner one reason'), findsOneWidget);

      await state.api.setTokens({
        'accessToken': 'partner-two-access-token',
        'refreshToken': 'partner-two-refresh-token',
        'expiresIn': 300,
      });
      state.partner = {
        'id': 'partner-2',
        'status': 'onboarding',
        'kycStatus': 'in_review',
      };
      state.notifyListeners();
      await tester.pumpAndSettle();

      expect(find.text('Partner one reason'), findsNothing);
      expect(find.text('Partner two reason'), findsOneWidget);
      expect(calls, 2);
    },
  );

  testWidgets('dashboard remains scrollable at a narrow Android width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final required = List.generate(8, (index) => 'document_$index');
    final state = await makeState(
      MockClient(
        (request) async => response(
          200,
          documents(
            records: required
                .map((type) => {'type': type, 'status': 'in_review'})
                .toList(),
            required: required,
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: VerificationDashboardScreen(state: state)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
