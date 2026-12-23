import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/design.dart';

void main() {
  for (final size in [const Size(400, 900), const Size(360, 640)]) {
    testWidgets('canvas and SOS overlay fill viewport at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: DesignCanvas(
          child: Stack(children: [
            Positioned.fill(child: SizedBox(key: const Key('canvas'))),
          ]),
        )),
      ));
      expect(tester.getRect(find.byKey(const Key('canvas'))).height, closeTo(size.height, 0.01));

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final state = AppState(ApiClient(prefs, httpClient: MockClient(
        (_) async => http.Response('[]', 200),
      )));
      await tester.pumpWidget(MaterialApp(home: SosScreen(state: state)));
      await tester.pump();
      await tester.ensureVisible(find.text('+ Add'));
      await tester.tap(find.text('+ Add'));
      await tester.pump();
      expect(find.text('Emergency contact'), findsOneWidget);
      expect(tester.getSize(find.byType(ModalBarrier).last), size);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('SAVE CONTACT'));
      await tester.pump();
      expect(tester.getBottomRight(find.text('SAVE CONTACT')).dy, lessThanOrEqualTo(size.height - 260));
    });
  }
}
