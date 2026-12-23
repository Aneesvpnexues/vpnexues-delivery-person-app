import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/add_payout_screen.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/screens/personal_info_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

Future<AppState> makeState(Map<String, dynamic> partner) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, httpClient: MockClient((request) async {
    expect(request.method, 'GET');
    return http.Response(
      request.url.path.endsWith('/v1/documents')
          ? '{"documents":[],"missing":[],"verifiedCount":0,"requiredCount":6}'
          : '[]',
      200,
    );
  })))..partner = partner;
}

void main() {
  testWidgets('personal info shows Aadhaar badge only with name evidence', (tester) async {
    for (final profile in [
      <String, dynamic>{},
      {'fullName': 'Sample Name'},
      {'fullName': 'Sample Name', 'aadhaarNameVerified': true},
    ]) {
      final state = await makeState(profile);
      await tester.pumpWidget(MaterialApp(home: PersonalInfoScreen(state: state)));
      await tester.pump();
      expect(find.text('As on Aadhaar'), profile['aadhaarNameVerified'] == true ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('bank form clears and rejects the generic placeholder', (tester) async {
    final state = await makeState({});
    await tester.pumpWidget(MaterialApp(home: AddPayoutScreen(state: state, mode: 'bank')));
    final name = find.byType(TextField).first;
    expect(tester.widget<TextField>(name).controller!.text, isEmpty);
    await tester.enterText(name, 'Partner');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.tap(find.text('SAVE BANK ACCOUNT'));
    await tester.pump();
    expect(find.text('Enter the account holder name as shown on your bank account'), findsOneWidget);
    await tester.enterText(name, 'Asha Partner');
    expect(tester.widget<TextField>(name).controller!.text, 'Asha Partner');
  });

  testWidgets('document cards fit narrow and wide viewports', (tester) async {
    final state = await makeState({'id': 'partner-docs'});
    for (final size in [const Size(360, 740), const Size(800, 1000)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(home: DocsScreen(state: state)));
      await tester.pumpAndSettle();
      expect(find.text('Not added'), findsWidgets);
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
