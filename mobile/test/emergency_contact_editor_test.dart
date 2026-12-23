import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/emergency_contact_validation.dart';
import 'package:vpnexues_partner/screens/emergency_contact_editor.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(
    ApiClient(prefs, vault: MemoryVault(), httpClient: client)
      ..accessToken = 'test-access',
  );
}

void main() {
  testWidgets('a saved contact is reported separately from a failed refresh', (
    tester,
  ) async {
    var reads = 0;
    var writes = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.method == 'POST') {
          writes++;
          return jsonResponse(201, {'id': 'contact-1'});
        }
        reads++;
        return reads == 1
            ? http.Response('[]', 200)
            : jsonResponse(500, {
                'error': {'code': 'ERROR'},
              });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: PersonalInfoScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add'));
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(EmergencyContactEditor),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'Test Contact');
    await tester.enterText(fields.last, '+442079460958');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(writes, 1);
    expect(reads, 2);
    expect(find.textContaining('Contact saved, but'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('an open editor clears its contact on session expiry', (
    tester,
  ) async {
    var writes = 0;
    final state = await buildState(
      MockClient((_) async {
        writes++;
        return http.Response('', 500);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmergencyContactEditor(
            state: state,
            contact: {
              'id': 'contact-1',
              'name': 'Old Contact',
              'relationship': 'parent',
              'phone': '+442079460958',
            },
          ),
        ),
      ),
    );
    state.api.onSessionExpired?.call();
    await tester.pumpAndSettle();
    expect(find.text('Old Contact'), findsNothing);
    expect(find.text('+442079460958'), findsNothing);
    expect(find.textContaining('Your session changed'), findsOneWidget);
    expect(writes, 0);
  });

  test('contact names support Unicode and reject numeric-only input', () {
    for (final name in ["D’Arcy", 'Anne-Marie', 'மலர்', 'अनिता']) {
      expect(EmergencyContactValidation.name(name), isNull);
    }
    expect(EmergencyContactValidation.name('12345'), isNotNull);
    expect(EmergencyContactValidation.name('  '), isNotNull);
  });

  test('phone normalization preserves explicit country codes', () {
    expect(
      EmergencyContactValidation.normalizePhone('+44 20 7946 0958'),
      '+442079460958',
    );
    expect(
      EmergencyContactValidation.normalizePhone('09876543210'),
      '+919876543210',
    );
    expect(
      EmergencyContactValidation.normalizePhone('+919876543210'),
      '+919876543210',
    );
    expect(EmergencyContactValidation.normalizePhone('not a number'), isNull);
    expect(EmergencyContactValidation.normalizePhone('+123'), isNull);
  });

  testWidgets('existing contact update targets its ID and preserves input on failure', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final state = await buildState(
      MockClient((request) async {
        requests.add(request);
        return http.Response('', 500);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmergencyContactEditor(
            state: state,
            contact: {
              'id': 'contact-1',
              'name': 'Test Contact',
              'relationship': 'sibling',
              'phone': '+442079460958',
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Test Contact'), findsOneWidget);
    expect(find.text('+442079460958'), findsOneWidget);
    expect(find.text('sibling'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Updated Contact');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    expect(requests.single.method, 'PATCH');
    expect(requests.single.url.path, '/api/v1/emergency-contacts/contact-1');
    expect(jsonDecode(requests.single.body)['name'], 'Updated Contact');
    expect(find.text('Updated Contact'), findsOneWidget);
    expect(find.text('Could not save the contact. Please retry.'), findsOneWidget);
  });

  testWidgets('add validates fields and prevents duplicate writes on failure', (
    tester,
  ) async {
    final gate = Completer<void>();
    final bodies = <Map<String, dynamic>>[];
    final state = await buildState(
      MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        await gate.future;
        return jsonResponse(500, {
          'error': {'code': 'ERROR'},
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EmergencyContactEditor(state: state)),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter a contact name.'), findsOneWidget);
    expect(
      find.text('Enter a valid phone number with country code.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, 'Anne-Marie');
    await tester.enterText(find.byType(TextField).last, '+44 20 7946 0958');
    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(bodies, hasLength(1));
    expect(bodies.single['phone'], '+442079460958');
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Anne-Marie'), findsOneWidget);
    expect(find.text('+44 20 7946 0958'), findsOneWidget);
    expect(
      find.text('Could not save the contact. Please retry.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'session expiry clears displayed contact and ignores late reads',
    (tester) async {
      final gate = Completer<void>();
      final state = await buildState(
        MockClient((_) async {
          await gate.future;
          return http.Response(
            jsonEncode([
              {
                'id': 'contact-1',
                'name': 'Old Contact',
                'relationship': 'parent',
                'phone': '+442079460958',
              },
            ]),
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }),
      );
      state.partner = {'id': 'partner-1'};
      await tester.pumpWidget(
        MaterialApp(home: PersonalInfoScreen(state: state)),
      );
      await tester.pump();
      state.api.onSessionExpired?.call();
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('Old Contact'), findsNothing);
    },
  );
}
