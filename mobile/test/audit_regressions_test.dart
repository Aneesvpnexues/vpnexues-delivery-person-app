import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/l10n/generated/app_localizations.dart';
import 'package:vpnexues_partner/screens/add_payout_screen.dart';
import 'package:vpnexues_partner/screens/bank_screen.dart';
import 'package:vpnexues_partner/screens/delivered_screen.dart';
import 'package:vpnexues_partner/screens/document_upload_screen.dart';
import 'package:vpnexues_partner/screens/handover_screen.dart';
import 'package:vpnexues_partner/screens/home_shell.dart';
import 'package:vpnexues_partner/screens/home_tab.dart';
import 'package:vpnexues_partner/screens/order_detail_screen.dart';
import 'package:vpnexues_partner/screens/pickup_qr_screen.dart';
import 'package:vpnexues_partner/screens/root_gate.dart';
import 'package:vpnexues_partner/screens/trip_screen.dart';
import 'package:vpnexues_partner/screens/money_tab.dart';
import 'package:vpnexues_partner/screens/notifications_screen.dart';
import 'package:vpnexues_partner/screens/settings_screen.dart';
import 'package:vpnexues_partner/screens/sos_screen.dart';
import 'package:vpnexues_partner/screens/vehicle_screen.dart';
import 'package:vpnexues_partner/screens/zone_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> _buildState(
  Future<http.Response> Function(http.BaseRequest request) handler, {
  Map<String, dynamic>? partner,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(
    ApiClient(
      prefs,
      vault: MemoryVault(),
      httpClient: MockClient((request) => handler(request)),
    ),
  );
  state.booting = false;
  state.partner =
      partner ??
      {
        'id': 'partner-1',
        'fullName': 'Test Partner',
        'status': 'active',
        'isOnline': false,
      };
  return state;
}

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void _phoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home distinguishes an order load failure from an empty list', (
    tester,
  ) async {
    _phoneViewport(tester);
    var failOrders = true;
    final state = await _buildState((request) async {
      final path = request.url.path;
      if (path.endsWith('/v1/earnings/summary')) {
        return jsonResponse(200, {
          'netPaise': 0,
          'deliveries': 0,
          'availableBalancePaise': 0,
        });
      }
      if (path.endsWith('/v1/orders')) {
        if (failOrders) {
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Unavailable'},
          });
        }
        return http.Response(
          '[]',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (path.endsWith('/v1/notifications')) {
        return jsonResponse(200, {'unreadCount': 0});
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(HomeTab(state: state, onOpenTab: (_) {})));
    await tester.pump();
    await tester.pump();

    expect(find.text("Couldn't load orders"), findsOneWidget);
    expect(find.text("Couldn't load your orders"), findsOneWidget);
    expect(find.text('Tap to retry'), findsOneWidget);
    expect(find.text('All caught up'), findsNothing);

    failOrders = false;
    await tester.tap(find.text('Tap to retry'));
    await tester.pump();
    await tester.pump();

    expect(find.text("Couldn't load orders"), findsNothing);
    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgets('money shows unavailable earnings with retry instead of zero', (
    tester,
  ) async {
    _phoneViewport(tester);
    var fail = true;
    final state = await _buildState((request) async {
      if (request.url.path.endsWith('/v1/earnings/summary')) {
        if (fail) throw http.ClientException('offline');
        return jsonResponse(200, {
          'netPaise': 0,
          'deliveries': 0,
          'availableBalancePaise': 0,
        });
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(MoneyTab(state: state, onOpenTab: (_) {})));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining("Couldn't load earnings"), findsOneWidget);
    expect(
      find.textContaining('Withdraw balance unavailable'),
      findsOneWidget,
    );
    expect(find.text('Tap to retry'), findsOneWidget);
    expect(find.text('₹0'), findsNothing);

    fail = false;
    await tester.tap(find.text('Tap to retry'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining("Couldn't load earnings"), findsNothing);
    expect(find.textContaining('after deductions'), findsOneWidget);
    expect(find.textContaining('Withdraw now'), findsOneWidget);
  });

  testWidgets('city picker lists every city and allows selecting the last one', (
    tester,
  ) async {
    _phoneViewport(tester);
    final hubRequests = <String>[];
    final cities = [
      for (var i = 1; i <= 5; i++) {'id': i, 'name': 'City $i'},
    ];
    final state = await _buildState(
      (request) async {
        final path = request.url.path;
        if (path.endsWith('/v1/cities')) {
          return http.Response(
            '[${cities.map((c) => '{"id":${c['id']},"name":"${c['name']}"}').join(',')}]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        if (path.contains('/v1/cities/') && path.endsWith('/hubs')) {
          hubRequests.add(path);
          return http.Response(
            '[{"id":7,"name":"City Hub"}]',
            200,
            headers: {'Content-Type': 'application/json'},
          );
        }
        return jsonResponse(200, {});
      },
      partner: {
        'id': 'partner-1',
        'fullName': 'Test Partner',
        'city': {'id': 1, 'name': 'City 1'},
      },
    );

    await tester.pumpWidget(_app(ChangeCityScreen(state: state)));
    await tester.pump();
    await tester.pump();

    for (final city in cities) {
      expect(find.text(city['name'] as String), findsWidgets);
    }
    expect(find.text('No cities are available right now. Try again shortly.'), findsNothing);
    expect(find.byType(SingleChildScrollView), findsOneWidget);

    await tester.tap(find.text('City 5'));
    await tester.pump();
    await tester.pump();

    expect(hubRequests, contains('/api/v1/cities/5/hubs'));
    expect(find.textContaining('City 5'), findsWidgets);
  });

  testWidgets('failed SOS contact lookup shows an error and retry, not empty prompt', (
    tester,
  ) async {
    _phoneViewport(tester);
    var failContacts = true;
    var contactLoads = 0;
    final state = await _buildState((request) async {
      if (request.url.path.endsWith('/v1/emergency-contacts')) {
        contactLoads++;
        if (failContacts) throw http.ClientException('offline');
        return http.Response(
          '[{"id":"c1","name":"Mom","phone":"+919876543210","relationship":"parent"}]',
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(SosScreen(state: state)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('load your emergency contacts'), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.text('ADD CONTACT'), findsNothing);
    expect(
      find.textContaining('Add someone we should call'),
      findsNothing,
    );

    failContacts = false;
    await tester.ensureVisible(find.text('RETRY'));
    await tester.pump();
    await tester.tap(find.text('RETRY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(contactLoads, 2);
    expect(find.textContaining('load your emergency contacts'), findsNothing);
    expect(find.textContaining('Mom'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('failed vehicle lookup shows unavailable state and retry', (
    tester,
  ) async {
    _phoneViewport(tester);
    var fail = true;
    var vehicleLoads = 0;
    final state = await _buildState((request) async {
      final path = request.url.path;
      if (path.endsWith('/v1/vehicle')) {
        vehicleLoads++;
        if (fail) throw http.ClientException('offline');
        return jsonResponse(200, {
          'type': 'motorbike',
          'fuel': 'petrol',
          'registrationNumber': 'KL01AB1234',
          'makeModel': 'Splendor',
          'year': 2022,
          'colour': 'Black',
        });
      }
      if (path.endsWith('/v1/documents')) {
        if (fail) throw http.ClientException('offline');
        return jsonResponse(200, {'documents': [], 'requiredDocuments': []});
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(VehicleScreen(state: state)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('load vehicle'), findsWidgets);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.textContaining('Unavailable'), findsWidgets);
    expect(find.text('Tap to add'), findsNothing);
    expect(find.text('Add your vehicle to start delivering'), findsNothing);
    expect(find.text('Add vehicle details'), findsNothing);

    fail = false;
    await tester.tap(find.text('RETRY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(vehicleLoads, 2);
    expect(find.textContaining('load vehicle'), findsNothing);
    expect(find.text('KL01AB1234'), findsOneWidget);
    expect(find.text('Tap to add'), findsNothing);
  });

  testWidgets('language save reports partial success and stays open', (
    tester,
  ) async {
    _phoneViewport(tester);
    final patchPaths = <String>[];
    final state = await _buildState(
      (request) async {
        final path = request.url.path;
        if (path.endsWith('/v1/me') && request.method == 'PATCH') {
          patchPaths.add(path);
          return jsonResponse(200, {'language': 'ta'});
        }
        if (path.endsWith('/v1/me/settings') && request.method == 'PATCH') {
          patchPaths.add(path);
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Settings temporarily unavailable'},
          });
        }
        if (path.endsWith('/v1/me/settings')) {
          return jsonResponse(200, {'language': 'en', 'voiceNavigation': true});
        }
        if (path.endsWith('/v1/me')) {
          return jsonResponse(200, {
            'id': 'partner-1',
            'fullName': 'Test Partner',
            'language': 'en',
            'status': 'active',
          });
        }
        if (path.endsWith('/v1/notifications')) {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(200, {});
      },
      partner: {
        'id': 'partner-1',
        'fullName': 'Test Partner',
        'language': 'en',
        'status': 'active',
      },
    );

    await tester.pumpWidget(_app(LanguageScreen(state: state)));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('தமிழ்'));
    await tester.pump();
    await tester.tap(find.text('APPLY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining(
        'Language saved, but the voice setting could not be saved',
      ),
      findsOneWidget,
    );
    expect(find.byType(LanguageScreen), findsOneWidget);
    expect(patchPaths, containsAll(['/api/v1/me', '/api/v1/me/settings']));
    expect(state.locale.languageCode, 'ta');
    expect(state.settings['language'], 'ta');
  });

  testWidgets('notification refresh failure keeps items and shows a retry banner', (
    tester,
  ) async {
    _phoneViewport(tester);
    var failGet = false;
    final itemId = '11111111-1111-1111-1111-111111111111';
    final state = await _buildState((request) async {
      final path = request.url.path;
      if (path.endsWith('/v1/notifications') && request.method == 'GET') {
        if (failGet) throw http.ClientException('offline');
        return jsonResponse(200, {
          'unreadCount': 1,
          'items': [
            {
              'id': itemId,
              'title': 'Payout processed',
              'body': '₹500 sent to your bank.',
              'category': 'payout',
              'readAt': null,
              'createdAt': '2026-12-21T10:00:00Z',
            },
          ],
        });
      }
      if (path.endsWith('/v1/notifications/read') &&
          request.method == 'POST') {
        return jsonResponse(200, {'ok': true});
      }
      if (path.endsWith('/v1/notifications/$itemId/read')) {
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(NotificationsScreen(state: state)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Payout processed'), findsOneWidget);

    failGet = true;
    await tester.tap(find.text('Mark all read'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Payout processed'), findsOneWidget);
    expect(
      find.textContaining("Couldn't refresh notifications"),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(
      find.textContaining('No notifications yet'),
      findsNothing,
    );
  });

  testWidgets('initial notification load failure shows an error and retry', (
    tester,
  ) async {
    _phoneViewport(tester);
    var failGet = true;
    final state = await _buildState((request) async {
      final path = request.url.path;
      if (path.endsWith('/v1/notifications') && request.method == 'GET') {
        if (failGet) throw http.ClientException('offline');
        return jsonResponse(200, {
          'unreadCount': 0,
          'items': [
            {
              'id': '22222222-2222-2222-2222-222222222222',
              'title': 'Welcome aboard',
              'body': 'Your partner account is active.',
              'category': 'account',
              'readAt': '2026-12-21T10:00:00Z',
              'createdAt': '2026-12-21T10:00:00Z',
            },
          ],
        });
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(NotificationsScreen(state: state)));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining("Couldn't load notifications"),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('No notifications yet'), findsNothing);

    failGet = false;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining("Couldn't load notifications"), findsNothing);
    expect(find.text('Welcome aboard'), findsOneWidget);
  });

  testWidgets('failed mark-read rolls back the optimistic read state', (
    tester,
  ) async {
    _phoneViewport(tester);
    final readResponse = Completer<http.Response>();
    final itemId = '33333333-3333-3333-3333-333333333333';
    final state = await _buildState((request) async {
      final path = request.url.path;
      if (path.endsWith('/v1/notifications') && request.method == 'GET') {
        return jsonResponse(200, {
          'unreadCount': 1,
          'items': [
            {
              'id': itemId,
              'title': 'New order assigned',
              'body': 'Pickup is ready.',
              'category': 'promo',
              'readAt': null,
              'createdAt': '2026-12-21T10:00:00Z',
            },
          ],
        });
      }
      if (path.endsWith('/v1/notifications/$itemId/read')) {
        return readResponse.future;
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(NotificationsScreen(state: state)));
    await tester.pump();
    await tester.pump();

    Color tileColor() {
      final tile = find
          .ancestor(
            of: find.text('New order assigned'),
            matching: find.byType(GestureDetector),
          )
          .first;
      final container = tester.widget<Container>(
        find.descendant(of: tile, matching: find.byType(Container)).first,
      );
      return (container.decoration as BoxDecoration).color!;
    }

    expect(tileColor(), const Color(0xFFF3F7E9));

    await tester.tap(find.text('New order assigned'));
    await tester.pump();
    expect(
      tileColor(),
      Colors.white,
      reason: 'opening a notification optimistically marks it read',
    );

    readResponse.complete(
      jsonResponse(500, {
        'error': {'code': 'SERVER', 'message': 'Unavailable'},
      }),
    );
    await tester.pump();
    await tester.pump();

    expect(
      tileColor(),
      const Color(0xFFF3F7E9),
      reason: 'a failed mark-read must restore the unread visual state',
    );
  });

  testWidgets('hidden money tab stops polling after its initial load', (
    tester,
  ) async {
    _phoneViewport(tester);
    var earningsCalls = 0;
    final state = await _buildState((request) async {
      if (request.url.path.endsWith('/v1/earnings/summary')) {
        earningsCalls++;
        return jsonResponse(200, {
          'netPaise': 0,
          'deliveries': 0,
          'availableBalancePaise': 0,
        });
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(
      _app(MoneyTab(state: state, onOpenTab: (_) {}, active: false)),
    );
    await tester.pump();
    await tester.pump();
    expect(earningsCalls, 1);

    await tester.pump(const Duration(seconds: 31));
    expect(earningsCalls, 1);
  });

  testWidgets('emergency contact rejects numeric-only name', (tester) async {
    _phoneViewport(tester);
    var postCalls = 0;
    final state = await _buildState((request) async {
      if (request.url.path.endsWith('/v1/emergency-contacts') &&
          request.method == 'GET') {
        return http.Response.bytes(
          '[]'.codeUnits,
          200,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path.endsWith('/v1/emergency-contacts') &&
          request.method == 'POST') {
        postCalls++;
        return jsonResponse(201, {'id': 'c1'});
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(SosScreen(state: state)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.ensureVisible(find.text('ADD CONTACT'));
    await tester.tap(find.text('ADD CONTACT'));
    await tester.pump();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '123456');
    await tester.enterText(fields.at(1), '9876543210');
    await tester.ensureVisible(find.text('SAVE CONTACT'));
    await tester.tap(find.text('SAVE CONTACT'));
    await tester.pump();

    expect(postCalls, 0);
    expect(
      find.textContaining('Use letters only'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('bank screen shows saved bank account even if documents fail', (
    tester,
  ) async {
    _phoneViewport(tester);
    final state = await _buildState((request) async {
      if (request.url.path.endsWith('/v1/payout-methods')) {
        return http.Response.bytes(
          '[{"id":"pm1","type":"bank_account","bankName":"HDFC Bank","accountLast4":"4321","accountHolderName":"Test Partner","accountType":"savings","isPrimary":true,"verification":"pending"}]'
              .codeUnits,
          200,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path.endsWith('/v1/documents')) {
        return jsonResponse(500, {
          'error': {'code': 'SERVER', 'message': 'Unavailable'},
        });
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(_app(BankScreen(state: state)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('No payout account yet'), findsNothing);
    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.textContaining('4321'), findsWidgets);
  });

  testWidgets('add bank account screen is scrollable for keyboard visibility', (
    tester,
  ) async {
    _phoneViewport(tester);
    final state = await _buildState((request) async => jsonResponse(200, {}));

    await tester.pumpWidget(_app(AddPayoutScreen(state: state, mode: 'bank')));
    await tester.pump();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('IFSC code'), findsOneWidget);
  });

  testWidgets('RootGate enters HomeShell when loggedIn becomes true', (
    tester,
  ) async {
    _phoneViewport(tester);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(
      ApiClient(
        prefs,
        vault: MemoryVault(),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/v1/me')) {
            return jsonResponse(200, {
              'id': 'partner-1',
              'fullName': 'Test Partner',
              'status': 'active',
            });
          }
          if (request.url.path.endsWith('/v1/orders')) {
            return http.Response.bytes(
              '[]'.codeUnits,
              200,
              headers: {'Content-Type': 'application/json; charset=utf-8'},
            );
          }
          return jsonResponse(200, {});
        }),
      ),
    );
    state.booting = false;

    await tester.pumpWidget(_app(RootGate(state: state)));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(HomeShell), findsNothing);

    await state.api.setTokens({
      'accessToken': 'tok-1',
      'refreshToken': 'ref-1',
      'expiresIn': 3600,
    });
    await state.loadMe();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('uploaded document thumbnail opens preview instead of picker', (
    tester,
  ) async {
    _phoneViewport(tester);
    final state = await _buildState((request) async => jsonResponse(200, {}));
    // 1x1 transparent PNG
    final pngBytes = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);

    await tester.pumpWidget(
      _app(
        DocumentUploadScreen(
          state: state,
          type: 'vehicle_rc',
          existing: {
            'id': 'doc-rc-1',
            'type': 'vehicle_rc',
            'status': 'in_review',
            'bytes': pngBytes,
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Tap to preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('Upload photo'), findsNothing);
  });

  testWidgets('delete vehicle document calls DELETE with document ID', (
    tester,
  ) async {
    _phoneViewport(tester);
    final deletedPaths = <String>[];
    final state = await _buildState((request) async {
      if (request.method == 'DELETE') {
        deletedPaths.add(request.url.path);
        return jsonResponse(200, {'ok': true});
      }
      return jsonResponse(200, {});
    });

    await tester.pumpWidget(
      _app(
        DocumentUploadScreen(
          state: state,
          type: 'vehicle_rc',
          existing: {
            'id': '11111111-1111-1111-1111-111111111111',
            'type': 'vehicle_rc',
            'status': 'in_review',
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Delete document?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      deletedPaths,
      contains('/api/v1/documents/11111111-1111-1111-1111-111111111111'),
    );
  });

  testWidgets('full pickup, status, and delivery journey works end-to-end', (
    tester,
  ) async {
    _phoneViewport(tester);
    var status = 'assigned';
    var scanned = false;
    final calls = <String>[];
    const orderId = '11111111-1111-1111-1111-111111111111';

    final state = await _buildState((request) async {
      final path = request.url.path;
      calls.add('${request.method} $path');
      if (path.endsWith('/v1/orders/$orderId') && request.method == 'GET') {
        return jsonResponse(200, {
          'id': orderId,
          'orderCode': 'VPX-9001',
          'status': status,
          'customerName': 'Arjun',
          'customerPhoneMasked': '+91 ••••• 54321',
          'dropAddress': '12 Anna Salai, Chennai',
          'dropLat': 13.0827,
          'dropLng': 80.2707,
          'distanceKm': 3.5,
          'etaMinutes': 12,
          'payBasePaise': 4000,
          'payDistancePaise': 2000,
          'tipPaise': 500,
          'earningPaise': 6500,
          'pickup': {
            'id': 'hub-1',
            'name': 'Adyar Hub',
            'address': 'Adyar Main Rd',
            'lat': 13.0012,
            'lng': 80.2565,
          },
          'crates': [
            {
              'id': 'crate-1',
              'position': 1,
              'label': 'Crate A',
              'weightGrams': 1200,
              'qrCode': 'CRATE-QR-1',
              'scanned': scanned,
            },
          ],
          'timeline': [],
        });
      }
      if (path.endsWith('/v1/orders/$orderId/accept')) {
        status = 'accepted';
        return jsonResponse(200, {'ok': true, 'status': 'accepted'});
      }
      if (path.endsWith('/v1/orders/$orderId/crates/scan')) {
        scanned = true;
        return jsonResponse(200, {
          'ok': true,
          'crate': {'position': 1, 'label': 'Crate A'},
          'scanned': 1,
          'total': 1,
          'complete': true,
        });
      }
      if (path.endsWith('/v1/orders/$orderId/pickup')) {
        status = 'picked_up';
        return jsonResponse(200, {'ok': true, 'status': 'picked_up'});
      }
      if (path.endsWith('/v1/orders/$orderId/arrive')) {
        status = 'arrived';
        return jsonResponse(200, {'ok': true, 'status': 'arrived'});
      }
      if (path.endsWith('/v1/orders/$orderId/deliver')) {
        status = 'delivered';
        return jsonResponse(200, {'ok': true, 'status': 'delivered', 'earnedPaise': 6500});
      }
      if (path.endsWith('/v1/orders') && request.method == 'GET') {
        return http.Response.bytes(
          '[]'.codeUnits,
          200,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
        );
      }
      return jsonResponse(200, {});
    });

    // 1. OrderDetailScreen: accept assigned order -> proceeds to PickupQrScreen
    await tester.pumpWidget(_app(OrderDetailScreen(state: state, orderId: orderId)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('#VPX-9001'), findsOneWidget);
    await tester.tap(find.text('ACCEPT ORDER'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(status, 'accepted');

    await tester.tap(find.text('SCAN PICKUP QR'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(PickupQrScreen), findsOneWidget);

    // 2. PickupQrScreen: scan crate manually -> confirm pickup -> TripScreen
    await tester.tap(find.text('SCAN 1 MORE CRATE'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'CRATE-QR-1');
    await tester.tap(find.text('VERIFY CRATE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(scanned, isTrue);

    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('CONFIRM PICKUP & START TRIP'));
    await tester.pumpAndSettle();
    expect(status, 'picked_up');
    expect(find.byType(TripScreen), findsOneWidget);

    // 3. HandOverScreen: enter 4-digit delivery code -> DeliveredScreen
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(_app(HandOverScreen(state: state, orderId: orderId)));
    await tester.pumpAndSettle();

    final codeFields = find.byType(TextField);
    await tester.enterText(codeFields.at(0), '1');
    await tester.enterText(codeFields.at(1), '2');
    await tester.enterText(codeFields.at(2), '3');
    await tester.enterText(codeFields.at(3), '4');
    await tester.tap(find.text('CONFIRM DELIVERY'));
    await tester.pumpAndSettle();

    expect(status, 'delivered');
    expect(find.byType(DeliveredScreen), findsOneWidget);
    expect(
      calls,
      containsAll([
        'POST /api/v1/orders/$orderId/accept',
        'POST /api/v1/orders/$orderId/crates/scan',
        'POST /api/v1/orders/$orderId/pickup',
        'POST /api/v1/orders/$orderId/deliver',
      ]),
    );
  });
}
