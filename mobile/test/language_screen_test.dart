import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/settings_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/design.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client)
    ..accessToken = 'test-access';
  return AppState(api)..settings = {'language': 'en', 'voiceNavigation': false};
}

void main() {
  test('restored profile language replaces stale device cache without changing voice', () async {
    final state = await buildState(MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/me':
          return jsonResponse(200, {'id': 'p1', 'language': 'hi'});
        case '/api/v1/me/settings':
          return jsonResponse(200, {'voiceNavigation': false});
        case '/api/v1/notifications':
          return jsonResponse(200, {'unreadCount': 0});
        default:
          return jsonResponse(500, {});
      }
    }));
    state.settings = {'appLanguage': 'ta', 'voiceNavigation': false};
    await state.loadMe();
    expect(state.locale.languageCode, 'hi');
    expect(state.settings['voiceNavigation'], isFalse);
  });
  testWidgets('unconfirmed voice save stays open without changing cached value', (tester) async {
    final state = await buildState(MockClient((request) async =>
        jsonResponse(200, request.method == 'GET' ? {'voiceNavigation': false} : {})));
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Voice navigation could not be confirmed'), findsOneWidget);
    expect(state.settings['voiceNavigation'], isFalse);
    expect(find.byType(LanguageScreen), findsOneWidget);
  });

  testWidgets('a previous account response cannot enable the voice switch', (tester) async {
    final gate = Completer<void>();
    var account = 'old';
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/me/settings') {
        final voice = account == 'old';
        if (voice) await gate.future;
        return jsonResponse(200, {'voiceNavigation': voice});
      }
      if (request.url.path == '/api/v1/me') return jsonResponse(200, {'id': 'new', 'language': 'en'});
      return jsonResponse(200, {'unreadCount': 0});
    }));
    state.partner = {'id': 'old'};
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pump();
    state.api.onSessionExpired!();
    account = 'new';
    state.partner = {'id': 'new'};
    await state.loadMe();
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isFalse);
    expect(state.settings['voiceNavigation'], isFalse);
  });

  test('partial settings saves preserve unrelated current values', () async {
    final state = await buildState(MockClient((request) async {
      expect(jsonDecode(request.body), {'voiceNavigation': false});
      return jsonResponse(200, {
        'voice_navigation': false, 'new_order_sound': false,
      });
    }));
    state.settings = {'voiceNavigation': true, 'newOrderSound': true};
    await state.saveSettings({'voiceNavigation': false});
    expect(state.settings['voiceNavigation'], isFalse);
    expect(state.settings['newOrderSound'], isTrue);
  });

  test('missing settings row and failed writes do not update the cache', () async {
    var status = 200;
    final state = await buildState(MockClient((_) async => jsonResponse(status, {})));
    await expectLater(state.saveSettings({'voiceNavigation': true}),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'SETTINGS_NOT_CONFIRMED')));
    expect(state.settings['voiceNavigation'], isFalse);
    status = 500;
    await expectLater(state.saveSettings({'voiceNavigation': true}),
        throwsA(isA<ApiException>()));
    expect(state.settings['voiceNavigation'], isFalse);
  });

  test('a settings write from a previous session cannot update the cache', () async {
    final gate = Completer<void>();
    final state = await buildState(MockClient((_) async {
      await gate.future;
      return jsonResponse(200, {'voiceNavigation': true});
    }));
    final pending = state.saveSettings({'voiceNavigation': true});
    final assertion = expectLater(pending, throwsA(isA<ApiException>()
        .having((e) => e.code, 'code', 'SESSION_CHANGED')));
    state.api.onSessionExpired!();
    gate.complete();
    await assertion;
    expect(state.settings.containsKey('voiceNavigation'), isFalse);
  });

  testWidgets('voice OFF and ON survive a restored session', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final vault = MemoryVault();
    var voice = true;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/me/settings') {
        if (request.method == 'PATCH') {
          voice = (jsonDecode(request.body) as Map)['voiceNavigation'] as bool;
        }
        return jsonResponse(200, {'voice_navigation': voice});
      }
      if (path == '/api/v1/me') return jsonResponse(200, {'id': 'p1', 'language': 'en'});
      if (path == '/api/v1/notifications') return jsonResponse(200, {'items': [], 'unreadCount': 0});
      if (path == '/api/v1/cities') return http.Response('[]', 200);
      return jsonResponse(500, {'error': {'code': 'ERROR'}});
    });
    final firstApi = ApiClient(prefs, vault: vault, httpClient: client);
    await firstApi.setTokens(backendTokenResponse('access-test', 'refresh-test'));
    var state = AppState(firstApi);
    await state.boot();
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    expect(voice, isFalse);
    await tester.pumpWidget(const SizedBox());
    state.dispose();

    state = AppState(ApiClient(prefs, vault: vault, httpClient: client));
    await state.boot();
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pumpAndSettle();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isFalse);
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    expect(voice, isTrue);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('language and voice saves start independently', (tester) async {
    final gate = Completer<void>();
    final writes = <String>[];
    final state = await buildState(MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response('{"voice_navigation":true}', 200,
            headers: {'Content-Type': 'application/json'});
      }
      writes.add(request.url.path);
      await gate.future;
      return http.Response(request.url.path.endsWith('/settings')
          ? '{"voice_navigation":false}' : '{"ok":true}', 200,
          headers: {'Content-Type': 'application/json'});
    }));
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamil'));
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pump();
    expect(writes, unorderedEquals(['/api/v1/me', '/api/v1/me/settings']));
    gate.complete();
    await tester.pumpAndSettle();
    expect(state.locale.languageCode, 'ta');
    expect(state.settings['voiceNavigation'], isFalse);
  });

  testWidgets('voice cannot be changed before the authoritative setting loads', (tester) async {
    final gate = Completer<void>();
    bool? saved;
    final state = await buildState(MockClient((request) async {
      if (request.method == 'GET') {
        await gate.future;
        return http.Response('{"voiceNavigation":true}', 200,
            headers: {'Content-Type': 'application/json'});
      }
      saved = (jsonDecode(request.body) as Map)['voiceNavigation'] as bool;
      return http.Response(jsonEncode({'voiceNavigation': saved}), 200,
          headers: {'Content-Type': 'application/json'});
    }));
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pump();
    expect(find.byType(ToggleSwitch), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isTrue);
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    expect(saved, isFalse);
  });

  testWidgets('missing settings never default to ON or permit a save', (tester) async {
    var reads = 0;
    final state = await buildState(MockClient((request) async {
      expect(request.method, 'GET');
      reads++;
      return http.Response(reads == 1 ? '{}' : '{"voice_navigation":false}', 200,
          headers: {'Content-Type': 'application/json'});
    }));
    await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.byType(ToggleSwitch), findsNothing);
    await tester.tap(find.text('APPLY'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isFalse);
  });

  testWidgets('voice preference saves false and true across reopening', (tester) async {
    var voice = true;
    final writes = <bool>[];
    final state = await buildState(MockClient((request) async {
      expect(request.url.path, '/api/v1/me/settings');
      if (request.method == 'PATCH') {
        voice = (jsonDecode(request.body) as Map)['voiceNavigation'] as bool;
        writes.add(voice);
      }
      return http.Response(jsonEncode({'voice_navigation': voice}), 200,
          headers: {'Content-Type': 'application/json'});
    }));
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(), home: LanguageScreen(state: state),
      ));
      await tester.pumpAndSettle();
    }

    await open();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isTrue);
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    await open();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isFalse);
    await tester.tap(find.byType(ToggleSwitch));
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    await open();
    expect(tester.widget<ToggleSwitch>(find.byType(ToggleSwitch)).on, isTrue);
    expect(writes, [false, true]);
  });

  testWidgets(
    'opening Language does not persist changes and all language labels are consistent',
    (tester) async {
      final requests = <http.Request>[];
      final state = await buildState(
        MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'voiceNavigation': false}),
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }),
      );

      await tester.pumpWidget(MaterialApp(home: LanguageScreen(state: state)));
      await tester.pumpAndSettle();

      expect(requests, hasLength(1));
      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/v1/me/settings');
      expect(find.text('English'), findsNWidgets(2));
      expect(find.text('தமிழ்'), findsOneWidget);
      expect(find.text('Tamil'), findsOneWidget);
      expect(find.text('हिन्दी'), findsOneWidget);
      expect(find.text('Hindi'), findsOneWidget);
      expect(find.text('മലയാളം'), findsOneWidget);
      expect(find.text('Malayalam'), findsOneWidget);
      expect(state.locale.languageCode, 'en');
      expect(state.settings['language'], 'en');
    },
  );
}
