import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
import 'package:vpnexues_partner/screens/emergency_contact_editor.dart';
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
  testWidgets('valid email survives a save and profile reload', (tester) async {
    final profile = <String, dynamic>{
      'id': 'p1', 'email': '', 'bloodGroup': 'O+',
      'dateOfBirth': '1980-01-02',
      'address': '123 Example Street, Central District',
    };
    final writes = <Map<String, dynamic>>[];
    final state = await buildState(MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/emergency-contacts':
          return http.Response('[]', 200);
        case '/api/v1/me':
          if (request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            writes.add(body);
            profile.addAll(body);
            return jsonResponse(200, {'ok': true});
          }
          return jsonResponse(200, profile);
        case '/api/v1/me/settings':
          return jsonResponse(200, {'voiceNavigation': false});
        case '/api/v1/notifications':
          return jsonResponse(200, {'items': [], 'unreadCount': 0});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR'}});
    }));
    state.partner = Map.of(profile);
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'partner@example.com');
    await tester.ensureVisible(find.text('SAVE CHANGES'));
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();
    expect(writes, hasLength(1));
    expect(writes.single['email'], 'partner@example.com');
    expect(state.partner?['email'], 'partner@example.com');
    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(), home: PersonalInfoScreen(state: state),
    ));
    await tester.pumpAndSettle();
    expect(find.text('partner@example.com'), findsOneWidget);
  });

  testWidgets('contact load failure offers retry without opening an empty editor', (tester) async {
    var reads = 0;
    final state = await buildState(MockClient((request) async {
      reads++;
      return reads == 1
          ? jsonResponse(500, {'error': {'code': 'ERROR'}})
          : http.Response('[]', 200);
    }));
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Not added yet'), findsOneWidget);
    expect(find.byType(EmergencyContactEditor), findsNothing);
    expect(reads, 2);
  });

  testWidgets('existing emergency contact opens prefilled without an SOS request', (tester) async {
    final requests = <http.Request>[];
    final state = await buildState(MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode([{'id': 'c1', 'name': 'Test Contact', 'phone': '1234567890',
          'relationship': 'parent', 'isPrimary': true}]),
        200, headers: {'Content-Type': 'application/json'},
      );
    }));
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(EmergencyContactEditor), findsOneWidget);
    expect(find.text('Test Contact'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(EmergencyContactEditor), findsNothing);
    expect(requests.map((r) => '${r.method} ${r.url.path}'),
        ['GET /api/v1/emergency-contacts']);
  });

  testWidgets('edited contact is retrieved into Personal Info after saving', (tester) async {
    final contact = <String, dynamic>{
      'id': 'c1', 'name': 'Test Contact', 'phone': '+919876543210',
      'relationship': 'parent', 'isPrimary': true,
    };
    final requests = <String>[];
    final state = await buildState(MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      if (request.method == 'PATCH') {
        contact.addAll(jsonDecode(request.body) as Map<String, dynamic>);
        return jsonResponse(200, contact);
      }
      return http.Response(jsonEncode([contact]), 200,
          headers: {'Content-Type': 'application/json'});
    }));
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(EmergencyContactEditor),
        matching: find.byType(TextField));
    await tester.enterText(fields.first, 'Updated Contact');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Updated Contact'), findsOneWidget);
    expect(requests, [
      'GET /api/v1/emergency-contacts',
      'PATCH /api/v1/emergency-contacts/c1',
      'GET /api/v1/emergency-contacts',
    ]);
  });

  testWidgets('successful profile save survives a failed refresh', (tester) async {
    final requests = <http.Request>[];
    final state = await buildState(MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/v1/emergency-contacts') return http.Response('[]', 200);
      if (request.method == 'PATCH') return jsonResponse(200, {'id': 'p1'});
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unavailable'}});
    }));
    state.partner = {'id': 'p1', 'email': 'partner@example.com',
      'bloodGroup': 'O+', 'dateOfBirth': '1980-01-02',
      'address': '123 Example Street, Central District'};
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SAVE CHANGES'));
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(requests.where((r) => r.method == 'PATCH'), hasLength(1));
    expect(find.textContaining('Changes saved, but'), findsOneWidget);
  });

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

  for (final size in [
    const Size(360, 640),
    const Size(390, 844),
    const Size(400, 900),
  ]) {
    testWidgets('personal info uses phone width with keyboard at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final state = await buildState(MockClient((_) async => http.Response('[]', 200)));
      await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      final email = tester.getRect(fields.first);
      final address = tester.getRect(fields.last);
      final save = tester.getRect(find.byType(ElevatedButton));
      final contact = tester.getRect(find.ancestor(
        of: find.text('Emergency contact'),
        matching: find.byType(InkWell),
      ));
      for (final rect in [email, address, save, contact]) {
        expect(rect.left, 20);
        expect(rect.right, size.width - 20);
      }
      await tester.ensureVisible(fields.last);
      await tester.tap(fields.last);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      const text = 'Flat 12\nA long street and district\nCity, 123456';
      await tester.enterText(fields.last, text);
      await tester.pumpAndSettle();
      expect(tester.getRect(fields.last).bottom, lessThanOrEqualTo(size.height - 260));
      await tester.ensureVisible(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(ElevatedButton)).bottom, lessThanOrEqualTo(size.height - 260));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fields.last).controller!.text, text);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('personal info constrains the form on desktop', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = await buildState(MockClient((_) async => http.Response('[]', 200)));
    await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
    await tester.pumpAndSettle();
    final email = tester.getRect(find.byType(TextField).first);
    expect(email.width, 560);
    expect(email.center.dx, 450);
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
      await tester.ensureVisible(address);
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
      const longAddress = 'Flat 12, Example Building\nLong street name, Central district\nCity, 123456';
      await tester.enterText(address, longAddress);
      await tester.pumpAndSettle();
      expect(tester.getRect(address).bottom, lessThanOrEqualTo(380));
      expect(tester.widget<TextField>(address).controller!.text, longAddress);
      final email = find.byType(TextField).first;
      await tester.ensureVisible(email);
      await tester.tap(email);
      await tester.pumpAndSettle();
      await tester.ensureVisible(address);
      await tester.tap(address);
      await tester.pumpAndSettle();
      expect(tester.getRect(address).bottom, lessThanOrEqualTo(380));
      expect(tester.widget<TextField>(address).controller!.text, longAddress);
      await tester.ensureVisible(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('SAVE CHANGES')).bottom,
        lessThanOrEqualTo(380),
      );
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(address).controller!.text, longAddress);
      expect(tester.takeException(), isNull);
    },
  );
}
