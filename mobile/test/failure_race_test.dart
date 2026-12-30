import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/bank_screen.dart';
import 'package:vpnexues_partner/screens/docs_screen.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/screens/notifications_screen.dart';
import 'package:vpnexues_partner/screens/transactions_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

http.Response response(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Future<AppState> makeState(
  Future<http.Response> Function(http.Request) handler,
) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, httpClient: MockClient(handler)))
    ..partner = {'id': 'test'};
}

void main() {
  test('document status uses the authenticated API route and normalizes records', () async {
    String? requestedPath;
    String? authorization;
    final state = await makeState((request) async {
      requestedPath = request.url.path;
      authorization = request.headers['authorization'];
      return response({
        'documents': [
          {
            'type': 'vehicle_insurance',
            'status': 'in_review',
            'number_masked': 'XXXX 1234',
            'valid_until': '2027-01-31',
            'expiring_soon': false,
          },
        ],
        'missing': ['aadhaar'],
        'verifiedCount': 0,
        'requiredCount': 6,
      });
    });
    state.api.accessToken = 'test-access-token';

    final status = await state.loadDocumentStatus();

    expect(requestedPath, '/api/v1/documents');
    expect(authorization, 'Bearer test-access-token');
    expect(status.documents.single['numberMasked'], 'XXXX 1234');
    expect(status.documents.single['validUntil'], '2027-01-31');
    expect(status.documents.single['expiringSoon'], false);
    expect(status.missing, ['aadhaar']);
    state.dispose();
  });

  test('document response from a previous session is discarded', () async {
    final pending = Completer<http.Response>();
    final state = await makeState((_) => pending.future);
    final request = state.loadDocumentStatus();
    await Future<void>.delayed(Duration.zero);

    state.api.onSessionExpired!();
    pending.complete(response({
      'documents': [
        {'type': 'pan', 'status': 'verified'},
      ],
      'missing': [],
      'verifiedCount': 1,
      'requiredCount': 6,
    }));

    await expectLater(
      request,
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'SESSION_CHANGED')),
    );
    expect(state.partner, isNull);
    state.dispose();
  });

  test('document status requests share an in-flight read', () async {
    final pending = Completer<http.Response>();
    var calls = 0;
    final state = await makeState((_) {
      calls++;
      return pending.future;
    });
    final first = state.loadDocumentStatus();
    final second = state.loadDocumentStatus();
    expect(identical(first, second), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1);
    pending.complete(response({'documents': [], 'missing': [], 'verifiedCount': 0, 'requiredCount': 6}));
    await Future.wait([first, second]);
    state.dispose();
  });

  testWidgets('document status retries after a malformed response', (tester) async {
    var calls = 0;
    final state = await makeState((_) async {
      calls++;
      return response(calls == 1 ? {} : {
        'documents': [], 'missing': [], 'verifiedCount': 0, 'requiredCount': 6,
      });
    });
    await tester.pumpWidget(MaterialApp(home: DocsScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('Document status is unavailable.'), findsOneWidget);
    expect(find.text('Not added'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Document status is unavailable.'), findsNothing);
    expect(find.text('Not added'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('documents screen exposes all backend-supported document types', (tester) async {
    final state = await makeState((_) async => response({
      'documents': [],
      'missing': ['aadhaar', 'pan', 'driving_licence', 'vehicle_rc', 'vehicle_insurance', 'selfie'],
      'verifiedCount': 0,
      'requiredCount': 6,
    }));
    await tester.pumpWidget(MaterialApp(home: DocsScreen(state: state)));
    await tester.pumpAndSettle();

    expect(find.text('Pollution certificate'), findsOneWidget);
    expect(find.text('Selfie'), findsOneWidget);
    expect(find.text('Police verification'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  test('SQL errors in validation responses are sanitized', () async {
    final state = await makeState((_) async => response({
      'error': {'code': 'ERROR', 'message': 'BadSqlGrammarException: SELECT secret FROM users'}
    }, 400));
    await expectLater(
      state.api.get('/v1/me'),
      throwsA(isA<ApiException>().having(
        (e) => e.message, 'message', 'Request could not be completed. Please try again.',
      )),
    );
    state.dispose();
  });

  test(
    'concurrent earnings requests for the same range share a request',
    () async {
      final pending = Completer<http.Response>();
      var calls = 0;
      final state = await makeState((_) async {
        calls++;
        return pending.future;
      });
      final first = state.refreshEarnings(range: 'week');
      final second = state.refreshEarnings(range: 'week');
      pending.complete(response({'netPaise': 250}));
      await Future.wait([first, second]);
      expect(calls, 1);
      expect(state.earningsFor('week')?['netPaise'], 250);
      state.dispose();
    },
  );

  test('older unread response cannot overwrite a newer count', () async {
    final old = Completer<http.Response>();
    var calls = 0;
    final state = await makeState((_) async {
      calls++;
      return calls == 1 ? old.future : response({'unreadCount': 0});
    });
    final first = state.refreshUnread();
    await state.refreshUnread();
    old.complete(response({'unreadCount': 5}));
    await first;
    expect(state.unread, 0);
    state.dispose();
  });

  test('signed storage uploads do not receive the session token', () async {
    final headers = <String, String>{};
    final state = await makeState((r) async {
      headers.addAll(r.headers);
      return response({});
    });
    state.api.accessToken = 'test-token';
    await state.api.upload(
      'https://storage.example/file',
      Uint8List(1),
      'image/jpeg',
    );
    expect(headers.containsKey('authorization'), isFalse);
    state.dispose();
  });

  test('server errors do not expose SQL details', () async {
    final state = await makeState(
      (_) async => response({
        'error': {
          'code': 'DATABASE_ERROR',
          'message': 'SQL SELECT private_data',
        },
      }, 500),
    );
    await expectLater(
      state.api.get('/v1/me'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Service temporarily unavailable. Please try again.',
        ),
      ),
    );
    state.dispose();
  });

  testWidgets('transactions remain visible when totals fail', (tester) async {
    final state = await makeState((r) async {
      if (r.url.path.endsWith('/transactions')) {
        return response({
          'items': [
            {'description': 'Delivery entry', 'amountPaise': 100},
          ],
        });
      }
      return response({'message': 'Unavailable'}, 500);
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: TransactionsScreen(state: state),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delivery entry'), findsOneWidget);
    expect(find.text('Unavailable'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
  testWidgets('bank methods survive document failure', (tester) async {
    final state = await makeState((r) async {
      if (r.url.path.endsWith('/payout-methods')) {
        return response([
          {
            'id': 'bank',
            'type': 'bank',
            'accountLast4': '1234',
            'accountHolderName': 'Sample',
            'isPrimary': true,
          },
        ]);
      }
      return response({'message': 'Unavailable'}, 500);
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: BankScreen(state: state),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1234'), findsWidgets);
    expect(
      find.textContaining('Could not load document status'),
      findsOneWidget,
    );
    expect(find.text('No payout account yet'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('switching earnings range during load fetches new range', (
    tester,
  ) async {
    final today = Completer<http.Response>();
    final ranges = <String>[];
    final state = await makeState((r) async {
      final range = r.url.queryParameters['range']!;
      ranges.add(range);
      if (range == 'today') return today.future;
      return response({'netPaise': 200, 'deliveries': 1});
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: MoneyTab(state: state, onOpenTab: (_) {}),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Weekly'));
    await tester.pump();
    expect(ranges, contains('week'));
    expect(state.earningsFor('week')?['netPaise'], 200);
    today.complete(response({'netPaise': 100}));
    await tester.pump();
    expect(state.earningsFor('week')?['netPaise'], 200);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets(
    'older transaction filter response cannot replace newer results',
    (tester) async {
      final old = Completer<http.Response>();
      final state = await makeState((r) async {
        if (r.url.path.endsWith('/transactions')) {
          if (r.url.queryParameters['filter'] == 'all') return old.future;
          return response({
            'items': [
              {'description': 'New earnings', 'amountPaise': 100},
            ],
          });
        }
        if (r.url.path.endsWith('/payouts')) return response([]);
        return response({'netPaise': 100});
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: AppLocalizations.supportedLocales,
          home: TransactionsScreen(state: state),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Earnings'));
      await tester.pump();
      expect(find.text('New earnings'), findsOneWidget);
      old.complete(
        response({
          'items': [
            {'description': 'Old result'},
          ],
        }),
      );
      await tester.pump();
      expect(find.text('New earnings'), findsOneWidget);
      expect(find.text('Old result'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
    },
  );

  testWidgets('failed notification read stays unread', (tester) async {
    int writes = 0;
    final state = await makeState((r) async {
      if (r.method == 'POST') {
        writes++;
        return response({'message': 'Read failed'}, 500);
      }
      return response({
        'unreadCount': 1,
        'items': [
          {
            'id': 'n1',
            'title': 'New update',
            'body': 'Details',
            'category': 'other',
          },
        ],
      });
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: NotificationsScreen(state: state),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New update'));
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(find.text('All · 1 new'), findsOneWidget);
    await tester.tap(find.text('New update'));
    await tester.pumpAndSettle();
    expect(writes, 2);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}
