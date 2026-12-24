import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  test('retryAfterOffline reloads startup data and clears offline state', () async {
    var cityCalls = 0;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(
      ApiClient(
        prefs,
        vault: MemoryVault(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/v1/cities')) {
            cityCalls++;
            return http.Response(
              '[{"id":1,"name":"Test City","state":"Tamil Nadu"}]',
              200,
              headers: {'Content-Type': 'application/json'},
            );
          }
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Unexpected'},
          });
        }),
      ),
    );
    state.booting = false;
    state.offline = true;

    await state.retryAfterOffline();

    expect(cityCalls, 1);
    expect(state.offline, isFalse);
    expect(state.cities.single['name'], 'Test City');
  });
}
