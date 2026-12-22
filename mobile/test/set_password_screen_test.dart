import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/set_password_screen.dart';
import 'package:vpnexues_partner/screens/upload_docs.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  return AppState(api);
}

Future<void> enterStrongPassword(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), 'Passw0rd!');
  await tester.enterText(find.byType(TextField).at(1), 'Passw0rd!');
  await tester.pump();
}

void main() {
  testWidgets('saves the password through the authenticated API before success', (tester) async {
    var posts = 0;
    Map<String, dynamic>? body;
    final state = await buildState(MockClient((request) async {
      expect(request.url.path, '/api/v1/auth/password');
      expect(request.method, 'POST');
      expect(request.headers['Authorization'], 'Bearer test-access');
      posts++;
      body = jsonDecode(request.body) as Map<String, dynamic>;
      return jsonResponse(200, {'ok': true});
    }));

    await tester.pumpWidget(MaterialApp(home: SetPasswordScreen(state: state)));
    await tester.pumpAndSettle();
    await enterStrongPassword(tester);
    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.pumpAndSettle();

    expect(posts, 1);
    expect(body, {'password': 'Passw0rd!'});
    expect(find.byType(UploadDocsScreen), findsOneWidget);
  });

  testWidgets('shows the backend error and stays on the screen when saving fails', (tester) async {
    final state = await buildState(MockClient((request) async {
      return jsonResponse(400, {
        'error': {'code': 'WEAK_PASSWORD', 'message': 'Password needs a symbol'},
      });
    }));

    await tester.pumpWidget(MaterialApp(home: SetPasswordScreen(state: state)));
    await tester.pumpAndSettle();
    await enterStrongPassword(tester);
    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.pumpAndSettle();

    expect(find.text('Password needs a symbol'), findsOneWidget);
    expect(find.text('Password saved'), findsNothing);
    expect(find.byType(SetPasswordScreen), findsOneWidget);
  });

  testWidgets('duplicate taps issue one password request', (tester) async {
    final gate = Completer<void>();
    var posts = 0;
    final state = await buildState(MockClient((request) async {
      await gate.future;
      posts++;
      return jsonResponse(200, {'ok': true});
    }));

    await tester.pumpWidget(MaterialApp(home: SetPasswordScreen(state: state)));
    await tester.pumpAndSettle();
    await enterStrongPassword(tester);

    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.tap(find.text('SAVE & CONTINUE'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(posts, 1);
  });
}
