import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/screens/zone_screen.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'auth/fakes.dart';

Future<AppState> buildState(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(prefs, vault: MemoryVault(), httpClient: client);
  api.accessToken = 'test-access';
  final state = AppState(api);
  state.partner = {
    'id': 1,
    'city': {'id': 1, 'name': 'Colombo'},
  };
  return state;
}

Future<void> pumpZone(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(MaterialApp(home: ZoneScreen(state: state)));
  await tester.pump();
  await tester.pumpAndSettle();
}

Map<String, dynamic> zonePayload({
  Object? hubId = 7,
  Object? hubName = 'Colombo Central',
  Object? deliveryRadiusKm = 5,
  Object? allowedRadiiKm = const [3, 5, 7],
  Object? recommendedRadiusKm = 5,
  Object? areasByRadius = const {
    '5': ['Fort', 'Pettah'],
  },
}) => {
  'hubId': hubId,
  'hubName': hubName,
  'city': 'Colombo',
  'deliveryRadiusKm': deliveryRadiusKm,
  'allowedRadiiKm': allowedRadiiKm,
  'recommendedRadiusKm': recommendedRadiusKm,
  'areasByRadius': areasByRadius,
};

http.Response profileResponse() =>
    jsonResponse(200, {'id': 1, 'fullName': 'Zone Partner', 'isOnline': false});

http.Response jsonListResponse(int status, List<dynamic> body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'Content-Type': 'application/json'},
);

void main() {
  testWidgets('zone location control falls back to manual selection when detection fails', (tester) async {
    var reads = 0;
    final state = await buildState(MockClient((request) async {
      if (request.url.path == '/api/v1/cities') {
        return jsonListResponse(200, [
          {'id': 1, 'name': 'Colombo', 'state': 'Western'},
        ]);
      }
      if (request.url.path.startsWith('/api/v1/cities/')) {
        return jsonListResponse(200, []);
      }
      expect(request.url.path, '/api/v1/me/zone');
      reads++;
      return jsonResponse(200, zonePayload());
    }));
    await pumpZone(tester, state);
    await tester.tap(find.byIcon(LucideIcons.locateFixed));
    await tester.pumpAndSettle();
    // Picker opens immediately; let the location attempt time out in the
    // background while manual selection stays available.
    await tester.pump(const Duration(seconds: 70));
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(tester.takeException(), isNull);
    expect(find.text('Choose your delivery city'), findsOneWidget);
    expect(find.text('Colombo'), findsOneWidget);
    expect(find.text('USE MY CURRENT LOCATION'), findsOneWidget);
  });

  testWidgets('zone has one back and one location control at different sizes', (tester) async {
    final state = await buildState(MockClient((_) async => jsonResponse(200, zonePayload())));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final size in [const Size(320, 640), const Size(412, 915)]) {
      tester.view.physicalSize = size;
      await pumpZone(tester, state);
      expect(find.byIcon(LucideIcons.arrowLeft), findsOneWidget);
      expect(find.byIcon(LucideIcons.locateFixed), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a forbidden zone request is distinct from an unassigned hub', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        expect(request.url.path, '/api/v1/me/zone');
        expect(request.headers['Authorization'], 'Bearer test-access');
        return http.Response('', 403);
      }),
    );

    await pumpZone(tester, state);

    expect(find.text('Zone unavailable'), findsOneWidget);
    expect(
      find.textContaining('not authorized to view My Zone'),
      findsOneWidget,
    );
    expect(find.text('No hub assigned'), findsNothing);
    expect(find.textContaining('Zone refreshed'), findsNothing);
  });

  testWidgets('shows assigned hub, backend allowed radii and covered areas', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/me/zone');
        expect(request.headers['Authorization'], 'Bearer test-access');
        return jsonResponse(200, zonePayload());
      }),
    );

    await pumpZone(tester, state);

    expect(find.text('Colombo Central'), findsOneWidget);
    expect(find.text('Your hub'), findsOneWidget);
    expect(find.text('3 km'), findsOneWidget);
    expect(find.text('5 km'), findsNWidgets(2)); // current value + option
    expect(find.text('7 km'), findsOneWidget);
    expect(find.text('Fort'), findsOneWidget);
    expect(find.text('Pettah'), findsOneWidget);
  });

  testWidgets('missing hub is explained and radius saving is disabled', (
    tester,
  ) async {
    var puts = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.method == 'PUT') {
          puts++;
          return jsonResponse(200, {'radiusKm': 5});
        }
        return jsonResponse(200, zonePayload(hubId: null, hubName: null));
      }),
    );

    await pumpZone(tester, state);

    expect(find.text('No hub assigned'), findsOneWidget);
    expect(find.textContaining('Assign a hub'), findsOneWidget);
    expect(find.text('Your hub'), findsNothing);

    await tester.tap(find.text('SAVE RADIUS'));
    await tester.pump();
    expect(puts, 0);
  });

  testWidgets('missing allowed radii does not imply a savable fallback', (
    tester,
  ) async {
    var puts = 0;
    final state = await buildState(
      MockClient((request) async {
        if (request.method == 'PUT') {
          puts++;
          return jsonResponse(200, {'radiusKm': 5});
        }
        return jsonResponse(200, zonePayload(allowedRadiiKm: const []));
      }),
    );

    await pumpZone(tester, state);

    expect(find.text('No radius options available'), findsOneWidget);
    expect(find.text('3 km'), findsNothing);
    expect(find.text('5 km service radius'), findsOneWidget);
    expect(find.text('7 km'), findsNothing);

    await tester.tap(find.text('SAVE RADIUS'));
    await tester.pump();
    expect(puts, 0);
  });

  testWidgets('zone loading failure is not shown as an unassigned hub', (
    tester,
  ) async {
    final state = await buildState(
      MockClient((request) async {
        return jsonResponse(500, {
          'error': {'code': 'SERVER', 'message': 'Zone service unavailable'},
        });
      }),
    );

    await pumpZone(tester, state);

    expect(find.text('Zone unavailable'), findsOneWidget);
    expect(find.textContaining('Could not load My Zone'), findsOneWidget);
    expect(find.text('No hub assigned'), findsNothing);
  });

  testWidgets('saves the selected radius and refreshes the profile', (
    tester,
  ) async {
    var puts = 0;
    var meCalls = 0;
    Map<String, dynamic>? putBody;
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/me/zone' && request.method == 'GET') {
          return jsonResponse(200, zonePayload());
        }
        if (path == '/api/v1/me/zone/radius' && request.method == 'PUT') {
          puts++;
          putBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(200, {'radiusKm': 7});
        }
        if (path == '/api/v1/me') {
          meCalls++;
          return jsonResponse(200, {
            'id': 1,
            'fullName': 'Zone Partner',
            'isOnline': false,
            'deliveryRadiusKm': 5,
          });
        }
        if (path == '/api/v1/me/settings') return jsonResponse(200, {});
        if (path == '/api/v1/notifications') {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
        });
      }),
    );

    await pumpZone(tester, state);
    await tester.tap(find.text('7 km'));
    await tester.tap(find.text('SAVE RADIUS'));
    await tester.pumpAndSettle();

    expect(puts, 1);
    expect(putBody, {'radiusKm': 7});
    expect(meCalls, 1);
    expect(find.textContaining('Delivery radius set to 7 km'), findsOneWidget);
    expect(state.partner?['deliveryRadiusKm'], 7);
  });

  testWidgets(
    'reopening My Zone keeps the confirmed radius while GET is stale',
    (tester) async {
      final state = await buildState(
        MockClient((request) async {
          return jsonResponse(200, zonePayload(deliveryRadiusKm: 5));
        }),
      );
      state.updateConfirmedRadius(7);

      await pumpZone(tester, state);

      expect(find.textContaining('7 km service radius'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.textContaining('5 km service radius'), findsNothing);
    },
  );

  testWidgets(
    'a 403 save is reported clearly and does not refresh the profile',
    (tester) async {
      var meCalls = 0;
      final state = await buildState(
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/me/zone') {
            return jsonResponse(200, zonePayload());
          }
          if (path == '/api/v1/me/zone/radius') {
            return http.Response('', 403);
          }
          if (path == '/api/v1/me') {
            meCalls++;
            return profileResponse();
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
          });
        }),
      );

      await pumpZone(tester, state);
      await tester.tap(find.text('SAVE RADIUS'));
      await tester.pumpAndSettle();

      expect(find.textContaining('not allowed'), findsOneWidget);
      expect(find.textContaining('403'), findsNothing);
      expect(find.textContaining('Delivery radius set'), findsNothing);
      expect(meCalls, 0);
    },
  );

  testWidgets(
    'a successful save is not reported as failed when profile refresh fails',
    (tester) async {
      var puts = 0;
      final state = await buildState(
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/me/zone') {
            return jsonResponse(200, zonePayload());
          }
          if (path == '/api/v1/me/zone/radius') {
            puts++;
            return jsonResponse(200, {'radiusKm': 5});
          }
          if (path == '/api/v1/me') {
            return jsonResponse(500, {
              'error': {'code': 'SERVER', 'message': 'Profile unavailable'},
            });
          }
          if (path == '/api/v1/me/settings') return jsonResponse(200, {});
          if (path == '/api/v1/notifications') {
            return jsonResponse(200, {'unreadCount': 0});
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
          });
        }),
      );

      await pumpZone(tester, state);
      await tester.tap(find.text('SAVE RADIUS'));
      await tester.pumpAndSettle();

      expect(puts, 1);
      expect(find.textContaining('Radius saved'), findsOneWidget);
      expect(
        find.textContaining('profile could not be refreshed'),
        findsOneWidget,
      );
      expect(find.textContaining('Delivery radius set'), findsNothing);
    },
  );

  testWidgets('duplicate save taps issue a single radius request', (
    tester,
  ) async {
    final gate = Completer<void>();
    var puts = 0;
    final state = await buildState(
      MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/me/zone') {
          return jsonResponse(200, zonePayload());
        }
        if (path == '/api/v1/me/zone/radius') {
          await gate.future;
          puts++;
          return jsonResponse(200, {'radiusKm': 5});
        }
        if (path == '/api/v1/me') return profileResponse();
        if (path == '/api/v1/me/settings') return jsonResponse(200, {});
        if (path == '/api/v1/notifications') {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
        });
      }),
    );

    await pumpZone(tester, state);
    // Second tap lands while the first request is still in flight.
    await tester.tap(find.text('SAVE RADIUS'));
    await tester.tap(find.text('SAVE RADIUS'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(puts, 1);
  });

  testWidgets(
    'change request requires an explicit hub and sends the selected one',
    (tester) async {
      final posts = <Map<String, dynamic>>[];
      final state = await buildState(
        MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/cities') {
            return jsonListResponse(200, [
              {'id': 1, 'name': 'Colombo'},
              {'id': 2, 'name': 'Kandy'},
            ]);
          }
          if (path == '/api/v1/cities/1/hubs') {
            return jsonListResponse(200, [
              {'id': 'h1', 'name': 'Hub A'},
              {'id': 'h2', 'name': 'Hub B'},
            ]);
          }
          if (path == '/api/v1/me/zone/change-request') {
            posts.add(jsonDecode(request.body) as Map<String, dynamic>);
            return jsonResponse(201, {'id': 1, 'status': 'pending'});
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected $path'},
          });
        }),
      );

      await tester.pumpWidget(
        MaterialApp(home: ChangeCityScreen(state: state)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('SEND REQUEST TO SUPPORT'));
      await tester.pumpAndSettle();
      expect(posts, isEmpty);
      expect(find.text('Choose a delivery hub'), findsOneWidget);

      await tester.tap(find.text('Hub B'));
      await tester.pump();
      await tester.tap(find.text('SEND REQUEST TO SUPPORT'));
      await tester.pumpAndSettle();

      expect(posts, [
        {'cityId': 1, 'hubId': 'h2'},
      ]);
    },
  );

  testWidgets(
    'zone falls back to the profile when the live zone endpoint is forbidden',
    (tester) async {
      final state = await buildState(
        MockClient((request) async {
          if (request.url.path == '/api/v1/me/zone') {
            return http.Response('', 403);
          }
          return jsonResponse(500, {'error': 'unexpected'});
        }),
      );
      state.partner = {
        'id': 1,
        'city': {
          'type': 'json',
          'value': '{"id": 17, "name": "Ahmedabad"}',
        },
        'hub': {
          'type': 'json',
          'value': '{"id": "hub-1", "name": "Anna Nagar Hub"}',
        },
        'deliveryRadiusKm': 3,
      };

      await pumpZone(tester, state);

      expect(find.text('Anna Nagar Hub'), findsOneWidget);
      expect(find.text('Zone unavailable'), findsNothing);
      expect(find.text('3 km service radius'), findsOneWidget);
    },
  );
}
