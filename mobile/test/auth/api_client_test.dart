import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/api_client.dart';

import 'fakes.dart';

Future<ApiClient> buildClient(MemoryVault vault, http.Client httpClient) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ApiClient(prefs, vault: vault, httpClient: httpClient);
}

void main() {
  test('concurrent 401s rotate the refresh token only once', () async {
    var refreshCalls = 0;
    var refreshed = false;
    final authHeaders = <String?>[];
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          refreshed = true;
          return jsonResponse(200, tokenResponse('access-new', 'refresh-new'));
        }
        if (request.url.path.endsWith('/v1/me')) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          authHeaders.add(request.headers['Authorization']);
          if (!refreshed) {
            return jsonResponse(401, {
              'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
            });
          }
          return jsonResponse(200, {'fullName': 'Partner'});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected'},
        });
      }),
    );

    await client.setTokens(tokenResponse('access-old', 'refresh-old'));
    final results = await Future.wait([
      client.get('/v1/me'),
      client.get('/v1/me'),
    ]);

    expect(results.length, 2);
    expect(refreshCalls, 1, reason: 'refresh must be single-flight');
    expect(authHeaders.where((h) => h == 'Bearer access-new').length, 2);
    expect(client.accessToken, 'access-new');
    expect(client.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
  });

  test(
    'network failure keeps credentials and does not expire the session',
    () async {
      var expiries = 0;
      final vault = MemoryVault();
      final client = await buildClient(
        vault,
        MockClient((request) async => throw http.ClientException('offline')),
      );
      client.onSessionExpired = () => expiries++;

      await client.setTokens(tokenResponse('access-old', 'refresh-old'));

      await expectLater(
        client.get('/v1/me'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NETWORK')),
      );
      expect(client.refreshToken, 'refresh-old');
      expect(vault.pair?.refreshToken, 'refresh-old');
      expect(expiries, 0);
    },
  );

  test('refresh network failure keeps credentials', () async {
    var expiries = 0;
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          throw http.ClientException('offline');
        }
        return jsonResponse(401, {
          'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
        });
      }),
    );
    client.onSessionExpired = () => expiries++;

    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    await expectLater(
      client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NETWORK')),
    );
    expect(client.refreshToken, 'refresh-old');
    expect(expiries, 0);
  });

  test('resolveUploadUri rewrites local presigned hosts to API base host', () {
    final rewritten = ApiClient.resolveUploadUri(
      'http://localhost:8080/v1/documents/upload?key=partners%2Fp1%2Fdocuments%2Fvehicle_rc%2Fsingle.jpg',
      apiBaseUrl: 'http://192.168.1.7:8080',
    );
    expect(
      rewritten.toString(),
      'http://192.168.1.7:8080/v1/documents/upload?key=partners%2Fp1%2Fdocuments%2Fvehicle_rc%2Fsingle.jpg',
    );

    final emulator = ApiClient.resolveUploadUri(
      'http://10.0.2.2:8080/v1/documents/upload?key=k',
      apiBaseUrl: 'http://192.168.1.7:8080',
    );
    expect(emulator.host, '192.168.1.7');

    final remote = ApiClient.resolveUploadUri(
      'https://storage.example.com/upload?sig=1',
      apiBaseUrl: 'http://192.168.1.7:8080',
    );
    expect(remote.toString(), 'https://storage.example.com/upload?sig=1');
  });

  test('refresh 5xx keeps credentials for a later attempt', () async {
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          return jsonResponse(500, {
            'error': {'code': 'SERVER', 'message': 'Temporary failure'},
          });
        }
        return jsonResponse(401, {
          'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
        });
      }),
    );

    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    await expectLater(
      client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 500)),
    );
    expect(client.refreshToken, 'refresh-old');
    expect(vault.pair?.refreshToken, 'refresh-old');
  });

  test('definitive 401 clears credentials once', () async {
    var expiries = 0;
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/me')) {
          return jsonResponse(401, {
            'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
          });
        }
        return jsonResponse(401, {
          'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
        });
      }),
    );
    client.onSessionExpired = () => expiries++;

    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    await expectLater(
      client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(client.accessToken, isNull);
    expect(client.refreshToken, isNull);
    expect(vault.pair, isNull);
    expect(expiries, 1);
  });

  test('refresh response without a rotated token is rejected', () async {
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          return jsonResponse(200, {
            'accessToken': 'access-new',
            'tokenType': 'Bearer',
            'expiresIn': 300,
          });
        }
        return jsonResponse(401, {
          'error': {'code': 'UNAUTHENTICATED', 'message': 'Sign in again'},
        });
      }),
    );

    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    await expectLater(
      client.get('/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(client.refreshToken, isNull);
    expect(vault.pair, isNull);
  });

  test(
    'login response without a refresh token cannot reuse a stale one',
    () async {
      final vault = MemoryVault();
      final client = await buildClient(
        vault,
        MockClient((request) async {
          return jsonResponse(200, {'ok': true});
        }),
      );

      await expectLater(
        client.setTokens({
          'accessToken': 'access-new',
          'tokenType': 'Bearer',
          'expiresIn': 300,
        }),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(client.accessToken, isNull);
      expect(client.refreshToken, isNull);
      expect(vault.pair, isNull);
    },
  );

  test(
    'secure storage failure revokes the newly issued backend session',
    () async {
      var revoked = false;
      final vault = MemoryVault()..failWrites = true;
      final client = await buildClient(
        vault,
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/auth/logout')) {
            revoked = request.body.contains('refresh-new');
            return jsonResponse(200, {'ok': true});
          }
          return jsonResponse(404, {});
        }),
      );

      await expectLater(
        client.setTokens(tokenResponse('access-new', 'refresh-new')),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'SECURE_STORAGE_FAILED',
          ),
        ),
      );

      expect(revoked, isTrue);
      expect(client.hasSession, isFalse);
      expect(vault.pair, isNull);
      expect(vault.pendingRevocation, isNull);
    },
  );

  test('pending logout is flushed once connectivity returns', () async {
    final seen = <String>[];
    final vault = MemoryVault(pendingRevocation: 'refresh-old');
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/logout')) {
          seen.add(request.body);
          return jsonResponse(200, {'ok': true});
        }
        return jsonResponse(500, {
          'error': {'code': 'ERROR', 'message': 'Unexpected'},
        });
      }),
    );

    await client.flushPendingLogout();

    expect(seen.length, 1);
    expect(seen.single, contains('refresh-old'));
    expect(vault.pendingRevocation, isNull);
  });

  test('pending logout stays queued when the server is unreachable', () async {
    final vault = MemoryVault(pendingRevocation: 'refresh-old');
    final client = await buildClient(
      vault,
      MockClient((request) async => throw http.ClientException('offline')),
    );

    await client.flushPendingLogout();

    expect(vault.pendingRevocation, 'refresh-old');
  });

  test('flushing an old offline logout leaves a newly authenticated session intact', () async {
    String? revokedToken;
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/auth/logout')) {
          revokedToken = request.body;
          return jsonResponse(200, {'ok': true});
        }
        return jsonResponse(200, {});
      }),
    );
    await client.setTokens(tokenResponse('access-old', 'refresh-old'));
    await client.clear(retainForRevocation: true);
    await client.setTokens(tokenResponse('access-new', 'refresh-new'));

    await client.flushPendingLogout();

    expect(revokedToken, contains('refresh-old'));
    expect(client.accessToken, 'access-new');
    expect(client.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
    expect(vault.pendingRevocation, isNull);
  });

  test('logout invalidates a delayed refresh response', () async {
    final refreshStarted = Completer<void>();
    final refreshResponse = Completer<http.Response>();
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        if (request.url.path.endsWith('/v1/me')) {
          return jsonResponse(401, {
            'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
          });
        }
        if (request.url.path.endsWith('/v1/auth/refresh')) {
          refreshStarted.complete();
          return refreshResponse.future;
        }
        if (request.url.path.endsWith('/v1/auth/logout')) {
          return jsonResponse(200, {'ok': true});
        }
        return jsonResponse(404, {});
      }),
    );
    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    final request = client.get('/v1/me');
    await refreshStarted.future;
    await client.clear(retainForRevocation: true);
    refreshResponse.complete(
      jsonResponse(200, tokenResponse('late-access', 'late-refresh')),
    );

    await expectLater(request, throwsA(isA<ApiException>()));
    expect(client.accessToken, isNull);
    expect(client.refreshToken, isNull);
    expect(vault.pair, isNull);
    expect(vault.pendingRevocations, ['refresh-old']);
  });

  test(
    'a delayed old refresh cannot overwrite an immediate new login',
    () async {
      final refreshStarted = Completer<void>();
      final refreshResponse = Completer<http.Response>();
      final vault = MemoryVault();
      final client = await buildClient(
        vault,
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/me')) {
            return jsonResponse(401, {
              'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
            });
          }
          if (request.url.path.endsWith('/v1/auth/refresh')) {
            refreshStarted.complete();
            return refreshResponse.future;
          }
          if (request.url.path.endsWith('/v1/auth/logout')) {
            return jsonResponse(200, {'ok': true});
          }
          return jsonResponse(404, {});
        }),
      );
      await client.setTokens(tokenResponse('access-old', 'refresh-old'));

      final request = client.get('/v1/me');
      await refreshStarted.future;
      await client.clear(retainForRevocation: true);
      await client.setTokens(tokenResponse('access-new', 'refresh-new'));
      refreshResponse.complete(
        jsonResponse(200, tokenResponse('late-access', 'late-refresh')),
      );

      await expectLater(request, throwsA(isA<ApiException>()));
      expect(client.accessToken, 'access-new');
      expect(client.refreshToken, 'refresh-new');
      expect(vault.pair?.accessToken, 'access-new');
      expect(vault.pair?.refreshToken, 'refresh-new');
      expect(vault.pendingRevocations, ['refresh-old']);
    },
  );

  test('obsolete in-flight request is not retried with a newer session token', () async {
    final oldStarted = Completer<void>();
    final oldResponse = Completer<http.Response>();
    final seenPaths = <String>[];
    final seenAuth = <String?>[];
    final vault = MemoryVault();
    final client = await buildClient(
      vault,
      MockClient((request) async {
        seenPaths.add('${request.method} ${request.url.path}');
        seenAuth.add(request.headers['Authorization']);
        if (request.url.path.endsWith('/v1/me')) {
          if (request.headers['Authorization'] == 'Bearer access-old') {
            oldStarted.complete();
            return oldResponse.future;
          }
          return jsonResponse(200, {'id': 'partner-new'});
        }
        if (request.url.path.endsWith('/v1/auth/logout')) {
          return jsonResponse(200, {'ok': true});
        }
        return jsonResponse(404, {});
      }),
    );
    await client.setTokens(tokenResponse('access-old', 'refresh-old'));

    final stale = client.get('/v1/me');
    await oldStarted.future;
    await client.clear(retainForRevocation: true);
    await client.setTokens(tokenResponse('access-new', 'refresh-new'));
    oldResponse.complete(
      jsonResponse(401, {
        'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
      }),
    );

    await expectLater(stale, throwsA(isA<ApiException>()));
    expect(client.accessToken, 'access-new');
    expect(client.refreshToken, 'refresh-new');
    expect(vault.pair?.refreshToken, 'refresh-new');
    expect(seenPaths.where((p) => p.contains('/v1/auth/refresh')), isEmpty);
    expect(
      seenAuth.where((h) => h == 'Bearer access-new'),
      isEmpty,
      reason: 'the stale request must never be replayed with the new token',
    );
  });

  test(
    'late rotation from an obsolete session is revoked without touching the newer session',
    () async {
      final refreshStarted = Completer<void>();
      final refreshResponse = Completer<http.Response>();
      final revokedBodies = <String>[];
      var refreshCalls = 0;
      final vault = MemoryVault();
      final client = await buildClient(
        vault,
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/me')) {
            return jsonResponse(401, {
              'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
            });
          }
          if (request.url.path.endsWith('/v1/auth/refresh')) {
            refreshCalls++;
            refreshStarted.complete();
            return refreshResponse.future;
          }
          if (request.url.path.endsWith('/v1/auth/logout')) {
            revokedBodies.add(request.body);
            return jsonResponse(200, {'ok': true});
          }
          return jsonResponse(404, {});
        }),
      );
      await client.setTokens(tokenResponse('access-old', 'refresh-old'));

      final request = client.get('/v1/me');
      await refreshStarted.future;
      await client.clear(retainForRevocation: true);
      await client.setTokens(tokenResponse('access-new', 'refresh-new'));
      refreshResponse.complete(
        jsonResponse(200, tokenResponse('late-access', 'late-refresh')),
      );

      await expectLater(
        request,
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'SESSION_CHANGED'),
        ),
      );
      expect(refreshCalls, 1);
      expect(
        revokedBodies.any((b) => b.contains('late-refresh')),
        isTrue,
        reason: 'the obsolete rotation token must be revoked on the server',
      );
      expect(revokedBodies.any((b) => b.contains('refresh-new')), isFalse);
      expect(client.accessToken, 'access-new');
      expect(client.refreshToken, 'refresh-new');
      expect(vault.pair?.accessToken, 'access-new');
      expect(vault.pair?.refreshToken, 'refresh-new');
    },
  );

  test(
    'obsolete refresh failure leaves the newer session and expiry callback untouched',
    () async {
      final refreshStarted = Completer<void>();
      final refreshResponse = Completer<http.Response>();
      var expiries = 0;
      final vault = MemoryVault();
      final client = await buildClient(
        vault,
        MockClient((request) async {
          if (request.url.path.endsWith('/v1/me')) {
            return jsonResponse(401, {
              'error': {'code': 'UNAUTHENTICATED', 'message': 'Expired'},
            });
          }
          if (request.url.path.endsWith('/v1/auth/refresh')) {
            refreshStarted.complete();
            return refreshResponse.future;
          }
          if (request.url.path.endsWith('/v1/auth/logout')) {
            return jsonResponse(200, {'ok': true});
          }
          return jsonResponse(404, {});
        }),
      );
      client.onSessionExpired = () => expiries++;
      await client.setTokens(tokenResponse('access-old', 'refresh-old'));

      final request = client.get('/v1/me');
      await refreshStarted.future;
      await client.clear(retainForRevocation: true);
      await client.setTokens(tokenResponse('access-new', 'refresh-new'));
      refreshResponse.complete(
        jsonResponse(401, {
          'error': {'code': 'INVALID_SESSION', 'message': 'Revoked'},
        }),
      );

      await expectLater(request, throwsA(isA<ApiException>()));
      expect(expiries, 0);
      expect(client.accessToken, 'access-new');
      expect(client.refreshToken, 'refresh-new');
      expect(vault.pair?.refreshToken, 'refresh-new');
      expect(vault.pendingRevocations, ['refresh-old']);
    },
  );

  test(
    'release API configuration rejects HTTP but debug local HTTP is allowed',
    () {
      expect(
        ApiClient.validateApiBaseUrl('http://127.0.0.1:8080', isRelease: true),
        isNotNull,
      );
      expect(
        ApiClient.validateApiBaseUrl('http://10.0.2.2:8080', isRelease: false),
        isNull,
      );
      expect(
        ApiClient.validateApiBaseUrl(
          'https://api.example.test',
          isRelease: true,
        ),
        isNull,
      );
      expect(
        ApiClient.validateUploadUrl(
          Uri.parse('http://uploads.example.test/object'),
          isRelease: true,
        ),
        isNotNull,
      );
      expect(
        ApiClient.validateUploadUrl(
          Uri.parse('http://127.0.0.1:8080/upload'),
          isRelease: false,
        ),
        isNull,
      );
    },
  );
}
