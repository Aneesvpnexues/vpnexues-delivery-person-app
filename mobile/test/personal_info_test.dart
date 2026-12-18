import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  return AppState(api);
}

void main() {
  testWidgets(
    'personal info hides database errors and keeps PATCH payload contract',
    (tester) async {
      var patchCalls = 0;
      Map<String, dynamic>? sentBody;
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/emergency-contacts') {
            return http.Response('[]', 200);
          }
          if (request.url.path == '/api/v1/me' && request.method == 'PATCH') {
            patchCalls++;
            sentBody = jsonDecode(request.body) as Map<String, dynamic>;
            return jsonResponse(500, {
              'error': {
                'code': 'DATABASE_ERROR',
                'message': 'SQLException: transaction aborted',
              },
            });
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );
      state.partner = {
        'id': 'p1',
        'email': 'partner@example.com',
        'bloodGroup': 'O+',
        'dateOfBirth': '1980-01-02',
        'address': '123 Example Street, Central District',
      };

      await tester.pumpWidget(
        MaterialApp(home: PersonalInfoScreen(state: state)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SAVE CHANGES'));
      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();

      expect(patchCalls, 1);
      expect(sentBody, {
        'email': 'partner@example.com',
        'dateOfBirth': '1980-01-02',
        'bloodGroup': 'O+',
        'address': '123 Example Street, Central District',
      });
      expect(
        find.text('Could not save changes. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('transaction aborted'), findsNothing);
    },
  );

  testWidgets('an unexpected server blood group does not crash the dropdown', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        if (request.url.path == '/api/v1/emergency-contacts') {
          return http.Response(
            '[]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected'},
        });
      }),
    );
    state.partner = {
      'id': 'p1',
      'email': 'partner@example.com',
      'bloodGroup': 'A+ve',
      'dateOfBirth': '2015-01-01',
      'address': '1 Test Street',
    };

    await tester.pumpWidget(
      MaterialApp(home: PersonalInfoScreen(state: state)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PersonalInfoScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('A+ve'), findsOneWidget);
  });

  testWidgets(
    'current address and save action stay reachable with keyboard open',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/emergency-contacts') {
            return http.Response('[]', 200);
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );

      await tester.pumpWidget(
        MaterialApp(home: PersonalInfoScreen(state: state)),
      );
      await tester.pumpAndSettle();
      final address = find.byType(TextField).last;
      await tester.tap(address);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();

      expect(
        MediaQuery.of(tester.element(find.byType(PersonalInfoScreen)))
            .viewInsets
            .bottom,
        260,
      );
      expect(tester.getRect(address).bottom, lessThanOrEqualTo(380));
      await tester.ensureVisible(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('SAVE CHANGES')).bottom,
        lessThanOrEqualTo(380),
      );
    },
  );
}
