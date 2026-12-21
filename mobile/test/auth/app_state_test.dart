import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';
import 'package:vpnexues_partner/core/token_vault.dart';
import 'package:vpnexues_partner/state/app_state.dart';

import 'fakes.dart';

Future<AppState> buildState(MemoryVault vault, http.Client httpClient) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return AppState(ApiClient(prefs, vault: vault, httpClient: httpClient));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global'),
      (methodCall) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'),
      (methodCall) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global/events'),
      (methodCall) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers/events'),
      (methodCall) async => null,
    );
  });
  test('boot keeps a stored session when the network is unavailable', () async {
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          return http.Response('[]', 200);
        }
        throw http.ClientException('offline');
      }),
    );

    await state.boot();

    expect(state.booting, isFalse);
    expect(state.offline, isTrue);
    expect(state.api.refreshToken, 'refresh-old');
    expect(vault.pair?.refreshToken, 'refresh-old');
  });

  test('boot clears a session only on a definitive auth failure', () async {
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/cities')) {
          return http.Response('[]', 200);
        }
        return jsonResponse(401, {
          'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
        });
      }),
    );

    await state.boot();

    expect(state.booting, isFalse);
    expect(state.api.refreshToken, isNull);
    expect(vault.pair, isNull);
    expect(state.partner, isNull);
  });

  test('offline logout clears locally and queues server revocation', () async {
    final vault = MemoryVault(
      cachedProfile: const CachedPartnerProfile(
        partnerId: 'partner-a',
        fullName: 'Partner A',
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async => throw http.ClientException('offline')),
    );
    await state.api.setTokens(tokenResponse('access-old', 'refresh-old'));

    await state.logout();

    expect(state.api.refreshToken, isNull);
    expect(state.offline, isTrue);
    expect(vault.pair, isNull);
    expect(vault.pendingRevocation, 'refresh-old');
    expect(vault.cachedProfile, isNull);
    expect(state.cachedPartner, isNull);
  });

  test(
    'concurrent logout immediately clears UI and sends one server request',
    () async {
      final logoutStarted = Completer<void>();
      final logoutResponse = Completer<http.Response>();
      var logoutCalls = 0;
      final vault = MemoryVault();
      final state = await buildState(
        vault,
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/auth/logout')) {
            logoutCalls++;
            logoutStarted.complete();
            return logoutResponse.future;
          }
          return jsonResponse(200, {});
        }),
      );
      await state.api.setTokens(tokenResponse('access-old', 'refresh-old'));
      state.partner = {'id': 'partner-a', 'fullName': 'Partner A'};

      final first = state.logout();
      expect(
        state.partner,
        isNull,
        reason: 'logout invalidates UI before network',
      );
      expect(state.api.refreshToken, isNull);
      final second = state.logout();
      await logoutStarted.future;
      logoutResponse.complete(jsonResponse(200, {'ok': true}));
      await Future.wait([first, second]);

      expect(logoutCalls, 1);
      expect(vault.pair, isNull);
      expect(vault.pendingRevocation, isNull);
    },
  );

  test('offline startup keeps cached profile display-only', () async {
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        partnerId: 'partner-cached',
      ),
      cachedProfile: const CachedPartnerProfile(
        partnerId: 'partner-cached',
        fullName: 'Cached Partner',
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async => throw http.ClientException('offline')),
    );

    await state.boot();

    expect(state.offline, isTrue);
    expect(state.cachedPartner?.fullName, 'Cached Partner');
    expect(state.partner, isNull, reason: 'cache must never authorize access');
    expect(state.loggedIn, isFalse);
  });

  test('account-mismatched cached profile is discarded', () async {
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        partnerId: 'partner-current',
      ),
      cachedProfile: const CachedPartnerProfile(
        partnerId: 'partner-previous',
        fullName: 'Previous Account',
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async => throw http.ClientException('offline')),
    );

    await state.boot();

    expect(state.cachedPartner, isNull);
    expect(vault.cachedProfile, isNull);
    expect(state.partner, isNull);
  });

  test('boot restores a valid secure session and loads partner data', () async {
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final paths = <String>[];
    final state = await buildState(
      vault,
      MockClient((request) async {
        final path = request.url.path;
        paths.add(path);
        if (path.endsWith('/v1/cities')) {
          return http.Response('[{"id":1,"name":"Test City"}]', 200);
        }
        if (path.endsWith('/v1/me')) {
          return jsonResponse(200, {
            'id': 'partner-restored-uuid',
            'fullName': 'Restored Partner',
            'status': 'active',
            'isOnline': true,
            'kycStatus': 'verified',
          });
        }
        if (path.endsWith('/v1/me/settings')) {
          return jsonResponse(200, {'language': 'en'});
        }
        if (path.endsWith('/v1/notifications')) {
          return jsonResponse(200, {'unreadCount': 2});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected'},
        });
      }),
    );

    await state.boot();

    expect(state.booting, isFalse);
    expect(state.offline, isFalse);
    expect(state.partner, isNotNull);
    expect(state.name, 'Restored Partner');
    expect(state.partnerId, 'partner-restored-uuid');
    expect(state.accountStatus, 'active');
    expect(state.online, isTrue);
    expect(state.settings['language'], 'en');
    expect(state.unread, 2);
    expect(state.api.accessToken, 'access-old');
    expect(state.api.refreshToken, 'refresh-old');
    expect(vault.pair?.refreshToken, 'refresh-old');
    expect(vault.pair?.partnerId, 'partner-restored-uuid');
    expect(vault.cachedProfile?.partnerId, 'partner-restored-uuid');
    expect(vault.cachedProfile?.fullName, 'Restored Partner');
    expect(paths, contains('/api/v1/me'));
    expect(paths, contains('/api/v1/me/settings'));
    expect(paths, contains('/api/v1/notifications'));
  });

  test(
    'concurrent resumes validate once and share a single proactive refresh',
    () async {
      final vault = MemoryVault(
        pair: TokenPair(
          accessToken: 'access-old',
          refreshToken: 'refresh-old',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
      );
      var meCalls = 0;
      var refreshCalls = 0;
      final authHeaders = <String?>[];
      final state = await buildState(
        vault,
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/v1/cities')) return http.Response('[]', 200);
          if (path.endsWith('/v1/auth/refresh')) {
            refreshCalls++;
            return jsonResponse(
              200,
              backendTokenResponse('access-resumed', 'refresh-resumed'),
            );
          }
          if (path.endsWith('/v1/me')) {
            meCalls++;
            authHeaders.add(request.headers['Authorization']);
            return jsonResponse(200, {
              'id': 'validated-partner',
              'fullName': 'Validated Partner',
            });
          }
          if (path.endsWith('/v1/me/settings')) return jsonResponse(200, {});
          if (path.endsWith('/v1/notifications')) {
            return jsonResponse(200, {'unreadCount': 0});
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );

      await state.boot();
      final meCallsAfterBoot = meCalls;

      // Simulate an access token that expired while the app was backgrounded.
      state.api.expiresAt = DateTime.now().toUtc().subtract(
        const Duration(minutes: 1),
      );
      await Future.wait([state.resumeSession(), state.resumeSession()]);

      expect(refreshCalls, 1, reason: 'resume refresh must be single-flight');
      expect(meCalls, meCallsAfterBoot + 1);
      expect(state.name, 'Validated Partner');
      expect(state.offline, isFalse);
      expect(state.api.accessToken, 'access-resumed');
      expect(state.api.refreshToken, 'refresh-resumed');
      expect(vault.pair?.refreshToken, 'refresh-resumed');
      expect(authHeaders.last, 'Bearer access-resumed');
    },
  );

  test(
    'retryAfterOffline restores data without discarding stored tokens',
    () async {
      final vault = MemoryVault(
        pair: TokenPair(
          accessToken: 'access-old',
          refreshToken: 'refresh-old',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
      );
      var online = false;
      final state = await buildState(
        vault,
        MockClient((request) async {
          if (!online) throw http.ClientException('offline');
          final path = request.url.path;
          if (path.endsWith('/v1/cities')) {
            return http.Response('[{"id":1,"name":"Test City"}]', 200);
          }
          if (path.endsWith('/v1/me')) {
            return jsonResponse(200, {
              'id': 'reconnected-partner',
              'fullName': 'Reconnected Partner',
            });
          }
          if (path.endsWith('/v1/me/settings')) return jsonResponse(200, {});
          if (path.endsWith('/v1/notifications')) {
            return jsonResponse(200, {'unreadCount': 0});
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );

      await state.boot();
      expect(state.offline, isTrue);
      expect(state.api.refreshToken, 'refresh-old');

      online = true;
      await state.retryAfterOffline();

      expect(state.offline, isFalse);
      expect(state.name, 'Reconnected Partner');
      expect(state.api.refreshToken, 'refresh-old');
      expect(vault.pair?.refreshToken, 'refresh-old');
    },
  );

  test(
    'new login drops previous profile and settings before loading account',
    () async {
      final vault = MemoryVault();
      final state = await buildState(
        vault,
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/v1/auth/login/firebase')) {
            return jsonResponse(
              200,
              backendTokenResponse('access-new', 'refresh-new'),
            );
          }
          if (path.endsWith('/v1/me')) {
            return jsonResponse(200, {
              'id': 'partner-b',
              'fullName': 'Partner B',
              'status': 'onboarding',
              'kycStatus': 'not_started',
            });
          }
          if (path.endsWith('/v1/me/settings')) {
            return jsonResponse(200, {'language': 'hi'});
          }
          if (path.endsWith('/v1/notifications')) {
            return jsonResponse(200, {'unreadCount': 1});
          }
          return jsonResponse(500, {
            'error': {'code': 'ERROR', 'message': 'Unexpected'},
          });
        }),
      );
      state.partner = {'id': 'partner-a', 'fullName': 'Partner A'};
      state.settings = {'language': 'ta'};
      state.unread = 7;

      await state.loginWithFirebaseIdToken('firebase-id-token');

      expect(state.partnerId, 'partner-b');
      expect(state.name, 'Partner B');
      expect(state.accountStatus, 'onboarding');
      expect(state.settings['language'], 'hi');
      expect(state.unread, 1);
    },
  );

  test(
    'profile without a server partner ID is rejected and session cleared',
    () async {
      final vault = MemoryVault();
      final state = await buildState(
        vault,
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/v1/auth/login/firebase')) {
            return jsonResponse(
              200,
              backendTokenResponse('access-new', 'refresh-new'),
            );
          }
          if (path.endsWith('/v1/me')) {
            return jsonResponse(200, {'fullName': 'Missing ID'});
          }
          return jsonResponse(200, {});
        }),
      );

      await expectLater(
        state.loginWithFirebaseIdToken('firebase-id-token'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'INVALID_PROFILE'),
        ),
      );

      expect(state.partner, isNull);
      expect(state.api.hasSession, isFalse);
      expect(vault.pair, isNull);
    },
  );

  test('late startup auth failure cannot clear a newer login session', () async {
    final oldMeStarted = Completer<void>();
    final oldMeResponse = Completer<http.Response>();
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/v1/cities')) return http.Response('[]', 200);
        if (path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(
            200,
            backendTokenResponse('access-new', 'refresh-new'),
          );
        }
        if (path.endsWith('/v1/me')) {
          if (request.headers['Authorization'] == 'Bearer access-old') {
            oldMeStarted.complete();
            return oldMeResponse.future;
          }
          if (request.headers['Authorization'] == 'Bearer access-new') {
            return jsonResponse(200, {
              'id': 'partner-b',
              'fullName': 'Partner B',
              'status': 'active',
              'kycStatus': 'verified',
            });
          }
          return jsonResponse(401, {
            'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
          });
        }
        if (path.endsWith('/v1/me/settings')) {
          return jsonResponse(200, {'language': 'hi'});
        }
        if (path.endsWith('/v1/notifications')) {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(200, {});
      }),
    );

    final boot = state.boot();
    await oldMeStarted.future;
    await state.loginWithFirebaseIdToken('firebase-id-token');
    expect(state.partnerId, 'partner-b');

    oldMeResponse.complete(
      jsonResponse(401, {
        'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
      }),
    );
    await boot;

    expect(state.partnerId, 'partner-b');
    expect(state.name, 'Partner B');
    expect(state.settings['language'], 'hi');
    expect(state.api.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
    expect(state.booting, isFalse);
    expect(state.offline, isFalse);
  });

  test('late startup profile cannot overwrite a newer login session', () async {
    final oldMeStarted = Completer<void>();
    final oldMeResponse = Completer<http.Response>();
    final vault = MemoryVault(
      pair: TokenPair(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final state = await buildState(
      vault,
      MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/v1/cities')) return http.Response('[]', 200);
        if (path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(
            200,
            backendTokenResponse('access-new', 'refresh-new'),
          );
        }
        if (path.endsWith('/v1/me')) {
          if (request.headers['Authorization'] == 'Bearer access-old') {
            oldMeStarted.complete();
            return oldMeResponse.future;
          }
          return jsonResponse(200, {
            'id': 'partner-b',
            'fullName': 'Partner B',
            'status': 'active',
            'kycStatus': 'verified',
          });
        }
        if (path.endsWith('/v1/me/settings')) {
          return jsonResponse(200, {'language': 'hi'});
        }
        if (path.endsWith('/v1/notifications')) {
          return jsonResponse(200, {'unreadCount': 0});
        }
        return jsonResponse(200, {});
      }),
    );

    final boot = state.boot();
    await oldMeStarted.future;
    await state.loginWithFirebaseIdToken('firebase-id-token');
    oldMeResponse.complete(
      jsonResponse(200, {
        'id': 'partner-a',
        'fullName': 'Partner A',
        'status': 'active',
        'kycStatus': 'verified',
      }),
    );
    await boot;

    expect(state.partnerId, 'partner-b');
    expect(state.name, 'Partner B');
    expect(state.api.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
  });

  test(
    'earnings distinguish unavailable, confirmed zero, and cached failure',
    () async {
      var fail = true;
      final state = await buildState(
        MemoryVault(),
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/earnings/summary')) {
            if (fail) throw http.ClientException('offline');
            return jsonResponse(200, {
              'netPaise': 0,
              'deliveries': 0,
              'availableBalancePaise': 0,
            });
          }
          return jsonResponse(200, {});
        }),
      );
      state.partner = {'id': 'partner-1', 'fullName': 'Partner'};

      expect(state.hasEarningsFor('today'), isFalse);
      expect(state.availableBalancePaiseOrNull, isNull);
      expect(state.isEarningsUnavailableFor('today'), isFalse);

      await state.refreshEarnings(range: 'today');
      expect(state.isEarningsUnavailableFor('today'), isTrue);
      expect(state.isEarningsCachedFor('today'), isFalse);
      expect(state.availableBalancePaiseOrNull, isNull);

      fail = false;
      await state.refreshEarnings(range: 'today');
      expect(state.hasEarningsFor('today'), isTrue);
      expect(state.isEarningsUnavailableFor('today'), isFalse);
      expect(state.isEarningsCachedFor('today'), isFalse);
      expect(state.availableBalancePaiseOrNull, 0);
      expect(state.todayEarningsPaise, 0);
      expect(state.todayDeliveries, 0);

      fail = true;
      await state.refreshEarnings(range: 'today');
      expect(state.hasEarningsFor('today'), isTrue);
      expect(state.isEarningsUnavailableFor('today'), isFalse);
      expect(state.isEarningsCachedFor('today'), isTrue);
      expect(state.availableBalancePaiseOrNull, 0);
    },
  );

  test(
    'online status uses the newest confirmed selection when responses race',
    () async {
      final responses = <Completer<http.Response>>[];
      final state = await buildState(
        MemoryVault(),
        MockClient((request) async {
          if (request.method == 'PUT' &&
              request.url.path.endsWith('/v1/me/online')) {
            final c = Completer<http.Response>();
            responses.add(c);
            return c.future;
          }
          return jsonResponse(200, {});
        }),
      );
      state.partner = {
        'id': 'partner-1',
        'fullName': 'Partner',
        'isOnline': false,
      };

      final first = state.toggleOnline(true);
      await Future<void>.delayed(Duration.zero);
      expect(state.onlinePending, isTrue);
      final second = state.toggleOnline(false);
      await Future<void>.delayed(Duration.zero);
      expect(responses.length, 2);

      responses[1].complete(jsonResponse(200, {'online': false}));
      expect(await second, isFalse);
      expect(state.online, isFalse);

      responses[0].complete(jsonResponse(200, {'online': true}));
      expect(await first, isTrue);
      expect(
        state.online,
        isFalse,
        reason: 'an older response must not overwrite the latest selection',
      );
      expect(state.onlinePending, isFalse);
    },
  );

  test('online response from a previous session cannot change the new account', () async {
    final response = Completer<http.Response>();
    final state = await buildState(
      MemoryVault(),
      MockClient((request) async {
        if (request.method == 'PUT' &&
            request.url.path.endsWith('/v1/me/online')) {
          return response.future;
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/v1/auth/logout')) {
          return jsonResponse(200, {'ok': true});
        }
        return jsonResponse(200, {});
      }),
    );
    await state.api.setTokens(tokenResponse('access-old', 'refresh-old'));
    state.partner = {
      'id': 'partner-a',
      'fullName': 'Partner A',
      'isOnline': false,
    };
    final pending = state.toggleOnline(true);
    await Future<void>.delayed(Duration.zero);

    await state.logout();
    await state.api.setTokens(tokenResponse('access-new', 'refresh-new'));
    state.partner = {
      'id': 'partner-b',
      'fullName': 'Partner B',
      'isOnline': false,
    };
    response.complete(jsonResponse(200, {'online': true}));
    try {
      await pending;
    } on ApiException catch (e) {
      expect(e.code, 'SESSION_CHANGED');
    }

    expect(state.partnerId, 'partner-b');
    expect(state.online, isFalse);
    expect(state.onlinePending, isFalse);
  });

  test('network loss after login keeps issued tokens for safe retry', () async {
    final vault = MemoryVault();
    final state = await buildState(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/login/firebase')) {
          return jsonResponse(
            200,
            backendTokenResponse('access-new', 'refresh-new'),
          );
        }
        if (request.url.path.endsWith('/v1/me')) {
          throw http.ClientException('offline');
        }
        return jsonResponse(200, {});
      }),
    );

    await expectLater(
      state.loginWithFirebaseIdToken('firebase-id-token'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NETWORK')),
    );

    expect(state.offline, isTrue);
    expect(state.partner, isNull);
    expect(state.api.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
  });
}
