import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  testWidgets(
    'verified documents offer correction and retain failed ticket input',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var attempts = 0;
      final api = ApiClient(
        prefs,
        vault: MemoryVault(),
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            attempts++;
            return http.Response(
              '{"error":{"code":"INTERNAL","message":"Unavailable"}}',
              503,
            );
          }
          return http.Response(
            '{"documents":[{"id":"doc-1","type":"aadhaar","status":"verified"}],"missing":[]}',
            200,
          );
        }),
      );
      api.accessToken = 'test-access';
      await tester.pumpWidget(
        MaterialApp(home: DocsScreen(state: AppState(api))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aadhaar card'));
      await tester.pumpAndSettle();
      expect(find.text('Renew licence'), findsNothing);
      await tester.tap(find.text('Request correction'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Spelling');
      await tester.enterText(
        find.byType(TextField).last,
        'Please review the name',
      );
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(find.text('Spelling'), findsOneWidget);
      expect(find.text('Please review the name'), findsOneWidget);
      expect(find.textContaining('Ticket '), findsNothing);
    },
  );
  testWidgets('restored renewal remains pending and cannot be submitted again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient(await SharedPreferences.getInstance(), vault: MemoryVault(),
      httpClient: MockClient((request) async => http.Response(
        '{"documents":[{"id":"doc-1","type":"driving_licence","status":"verified","validUntil":"2099-01-01","renewal":{"id":"version-1","status":"in_review"}}],"missing":[]}', 200)));
    api.accessToken = 'test-access';
    await tester.pumpWidget(MaterialApp(home: DocsScreen(state: AppState(api))));
    await tester.pumpAndSettle();
    expect(find.text('Renewal pending'), findsOneWidget);
    await tester.ensureVisible(find.text('Driving licence'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Driving licence'));
    await tester.pumpAndSettle();
    expect(find.text('Renewal in review'), findsOneWidget);
    expect(find.text('Renew licence'), findsNothing);
  });

  test('network failure on renewal submission does not confirm or cache a new document', () async {
    SharedPreferences.setMockInitialValues({});
    var submits = 0;
    final api = ApiClient(await SharedPreferences.getInstance(), vault: MemoryVault(),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/upload-url')) {
          return http.Response('{"url":"http://localhost:8080/v1/documents/upload","key":"partners/p/documents/driving_licence/single-test.jpg"}', 200);
        }
        if (request.method == 'PUT') return http.Response('{"ok":true}', 200);
        submits++;
        throw http.ClientException('Network unavailable');
      }));
    api.accessToken = 'test-access';
    final state = AppState(api);
    await expectLater(state.uploadDocument(type: 'driving_licence', bytes: Uint8List.fromList([1]),
      fileName: 'licence.jpg', validUntil: DateTime(2099)), throwsA(isA<ApiException>()));
    expect(submits, 1);
    expect(state.documentPreviews, isEmpty);
  });

}
