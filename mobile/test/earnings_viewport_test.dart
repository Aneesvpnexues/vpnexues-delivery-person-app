import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/state/app_state.dart';

void main() {
  for (final size in [const Size(400, 900), const Size(360, 640)]) {
    testWidgets('payout overlay covers navigation and supports keyboard at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final state = AppState(ApiClient(prefs, httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        return http.Response('{"availableBalancePaise":0}', 200, headers: {'Content-Type': 'application/json'});
      })));
      state.partner = {'id': 'payout-partner', 'status': 'active'};
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: MoneyTab(state: state, onOpenTab: (_) {}),
      ));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.textContaining('Withdraw now'));
      await tester.tap(find.textContaining('Withdraw now'));
      await tester.pump();
      expect(tester.getSize(find.byType(ModalBarrier).last), size);
      expect(find.text('Instant payout'), findsOneWidget);
      await tester.tap(find.byType(TextField).last);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('CANCEL'));
      await tester.pump();
      expect(tester.getBottomRight(find.text('CANCEL')).dy, lessThanOrEqualTo(size.height - 260));
      await tester.tap(find.text('CANCEL'));
      await tester.pump();
      expect(find.text('Instant payout'), findsNothing);
    });
  }
}
