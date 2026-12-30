import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/state/app_state.dart';
import 'package:vpnexues_partner/ui/design.dart';
import 'package:vpnexues_partner/ui/theme.dart';

void main() {
  test(
    'yesterday summary never reuses today totals when transactions are only from today',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final todayIso = DateTime(now.year, now.month, now.day, 11, 30)
          .toUtc()
          .toIso8601String();

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/v1/earnings/summary')) {
          final range = req.url.queryParameters['range'] ?? 'today';
          return http.Response(
            jsonEncode({
              'range': range,
              'netPaise': range == 'yesterday' ? 0 : 49800,
              'basePaise': range == 'yesterday' ? 0 : 0,
              'distancePaise': range == 'yesterday' ? 0 : 0,
              'extrasPaise': 0,
              'deliveries': range == 'yesterday' ? 0 : 6,
              'byHour': <Map<String, dynamic>>[],
              'availableBalancePaise': range == 'yesterday' ? 49800 : 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path.endsWith('/v1/transactions')) {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'type': 'delivery_base',
                  'amountPaise': 8300,
                  'orderCode': 'VPN-101',
                  'createdAt': todayIso,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });

      final state = AppState(ApiClient(prefs, httpClient: client));
      state.partner = {'id': 'partner-1', 'fullName': 'Test Partner'};

      final today = await state.refreshEarnings(range: 'today');
      final yesterday = await state.refreshEarnings(range: 'yesterday');

      expect(today?['netPaise'], 49800);
      expect(today?['deliveries'], 6);
      expect(yesterday?['range'], 'yesterday');
      expect(yesterday?['netPaise'], 0);
      expect(yesterday?['deliveries'], 0);
      expect(yesterday?['availableBalancePaise'], 49800);
    },
  );

  test(
    'yesterday summary uses yesterday earnings when backend supports range=yesterday',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final client = MockClient((req) async {
        final range = req.url.queryParameters['range'] ?? 'today';
        if (req.url.path.endsWith('/v1/earnings/summary')) {
          return http.Response(
            jsonEncode({
              'range': range,
              'netPaise': range == 'yesterday' ? 12000 : 49800,
              'basePaise': range == 'yesterday' ? 9000 : 0,
              'distancePaise': range == 'yesterday' ? 3000 : 0,
              'extrasPaise': 0,
              'deliveries': range == 'yesterday' ? 2 : 6,
              'byHour': <Map<String, dynamic>>[],
              'availableBalancePaise': 61800,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });

      final state = AppState(ApiClient(prefs, httpClient: client));
      state.partner = {'id': 'partner-1', 'fullName': 'Test Partner'};

      final yesterday = await state.refreshEarnings(range: 'yesterday');
      expect(yesterday?['netPaise'], 12000);
      expect(yesterday?['deliveries'], 2);
    },
  );

  testWidgets(
    'earnings tab reconciles average, breakdown and chart when summary breakdown is zero',
    (tester) async {
      await tester.runAsync(() async {
        for (final f in [
          'Inter-Regular',
          'Inter-Medium',
          'Inter-SemiBold',
          'Inter-Bold',
          'Inter-ExtraBold',
          'Inter-Black',
        ]) {
          final bytes = await File('assets/fonts/$f.ttf').readAsBytes();
          final loader = FontLoader('Inter')
            ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
          await loader.load();
        }
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final today11 = DateTime(now.year, now.month, now.day, 11, 15)
          .toUtc()
          .toIso8601String();

      final client = MockClient((req) async {
        if (req.url.path.endsWith('/v1/earnings/summary')) {
          return http.Response(
            jsonEncode({
              'range': 'today',
              'netPaise': 49800,
              'basePaise': 0,
              'distancePaise': 0,
              'extrasPaise': 0,
              'deliveries': 6,
              'byHour': <Map<String, dynamic>>[],
              'availableBalancePaise': 49800,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path.endsWith('/v1/transactions')) {
          return http.Response(
            jsonEncode({
              'items': [
                for (var i = 1; i <= 6; i++)
                  {
                    'id': i,
                    'type': 'delivery_base',
                    'amountPaise': 8300,
                    'orderCode': 'VPN-20$i',
                    'createdAt': today11,
                  },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{}', 404);
      });

      final state = AppState(ApiClient(prefs, httpClient: client));
      state.partner = {'id': 'partner-1', 'fullName': 'Test Partner'};
      await state.refreshEarnings(range: 'today');

      expect(state.earningsFor('today')?['basePaise'], 49800);
      expect(state.earningsFor('today')?['byHour'], isNotEmpty);

      tester.view.physicalSize = const Size(kDesignW, kDesignH);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: MoneyTab(state: state, onOpenTab: (_) {}),
      ));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('₹83'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('₹498'), findsAtLeastNWidgets(3));
    },
  );
}
