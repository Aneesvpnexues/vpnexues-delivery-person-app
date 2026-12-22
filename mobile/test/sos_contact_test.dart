import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api);
}

Future<void> openContactForm(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(MaterialApp(home: SosScreen(state: state)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.ensureVisible(find.text('ADD'));
  await tester.tap(find.text('ADD'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(find.byType(TextField).first, 'Alex Example');
  await tester.enterText(find.byType(TextField).last, '+12345678901');
}

void main() {
  testWidgets(
    'a failed emergency contact save is safe and does not reload contacts',
    (tester) async {
      var getCalls = 0;
      var postCalls = 0;
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/emergency-contacts' &&
              request.method == 'GET') {
            getCalls++;
            return http.Response('[]', 200);
          }
          if (request.url.path == '/api/v1/emergency-contacts' &&
              request.method == 'POST') {
            postCalls++;
            return jsonResponse(500, {
              'error': {
                'code': 'DATABASE_UNAVAILABLE',
                'message': 'BadSqlGrammarException: internal query details',
              },
            });
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );

      await openContactForm(tester, state);
      await tester.tap(find.text('SAVE CONTACT'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(postCalls, 1);
      expect(getCalls, 1);
      expect(
        find.text('Could not save the contact. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('BadSqlGrammarException'), findsNothing);
      expect(find.text('Emergency contact saved'), findsNothing);
    },
  );

  testWidgets(
    'a successful emergency contact save posts validated values then reloads',
    (tester) async {
      var getCalls = 0;
      Map<String, dynamic>? sentBody;
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/emergency-contacts' &&
              request.method == 'GET') {
            getCalls++;
            return http.Response('[]', 200);
          }
          if (request.url.path == '/api/v1/emergency-contacts' &&
              request.method == 'POST') {
            sentBody = jsonDecode(request.body) as Map<String, dynamic>;
            return jsonResponse(201, {
              'id': 'contact-1',
              'name': 'Alex Example',
              'relationship': 'parent',
              'phone': '+12345678901',
              'isPrimary': true,
            });
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );

      await openContactForm(tester, state);
      await tester.tap(find.text('SAVE CONTACT'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(sentBody, {
        'name': 'Alex Example',
        'relationship': 'parent',
        'phone': '+12345678901',
      });
      expect(getCalls, 2);
      expect(find.text('Emergency contact saved'), findsOneWidget);
    },
  );
}
