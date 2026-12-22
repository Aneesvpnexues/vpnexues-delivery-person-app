import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  test('creates a local trial order that can run without the backend stub', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(
      ApiClient(
        prefs,
        vault: MemoryVault(),
        httpClient: MockClient((_) async => http.Response('', 500)),
      ),
    );

    final order = state.createLocalDemoOrder();

    expect(order['isDemo'], isTrue);
    expect(order['status'], 'assigned');
    expect(order['orderCode'], startsWith('TRIAL-'));
    expect((order['crates'] as List).length, 2);
    expect((order['timeline'] as List).single['status'], 'assigned');
    expect(state.demoOrders.any((o) => o['id'] == order['id']), isTrue);

    final accepted = Map<String, dynamic>.from(order)..['status'] = 'accepted';
    state.upsertDemoOrder(accepted);
    final delivered = Map<String, dynamic>.from(order)
      ..['status'] = 'delivered'
      ..['deliveredAt'] = DateTime.now().toUtc().toIso8601String();
    state.upsertDemoOrder(delivered);

    expect(
      state.demoOrders.where((o) => o['id'] == order['id']).single['status'],
      'delivered',
    );
    expect(state.demoDeliveredOrdersFor('today').length, 1);
    expect(state.demoEarningsFor('today'), 8500);
  });
}
