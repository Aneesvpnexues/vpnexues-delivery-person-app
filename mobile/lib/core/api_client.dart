import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'token_vault.dart';

class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details]);

  final int status;
  final String code;
  final String message;
  final dynamic details;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(
    SharedPreferences prefs, {
    TokenVault? vault,
    http.Client? httpClient,
  }) : _vault = vault ?? SecureTokenVault(FlutterSecureKeyValueStore(), prefs),
       _http = httpClient ?? http.Client();

  /// Point the app at another host with `--dart-define=API_BASE_URL=http://192.168.1.7:8080`.
  /// Android (physical device / release) defaults to the hosted API so a plain
  /// `flutter run` on a real phone works. For the Android emulator against a
  /// local backend pass `--dart-define=API_BASE_URL=http://10.0.2.2:8080`.
  /// Web/desktop default to `localhost`.
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  // Render free instances spin down and can take ~50s to wake; allow enough
  // time for the first (cold) request instead of failing as a timeout.
  static const Duration _defaultTimeout = Duration(seconds: 60);
  static const Duration _authTimeout = Duration(seconds: 60);

  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) {
      return _baseUrlOverride;
    }
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'https://vpnexues-partner-api.onrender.com';
    }
    return 'http://localhost:8080';
  }

  static String? validateApiBaseUrl(String value, {required bool isRelease}) {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      return 'The API server address is invalid.';
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      return 'The API server must use HTTPS.';
    }
    if (isRelease && uri.scheme != 'https') {
      return 'This release requires a secure HTTPS API address.';
    }
    if (uri.userInfo.isNotEmpty) {
      return 'Credentials must not be embedded in the API address.';
    }
    return null;
  }

  final TokenVault _vault;
  final http.Client _http;

  String? accessToken;
  String? refreshToken;
  DateTime? expiresAt;
  String? sessionId;
  String? partnerId;
  void Function()? onSessionExpired;

  Future<bool>? _refreshing;
  Future<void>? _expiring;
  Future<void> _storageQueue = Future<void>.value();
  int _sessionEpoch = 0;
  int _tokenVersion = 0;

  /// Refresh tokens are the source of truth for a restorable session.
  bool get hasSession => accessToken != null || refreshToken != null;
  int get sessionGeneration => _sessionEpoch;

  /// True shortly before the access token expires; the refresh is single-flight.
  bool get needsRefresh {
    final expiry = expiresAt;
    if (expiry == null) return false;
    final soon = DateTime.now().toUtc().add(const Duration(seconds: 30));
    return !soon.isBefore(expiry);
  }

  /// Load tokens from platform-backed secure storage and run one-time migration.
  Future<void> restore() async {
    await _vault.initialize();
    final pair = await _vault.read();
    accessToken = pair?.accessToken;
    refreshToken = pair?.refreshToken;
    expiresAt = pair?.expiresAt;
    sessionId = pair?.sessionId;
    partnerId = pair?.partnerId;
  }

  Future<int> setTokens(Map<String, dynamic> tokens) async {
    // Login/OTP verification always issues a new refresh token. Requiring it
    // prevents a new login from silently reusing a stale refresh token.
    final pair = _tokenPairFromResponse(tokens, partnerId: null);
    if (pair == null) {
      throw ApiException(
        401,
        'UNAUTHENTICATED',
        'Invalid authentication response',
      );
    }
    final epoch = ++_sessionEpoch;
    _tokenVersion++;
    accessToken = null;
    refreshToken = null;
    expiresAt = null;
    sessionId = null;
    partnerId = null;
    try {
      await _serializeStorage(() async {
        await _vault.clear();
        await _vault.write(pair);
      });
    } catch (_) {
      ++_sessionEpoch;
      ++_tokenVersion;
      try {
        await _serializeStorage(() async {
          await _vault.enqueuePendingRevocation(pair.refreshToken);
          await _vault.clear();
        });
      } catch (_) {
        // The immediate server revocation below is the fallback if secure
        // storage cannot retain a retry token.
      }
      try {
        await _send(
          'POST',
          '/v1/auth/logout',
          body: {'refreshToken': pair.refreshToken},
          auth: false,
          retry: false,
          timeout: _authTimeout,
        );
        await removePendingLogout(pair.refreshToken);
      } catch (_) {
        // Leave the one-shot revocation queued when storage allowed it.
      }
      throw ApiException(
        0,
        'SECURE_STORAGE_FAILED',
        'Secure session storage failed. Sign in again.',
      );
    }
    if (epoch != _sessionEpoch) {
      throw _sessionChanged();
    }
    accessToken = pair.accessToken;
    refreshToken = pair.refreshToken;
    expiresAt = pair.expiresAt;
    sessionId = pair.sessionId;
    partnerId = null;
    return epoch;
  }

  /// Clear active credentials. Offline logout keeps only a one-shot revocation
  /// token in secure storage so the server session can be revoked on reconnect.
  Future<void> clear({bool retainForRevocation = false}) async {
    final token = refreshToken;
    _sessionEpoch++;
    _tokenVersion++;
    accessToken = null;
    refreshToken = null;
    expiresAt = null;
    sessionId = null;
    partnerId = null;
    await _serializeStorage(() async {
      if (retainForRevocation && token != null && token.isNotEmpty) {
        await _vault.enqueuePendingRevocation(token);
      }
      await _vault.clear();
    });
  }

  Future<void> removePendingLogout(String token) =>
      _serializeStorage(() => _vault.removePendingRevocation(token));

  Future<void> clearIfSessionGeneration(int epoch) async {
    if (epoch == _sessionEpoch) await clear();
  }

  Future<T> _serializeStorage<T>(Future<T> Function() action) {
    final result = _storageQueue.then((_) => action());
    _storageQueue = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  ApiException _sessionChanged() => ApiException(
    401,
    'SESSION_CHANGED',
    'Your sign-in state changed. Retry the request.',
  );

  /// Called on boot and on app resume. Never deletes credentials on failure.
  Future<void> expireSession() {
    return _expiring ??= _doExpire().whenComplete(() => _expiring = null);
  }

  Future<void> _doExpire() async {
    try {
      await clear();
    } finally {
      onSessionExpired?.call();
    }
  }

  /// Proactively renew a token that is about to expire.
  Future<void> ensureFreshToken() async {
    if (!needsRefresh || refreshToken == null) return;
    await _ensureRefreshed(refreshToken!, _sessionEpoch, _tokenVersion);
  }

  /// Flush a logout that could not reach the server earlier.
  Future<void> flushPendingLogout() async {
    final tokens = await _vault.readPendingRevocations();
    for (final token in tokens) {
      try {
        await _send(
          'POST',
          '/v1/auth/logout',
          body: {'refreshToken': token},
          auth: false,
          retry: false,
          timeout: _authTimeout,
        );
      } on ApiException catch (e) {
        if (e.status == 0 || e.status >= 500) return;
        if (e.status != 401 && e.status != 404) rethrow;
      }
      await _serializeStorage(() => _vault.removePendingRevocation(token));
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) => _send('GET', path, query: query, auth: auth);

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool auth = true,
    Duration timeout = _defaultTimeout,
  }) => _send(
    'POST',
    path,
    body: body,
    headers: headers,
    auth: auth,
    timeout: timeout,
  );

  Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    Map<String, String>? headers,
    bool retry = true,
    bool auth = true,
    Duration timeout = _defaultTimeout,
  }) async {
    final configError = validateApiBaseUrl(baseUrl, isRelease: kReleaseMode);
    if (configError != null) {
      throw ApiException(0, 'API_CONFIGURATION', configError);
    }
    final requestEpoch = _sessionEpoch;
    final requestTokenVersion = _tokenVersion;
    final base = Uri.parse('$baseUrl$path');
    final uri = query == null
        ? base
        : base.replace(queryParameters: {...base.queryParameters, ...query});
    final h = <String, String>{'Accept': 'application/json', ...?headers};
    if (body != null) h['Content-Type'] = 'application/json';
    if (auth && accessToken != null) h['Authorization'] = 'Bearer $accessToken';

    late http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(h);
      if (body != null) req.body = jsonEncode(body);
      res = await (() async {
        final streamed = await _http.send(req);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
    } catch (_) {
      throw ApiException(
        0,
        'NETWORK',
        'Cannot reach the server. Check your connection and API address.',
      );
    }

    if (auth && requestEpoch != _sessionEpoch) throw _sessionChanged();

    if (res.statusCode == 401 &&
        retry &&
        auth &&
        refreshToken != null &&
        !path.contains('/auth/refresh')) {
      if (requestEpoch != _sessionEpoch) {
        return _decode(res);
      }
      final usedToken = refreshToken!;
      final refreshed = await _ensureRefreshed(
        usedToken,
        requestEpoch,
        requestTokenVersion,
      );
      if (refreshed) {
        return _send(
          method,
          path,
          body: body,
          query: query,
          headers: headers,
          retry: false,
          auth: auth,
          timeout: timeout,
        );
      }
    }
    return _decode(res);
  }

  /// All refresh paths funnel through here so no two requests rotate the same
  /// refresh token. Callers that arrive after a rotation simply reuse the new
  /// access token instead of replaying the old refresh token.
  Future<bool> _ensureRefreshed(
    String usedToken,
    int sessionEpoch,
    int tokenVersion,
  ) async {
    if (sessionEpoch != _sessionEpoch) throw _sessionChanged();
    if (tokenVersion != _tokenVersion) return true;
    if (usedToken != refreshToken) throw _sessionChanged();

    final pending = _refreshing ??= _performRefresh(
      usedToken,
      sessionEpoch,
    ).whenComplete(() => _refreshing = null);
    final ok = await pending;
    if (sessionEpoch != _sessionEpoch) throw _sessionChanged();
    if (!ok) {
      await clearIfSessionGeneration(sessionEpoch);
      onSessionExpired?.call();
      throw ApiException(
        401,
        'UNAUTHENTICATED',
        'Your session has expired. Sign in again.',
      );
    }
    return true;
  }

  Future<bool> _performRefresh(String usedToken, int sessionEpoch) async {
    try {
      final configError = validateApiBaseUrl(baseUrl, isRelease: kReleaseMode);
      if (configError != null) {
        throw ApiException(0, 'API_CONFIGURATION', configError);
      }
      final res = await _http
          .post(
            Uri.parse('$baseUrl/v1/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': usedToken}),
          )
          .timeout(_authTimeout);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final response = _decode(res);
        final pair = _tokenPairFromResponse(response, partnerId: partnerId);
        if (pair == null) return false;
        if (sessionEpoch != _sessionEpoch || usedToken != refreshToken) {
          await _revokeRefreshToken(pair.refreshToken);
          return false;
        }
        try {
          await _serializeStorage(() async {
            if (sessionEpoch != _sessionEpoch) return;
            await _vault.write(pair);
          });
        } catch (_) {
          await _revokeRefreshToken(pair.refreshToken);
          await clearIfSessionGeneration(sessionEpoch);
          onSessionExpired?.call();
          throw ApiException(
            0,
            'SECURE_STORAGE_FAILED',
            'Secure session storage failed. Sign in again.',
          );
        }
        if (sessionEpoch != _sessionEpoch || usedToken != refreshToken) {
          await _revokeRefreshToken(pair.refreshToken);
          return false;
        }
        accessToken = pair.accessToken;
        refreshToken = pair.refreshToken;
        expiresAt = pair.expiresAt;
        sessionId = pair.sessionId;
        partnerId = pair.partnerId;
        _tokenVersion++;
        return true;
      }
      if (res.statusCode >= 500) {
        throw ApiException(
          res.statusCode,
          'SERVER',
          'Server error while renewing the session.',
        );
      }
      return false;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        0,
        'NETWORK',
        'Cannot reach the server. Check your connection and API address.',
      );
    }
  }

  TokenPair? _tokenPairFromResponse(dynamic decoded, {String? partnerId}) {
    if (decoded is! Map) return null;
    final access = decoded['accessToken'] as String?;
    final rotated = decoded['refreshToken'] as String?;
    if (access == null || access.isEmpty) {
      return null;
    }
    if (rotated == null || rotated.isEmpty) {
      return null;
    }
    final expiresAt = _parseExpiry(decoded['expiresIn']);
    if (expiresAt == null) return null;
    return TokenPair(
      accessToken: access,
      refreshToken: rotated,
      expiresAt: expiresAt,
      sessionId: decoded['sessionId'] is String
          ? decoded['sessionId'] as String
          : null,
      partnerId: partnerId,
    );
  }

  Future<void> _revokeRefreshToken(String token) async {
    try {
      await _send(
        'POST',
        '/v1/auth/logout',
        body: {'refreshToken': token},
        auth: false,
        retry: false,
        timeout: _authTimeout,
      );
    } catch (_) {
      await _serializeStorage(() => _vault.enqueuePendingRevocation(token));
    }
  }

  Future<void> saveValidatedPartnerProfile(Map<String, dynamic> profile) async {
    final id = profile['id']?.toString();
    final fullName = profile['fullName']?.toString();
    if (id == null || id.isEmpty || fullName == null || fullName.isEmpty) {
      throw ApiException(
        502,
        'INVALID_PROFILE',
        'The server returned an invalid partner profile',
      );
    }
    if (partnerId != null && partnerId != id) {
      throw ApiException(
        401,
        'SESSION_IDENTITY_MISMATCH',
        'Sign in again to continue.',
      );
    }
    final epoch = _sessionEpoch;
    final pair = TokenPair(
      accessToken: accessToken ?? '',
      refreshToken: refreshToken ?? '',
      expiresAt: expiresAt,
      sessionId: sessionId,
      partnerId: id,
    );
    if (pair.accessToken.isEmpty || pair.refreshToken.isEmpty) {
      throw _sessionChanged();
    }
    await _serializeStorage(() async {
      if (epoch != _sessionEpoch) return;
      await _vault.write(pair);
      await _vault.writeCachedProfile(
        CachedPartnerProfile(
          partnerId: id,
          fullName: fullName,
          partnerCode: profile['partnerCode']?.toString(),
        ),
      );
    });
    if (epoch != _sessionEpoch) throw _sessionChanged();
    partnerId = id;
  }

  Future<CachedPartnerProfile?> readCachedPartnerProfile() async {
    final profile = await _vault.readCachedProfile();
    if (!hasSession || partnerId == null || profile?.partnerId != partnerId) {
      if (profile != null) {
        await _serializeStorage(() => _vault.clearCachedProfile());
      }
      return null;
    }
    return profile;
  }

  static DateTime? _parseExpiry(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    final match = RegExp(r'^(\d+)\s*([smhd])$').firstMatch(text.toLowerCase());
    Duration? duration;
    if (match != null) {
      final amount = int.tryParse(match.group(1)!) ?? 0;
      duration = switch (match.group(2)) {
        's' => Duration(seconds: amount),
        'm' => Duration(minutes: amount),
        'h' => Duration(hours: amount),
        'd' => Duration(days: amount),
        _ => null,
      };
    } else {
      duration = Duration(seconds: int.tryParse(text) ?? 0);
    }
    if (duration == null || duration.inSeconds <= 0) {
      return null;
    }
    return DateTime.now().toUtc().add(duration);
  }

  String _errorCode(http.Response res) {
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map && decoded['error'] is Map) {
        return '${decoded['error']['code'] ?? 'ERROR'}';
      }
    } catch (_) {}
    return 'HTTP_${res.statusCode}';
  }

  dynamic _decode(http.Response res) {
    dynamic data;
    if (res.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        data = utf8.decode(res.bodyBytes, allowMalformed: true);
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    if (data is Map && data['error'] is Map) {
      final e = data['error'] as Map;
      throw ApiException(
        res.statusCode,
        '${e['code'] ?? 'ERROR'}',
        '${e['message'] ?? 'Something went wrong'}',
        e['details'],
      );
    }
    throw ApiException(
      res.statusCode,
      _errorCode(res),
      'Request failed (${res.statusCode}). Please try again.',
    );
  }

  static Uri resolveUploadUri(String rawUrl, {String? apiBaseUrl}) {
    final uri = Uri.parse(rawUrl);
    final base = Uri.parse(apiBaseUrl ?? baseUrl);
    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
    if (!localHosts.contains(uri.host.toLowerCase())) {
      return uri;
    }
    if (uri.host.toLowerCase() == base.host.toLowerCase()) {
      return uri;
    }
    return uri.replace(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
    );
  }

  static String? validateUploadUrl(Uri uri, {required bool isRelease}) {
    if (isRelease && uri.scheme != 'https') {
      return 'File uploads require a secure HTTPS address in release builds.';
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      return 'The file upload address is invalid.';
    }
    return null;
  }

  Future<void> upload(String url, Uint8List bytes, String contentType) async {
    final configError = validateApiBaseUrl(baseUrl, isRelease: kReleaseMode);
    if (configError != null) {
      throw ApiException(0, 'API_CONFIGURATION', configError);
    }
    final uploadUri = resolveUploadUri(url);
    final uploadError = validateUploadUrl(uploadUri, isRelease: kReleaseMode);
    if (uploadError != null) {
      throw ApiException(0, 'API_CONFIGURATION', uploadError);
    }
    late http.Response res;
    try {
      res = await _http
          .put(
            uploadUri,
            headers: {
              if (accessToken != null) 'Authorization': 'Bearer $accessToken',
              'Content-Type': contentType,
            },
            body: bytes,
          )
          .timeout(_defaultTimeout);
    } catch (_) {
      throw ApiException(0, 'NETWORK', 'Upload failed. Check your connection.');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        res.statusCode,
        'UPLOAD_FAILED',
        'Could not upload the file. Please try again.',
      );
    }
  }
}
