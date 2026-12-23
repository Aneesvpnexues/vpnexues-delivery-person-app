import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/orders_tab.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

void main() {
  testWidgets('offline partners can still open their active orders', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = ApiClient(await SharedPreferences.getInstance(), vault: MemoryVault(),
      httpClient: MockClient((request) async => http.Response(
        '[{"id":"order-1","orderCode":"TEST-1","status":"picked_up","hubName":"Test hub"}]', 200)));
    api.accessToken = 'test-access';
    final state = AppState(api)..partner = {'id': 'partner-1', 'isOnline': false, 'kycStatus': 'in_review'};
    await tester.pumpWidget(MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, home: OrdersTab(state: state, onOpenTab: (_) {})));
    await tester.pumpAndSettle();
    expect(find.text('#TEST-1'), findsOneWidget);
    expect(find.textContaining('Offline'), findsWidgets);
  });
}
