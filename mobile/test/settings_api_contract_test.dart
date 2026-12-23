import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildSettingsState(http.Client httpClient) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: MemoryVault(), httpClient: httpClient));
}

void main() {
  test('language is patched on /v1/me, settings on /v1/me/settings', () async {
    final patches = <String, Map<String, dynamic>>{};
    final api = await buildSettingsState(MockClient((request) async {
      final path = request.url.path.replaceFirst(RegExp(r'^/api(?=/v1/)'), '');
      if (request.method == 'PATCH') {
        patches[path] =
            Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        if (path == '/v1/me/settings') {
          return jsonResponse(200, {'voiceNavigation': true});
        }
        return jsonResponse(200, {'ok': true});
      }
      if (path == '/v1/me') {
        return jsonResponse(200, {
          'id': '8d9f3a21-6e2b-4c75-9a18-2f0d7b6c4e31',
          'fullName': 'Contract Partner',
          'language': 'ta',
        });
      }
      return jsonResponse(404, {'error': {'code': 'ROUTE_NOT_FOUND', 'message': 'Unexpected path'}});
    }));
    await api.api.setTokens(tokenResponse('access-settings', 'refresh-settings'));

    await api.saveProfile({'language': 'ta'});
    await api.saveSettings({'voiceNavigation': true});

    expect(patches['/v1/me'], {'language': 'ta'});
    expect(patches['/v1/me/settings'], {'voiceNavigation': true});
    expect(patches.keys, isNot(contains('/v1/me/settings?language')));
    expect(api.partner?['language'], 'ta');
  });
}
