import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'access';
  api.refreshToken = 'refresh';
  return AppState(api);
}

void seedAccountData(AppState state, String partnerId) {
  state.partner = {'id': partnerId, 'fullName': 'Partner $partnerId'};
  state.saveLocalDocument(
    type: 'pan',
    bytes: Uint8List.fromList([1, 2, 3]),
    fileName: 'pan.png',
  );
  state.upsertDemoOrder({'id': 'order-$partnerId'});
  state.setEarningsSummary('today', {'netPaise': 100});
  state.setHomeTabIndex(2);
}

void expectAccountDataCleared(AppState state) {
  expect(state.partner, isNull);
  expect(state.localDocuments, isEmpty);
  expect(state.demoOrders, isEmpty);
  expect(state.earningsByRange, isEmpty);
  expect(state.homeTabIndex, 0);
  expect(state.unread, 0);
}

void main() {
  test('logout clears every account-specific cache', () async {
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/auth/logout') {
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected'}});
    }));
    seedAccountData(state, 'a');

    await state.logout();

    expectAccountDataCleared(state);
  });

  test('session expiry clears every account-specific cache', () async {
    final state = await buildState(MockClient((request) async {
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected'}});
    }));
    seedAccountData(state, 'a');

    state.api.onSessionExpired!();

    expectAccountDataCleared(state);
  });

  test('an in-flight profile request cannot repopulate state after logout', () async {
    final meGate = Completer<void>();
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/me') {
        await meGate.future;
        return jsonResponse(200, {'id': 'old', 'fullName': 'Old Partner'});
      }
      if (request.url.path == '/api/v1/auth/logout') {
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected'}});
    }));

    final pending = state.loadMe();
    await state.logout();
    meGate.complete();
    await pending;

    expect(state.partner, isNull);
    expect(state.localDocuments, isEmpty);
  });

  test('a second account does not inherit the first account data', () async {
    var current = 'a';
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/me') {
        return jsonResponse(200, {'id': current, 'fullName': 'Partner $current'});
      }
      if (request.url.path == '/api/v1/me/settings') return jsonResponse(200, {});
      if (request.url.path == '/api/v1/notifications') {
        return jsonResponse(200, {'unreadCount': 0});
      }
      if (request.url.path == '/api/v1/auth/logout') {
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(500, {'error': {'code': 'ERROR', 'message': 'Unexpected'}});
    }));

    seedAccountData(state, 'a');
    await state.logout();

    current = 'b';
    state.api.accessToken = 'access-b';
    await state.loadMe();

    expect(state.partner?['id'], 'b');
    expect(state.localDocuments, isEmpty);
    expect(state.demoOrders, isEmpty);
    expect(state.earningsByRange, isEmpty);
  });
}
