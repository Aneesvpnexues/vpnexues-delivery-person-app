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
  }) : _prefs = prefs,
       _vault = vault ?? SecureTokenVault(FlutterSecureKeyValueStore(), prefs),
       _http = httpClient ?? http.Client();

  /// Point the app at another host with `--dart-define=API_BASE_URL=http://192.168.1.7:8080/api`.
  /// Central backend (Spring Boot). App paths are `/v1/...`, so base is host + `/api`.
  /// For local backend use --dart-define=API_BASE_URL=http://10.0.2.2:8080/api (Android emulator).
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const String _kApiBaseUrlOverride = 'vpnexues.apiBaseUrlOverride';
  static const String _defaultProdBaseUrl =
      'https://vpnexues-backend-lhju.onrender.com/api';
  // Render free instances spin down and can take ~50s to wake; allow enough
  // time for the first (cold) request instead of failing as a timeout.
  static const Duration _defaultTimeout = Duration(seconds: 60);
  static const Duration _authTimeout = Duration(seconds: 60);

  /// Runtime override stored in SharedPreferences (set from Settings).
  String? _runtimeBaseUrl;

  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) return _baseUrlOverride;
    return _defaultProdBaseUrl;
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

  final SharedPreferences _prefs;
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

  static String _normalizeBaseUrl(String value) {
    var normalized = value.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Effective base URL, runtime override first, then compile-time/default.
  String get effectiveBaseUrl => _normalizeBaseUrl(_runtimeBaseUrl ?? baseUrl);

  /// Reads the runtime API base URL override saved by Settings.
  String? getBaseUrlOverride() => _prefs.getString(_kApiBaseUrlOverride);

  /// Saves (or clears with null) the runtime API base URL override.
  Future<void> setBaseUrlOverride(String? value) async {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      await _prefs.remove(_kApiBaseUrlOverride);
      _runtimeBaseUrl = null;
    } else {
      final normalized = _normalizeBaseUrl(trimmed);
      await _prefs.setString(_kApiBaseUrlOverride, normalized);
      _runtimeBaseUrl = normalized;
    }
  }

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
    final savedBaseUrl = getBaseUrlOverride();
    _runtimeBaseUrl = (savedBaseUrl == null || savedBaseUrl.trim().isEmpty)
        ? null
        : _normalizeBaseUrl(savedBaseUrl);
  }

  // ---- Local storage (no database yet) ----
  /// True once the app has shown its first-launch splash screen.
  static const _kSplashSeen = 'vpnexues.splashSeen';
  static const _kSignupDraft = 'vpnexues.signupDraft';
  static const _kLoginPhone = 'vpnexues.loginPhone';
  static const _kLocalPartner = 'vpnexues.localPartner';
  static const _kLocalSettings = 'vpnexues.localSettings';
  static const _kLocalContacts = 'vpnexues.localContacts';

  /// Development sessions use a local token and do not require the API.
  bool get isLocalSession => accessToken?.startsWith('dev-') ?? false;

  bool get splashSeen => _prefs.getBool(_kSplashSeen) ?? false;
  Future<void> markSplashSeen() => _prefs.setBool(_kSplashSeen, true);

  /// Draft of the signup flow so it survives restarts / app opens.
  Map<String, dynamic>? getSignupDraft() {
    final s = _prefs.getString(_kSignupDraft);
    if (s == null || s.isEmpty) return null;
    try {
      final m = jsonDecode(s);
      return m is Map<String, dynamic> ? m : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSignupDraft(Map<String, dynamic> draft) =>
      _prefs.setString(_kSignupDraft, jsonEncode(draft));

  /// Phone entered at login, kept locally until a session is stored.
  String? getLoginPhone() => _prefs.getString(_kLoginPhone);
  Future<void> saveLoginPhone(String phone) =>
      _prefs.setString(_kLoginPhone, phone);

  /// Reads the locally saved partner profile used when the backend is offline.
  Map<String, dynamic>? getLocalPartner() {
    final raw = _prefs.getString(_kLocalPartner);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        // Older builds cached the backend's snake_case shape; normalise it so
        // an offline session still renders hub/radius/profile fields.
        return Map<String, dynamic>.from(_camelize(decoded) as Map);
      }
    } catch (e) {
      debugPrint('Local partner profile could not be decoded: $e');
    }
    return null;
  }

  /// Saves the partner profile locally for offline development sessions.
  Future<void> saveLocalPartner(Map<String, dynamic> partner) async {
    await _prefs.setString(_kLocalPartner, jsonEncode(partner));
  }

  /// Removes the local profile when the user logs out.
  Future<void> clearLocalPartner() async {
    await _prefs.remove(_kLocalPartner);
  }

  /// Last known Settings-screen preferences, kept on the device so toggles
  /// survive navigation and an app restart even when the API is unreachable.
  Map<String, dynamic> getLocalSettings() {
    final raw = _prefs.getString(_kLocalSettings);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveLocalSettings(Map<String, dynamic> settings) =>
      _prefs.setString(_kLocalSettings, jsonEncode(settings));

  Future<void> clearLocalSettings() => _prefs.remove(_kLocalSettings);

  /// Emergency contacts saved by an offline/test session.
  List<Map<String, dynamic>> getLocalContacts() {
    final raw = _prefs.getString(_kLocalContacts);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLocalContacts(List<Map<String, dynamic>> contacts) =>
      _prefs.setString(_kLocalContacts, jsonEncode(contacts));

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

  /// Called on boot and on app resume after a definitive auth failure.
  /// Only clears the session generation that was current when called: if a
  /// newer sign-in replaced it while this was pending, the newer session is
  /// left untouched and listeners are not told to wipe its state.
  Future<void> expireSession() {
    return _expiring ??= _expireSessionIfGeneration(
      _sessionEpoch,
    ).whenComplete(() => _expiring = null);
  }

  Future<bool> _expireSessionIfGeneration(int epoch) async {
    if (epoch != _sessionEpoch) return false;
    final before = _sessionEpoch;
    await clear();
    // clear() advances the epoch synchronously. Notify listeners only if no
    // newer session was established while secure storage was being cleared.
    if (_sessionEpoch == before + 1) {
      onSessionExpired?.call();
    }
    return true;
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
    final configError = validateApiBaseUrl(
      effectiveBaseUrl,
      isRelease: kReleaseMode,
    );
    if (configError != null) {
      throw ApiException(0, 'API_CONFIGURATION', configError);
    }
    final requestEpoch = _sessionEpoch;
    final requestTokenVersion = _tokenVersion;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('$effectiveBaseUrl$normalizedPath');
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

    // 401 is the standard auth challenge. Some deployments (including the
    // central backend behind /api) return 403 for unauthenticated requests,
    // which would otherwise strand the app on an expired/foreign token.
    // Refresh once; a real 403 (e.g. role/permission) will still be returned
    // after the retried request.
    final isAuthChallenge = res.statusCode == 401 || res.statusCode == 403;
    if (isAuthChallenge &&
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
      // The retry belongs to the session that initiated this request. If the
      // account changed while refreshing, never replay the request with the
      // newer account's access token.
      if (requestEpoch != _sessionEpoch) throw _sessionChanged();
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
    // An obsolete refresh result must leave the current session intact.
    if (sessionEpoch != _sessionEpoch) throw _sessionChanged();
    if (!ok) {
      await _expireSessionIfGeneration(sessionEpoch);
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
      final configError = validateApiBaseUrl(
        effectiveBaseUrl,
        isRelease: kReleaseMode,
      );
      if (configError != null) {
        throw ApiException(0, 'API_CONFIGURATION', configError);
      }
      final res = await _http
          .post(
            Uri.parse('$effectiveBaseUrl/v1/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': usedToken}),
          )
          .timeout(_authTimeout);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final response = _decode(res);
        final pair = _tokenPairFromResponse(response, partnerId: partnerId);
        if (pair == null) return false;
        if (sessionEpoch != _sessionEpoch || usedToken != refreshToken) {
          // Obsolete rotation: revoke only the newly issued pair and signal
          // that the initiating session changed. Never report this as a
          // failed refresh of the current session.
          await _revokeRefreshToken(pair.refreshToken);
          throw _sessionChanged();
        }
        try {
          await _serializeStorage(() async {
            if (sessionEpoch != _sessionEpoch || usedToken != refreshToken) {
              return;
            }
            await _vault.write(pair);
          });
        } catch (_) {
          await _revokeRefreshToken(pair.refreshToken);
          await _expireSessionIfGeneration(sessionEpoch);
          throw ApiException(
            0,
            'SECURE_STORAGE_FAILED',
            'Secure session storage failed. Sign in again.',
          );
        }
        if (sessionEpoch != _sessionEpoch || usedToken != refreshToken) {
          await _revokeRefreshToken(pair.refreshToken);
          throw _sessionChanged();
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
      if (decoded is Map && decoded['error'] is String) {
        final status = decoded['status']?.toString() ?? '${res.statusCode}';
        return 'HTTP_$status';
      }
    } catch (_) {}
    return 'HTTP_${res.statusCode}';
  }

  /// The Fastify backend returns database column names in snake_case
  /// (`delivery_radius_km`, `allowed_radii_km`, ...), while this app reads
  /// camelCase (`deliveryRadiusKm`). Normalise every successful response so
  /// both API shapes work. Keys that are already camelCase are untouched.
  static dynamic _camelize(dynamic value) {
    if (value is List) {
      return value.map(_camelize).toList(growable: false);
    }
    if (value is Map) {
      final out = <String, dynamic>{};
      value.forEach((key, item) {
        final name = '$key';
        out[name.contains('_') ? _snakeToCamel(name) : name] = _camelize(item);
      });
      return out;
    }
    return value;
  }

  static String _snakeToCamel(String key) {
    final parts = key.split('_');
    final buffer = StringBuffer(parts.first);
    for (final part in parts.skip(1)) {
      if (part.isEmpty) continue;
      buffer
        ..write(part[0].toUpperCase())
        ..write(part.substring(1));
    }
    return buffer.toString();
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
    if (res.statusCode >= 200 && res.statusCode < 300) return _camelize(data);
    if (data is Map && data['error'] is Map) {
      final e = data['error'] as Map;
      var message = '${e['message'] ?? 'Something went wrong'}';
      final details = e['details'];
      if ((message == 'Some fields are invalid' || message.isEmpty) &&
          details is List &&
          details.isNotEmpty) {
        final parts = details
            .whereType<Map>()
            .map((d) => '${d['field'] ?? 'field'}: ${d['message'] ?? 'invalid'}')
            .join('; ');
        if (parts.isNotEmpty) message = parts;
      }
      throw ApiException(
        res.statusCode,
        '${e['code'] ?? 'ERROR'}',
        message,
        details,
      );
    }
    // Spring Boot default error shape: {"status":403,"error":"Forbidden","message":"...","path":"..."}
    if (data is Map && data['error'] is String) {
      final message =
          (data['message'] is String &&
              (data['message'] as String).trim().isNotEmpty)
          ? (data['message'] as String).trim()
          : (data['error'] as String).trim();
      final code =
          (data['code'] is String &&
              (data['code'] as String).trim().isNotEmpty)
          ? (data['code'] as String).trim()
          : _errorCode(res);
      throw ApiException(res.statusCode, code, message, data);
    }
    if (data is String && data.trim().isNotEmpty) {
      final trimmed = data.trim();
      // Avoid surfacing raw HTML error pages to users.
      final looksLikeHtml =
          trimmed.startsWith('<') || trimmed.contains('<html');
      if (!looksLikeHtml) {
        throw ApiException(res.statusCode, _errorCode(res), trimmed);
      }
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
    final configError = validateApiBaseUrl(
      effectiveBaseUrl,
      isRelease: kReleaseMode,
    );
    if (configError != null) {
      throw ApiException(0, 'API_CONFIGURATION', configError);
    }
    final uploadUri = resolveUploadUri(url, apiBaseUrl: effectiveBaseUrl);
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
