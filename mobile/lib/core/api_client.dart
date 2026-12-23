import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'token_vault.dart';
import 'local_demo_client.dart';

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

  factory ApiClient.localDemo(SharedPreferences prefs) {
    if (!kDebugMode) throw StateError('Local demo requires a debug build.');
    return ApiClient(prefs, httpClient: LocalDemoClient());
  }

  /// Point the app at another host with `--dart-define=API_BASE_URL=http://192.168.1.7:4000`.
  /// Defaults: `10.0.2.2` (Android emulator â†’ host machine), `localhost` (web/desktop).
  /// Central backend (Spring Boot). App paths are `/v1/...`, so base is host + `/api`.
  /// For local backend use --dart-define=API_BASE_URL=http://10.0.2.2:8080/api (Android emulator).
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const String _kApiBaseUrlOverride = 'vpnexues.apiBaseUrlOverride';
  static const String _defaultProdBaseUrl =
      'https://vpnexues-backend-lhju.onrender.com/api';
  static const Duration _defaultTimeout = Duration(seconds: 45);
  static const Duration _authTimeout = Duration(seconds: 45);

  /// Runtime override stored in SharedPreferences (set from Settings).
  String? _runtimeBaseUrl;

  static String get baseUrl {
    if (_baseUrlOverride.isNotEmpty) return _baseUrlOverride;
    return _defaultProdBaseUrl;
  }

  final SharedPreferences _prefs;
  final TokenVault _vault;
  final http.Client _http;

  String? accessToken;
  String? refreshToken;
  DateTime? expiresAt;
  void Function()? onSessionExpired;

  Future<bool>? _refreshing;
  Future<void>? _expiring;
  int _generation = 0;

  static String _normalizeBaseUrl(String value) {
    var normalized = value.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// Effective base URL, runtime override first, then compile-time/default.
  String get effectiveBaseUrl => isLocalSession
      ? 'https://local-demo.invalid'
      : _normalizeBaseUrl(_runtimeBaseUrl ?? baseUrl);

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
    final savedBaseUrl = getBaseUrlOverride();
    _runtimeBaseUrl =
        (savedBaseUrl == null || savedBaseUrl.trim().isEmpty)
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

  /// Local sessions have no credentials and use an in-memory client.
  bool get isLocalSession => kDebugMode && _http is LocalDemoClient;
  Map<String, dynamic>? get localDemoPartner => isLocalSession
      ? Map<String, dynamic>.from((_http as LocalDemoClient).partner)
      : null;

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
    if (isLocalSession) return localDemoPartner;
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
    if (isLocalSession) return;
    await _prefs.setString(_kLocalPartner, jsonEncode(partner));
  }

  /// Removes the local profile when the user logs out.
  Future<void> clearLocalPartner() async {
    if (isLocalSession) return;
    await _prefs.remove(_kLocalPartner);
  }

  /// Last known Settings-screen preferences, kept on the device so toggles
  /// survive navigation and an app restart even when the API is unreachable.
  Map<String, dynamic> getLocalSettings() {
    if (isLocalSession) {
      return Map<String, dynamic>.from((_http as LocalDemoClient).settings);
    }
    final raw = _prefs.getString(_kLocalSettings);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveLocalSettings(Map<String, dynamic> settings) async {
    if (isLocalSession) {
      final local = (_http as LocalDemoClient).settings;
      final copy = Map<String, dynamic>.from(settings);
      local..clear()..addAll(copy);
      return;
    }
    await _prefs.setString(_kLocalSettings, jsonEncode(settings));
  }

  Future<void> clearLocalSettings() => _prefs.remove(_kLocalSettings);

  /// Emergency contacts saved by an offline/test session.
  List<Map<String, dynamic>> getLocalContacts() {
    if (isLocalSession) return List<Map<String, dynamic>>.from((_http as LocalDemoClient).contacts);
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

  Future<void> saveLocalContacts(List<Map<String, dynamic>> contacts) async {
    if (isLocalSession) {
      final local = (_http as LocalDemoClient).contacts;
      final copy = List<Map<String, dynamic>>.from(contacts);
      local..clear()..addAll(copy);
      return;
    }
    await _prefs.setString(_kLocalContacts, jsonEncode(contacts));
  }

  Future<void> setTokens(Map<String, dynamic> tokens) async {
    // Login/OTP verification always issues a new refresh token. Requiring it
    // prevents a new login from silently reusing a stale refresh token.
    final applied = await _applyTokenResponse(
      tokens,
      requireRefreshToken: true,
    );
    if (!applied) {
      throw ApiException(
        401,
        'UNAUTHENTICATED',
        'Invalid authentication response',
      );
    }
  }

  /// Clear active credentials. Offline logout keeps only a one-shot revocation
  /// token in secure storage so the server session can be revoked on reconnect.
  Future<void> clear({bool retainForRevocation = false}) async {
    // Invalidate any in-flight refresh: it must not write the old account's
    // tokens back into the vault after logout or session expiry.
    _generation++;
    if (retainForRevocation &&
        refreshToken != null &&
        refreshToken!.isNotEmpty) {
      await _vault.writePendingRevocation(refreshToken!);
    }
    accessToken = null;
    refreshToken = null;
    expiresAt = null;
    await _vault.clear();
  }

  /// Called on boot and on app resume. Never deletes credentials on failure.
  Future<void> expireSession() {
    return _expiring ??= _doExpire().whenComplete(() => _expiring = null);
  }

  Future<void> _doExpire() async {
    await clear();
    onSessionExpired?.call();
  }

  /// Proactively renew a token that is about to expire.
  Future<void> ensureFreshToken() async {
    if (!needsRefresh || refreshToken == null) return;
    await _ensureRefreshed(refreshToken!, _generation);
  }

  /// Flush a logout that could not reach the server earlier.
  Future<void> flushPendingLogout() async {
    final token = await _vault.readPendingRevocation();
    if (token == null) return;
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
      if (e.status == 0 || e.status >= 500) return; // keep for a later retry
    }
    await _vault.clearPendingRevocation();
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
    final diagnosticRequest = normalizedDocumentStatusPath(path);
    final stopwatch = diagnosticRequest ? (Stopwatch()..start()) : null;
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
    } on TimeoutException catch (e) {
      _logDocumentRequest(method, normalizedPath, 0, stopwatch,
          exceptionType: e.runtimeType.toString());
      throw ApiException(0, 'TIMEOUT', 'The request timed out. Please try again.');
    } catch (e) {
      _logDocumentRequest(method, normalizedPath, 0, stopwatch,
          exceptionType: e.runtimeType.toString());
      throw ApiException(
        0,
        'NETWORK',
        'Cannot reach the server. Check your connection and API address.',
      );
    }

    _logDocumentRequest(method, normalizedPath, res.statusCode, stopwatch);

    // A 403 can mean permission denied. Refresh only for an explicit
    // authentication challenge, never for an empty or generic forbidden response.
    final code = res.statusCode == 403 ? _errorCode(res) : '';
    final isAuthChallenge = res.statusCode == 401 ||
        (res.statusCode == 403 &&
          const {
            'UNAUTHENTICATED', 'INVALID_SESSION', 'TOKEN_EXPIRED', 'INVALID_TOKEN',
          }.contains(code));
    if (isAuthChallenge &&
        retry &&
        auth &&
        refreshToken != null &&
        !path.contains('/auth/refresh')) {
      final usedToken = refreshToken!;
      final usedGeneration = _generation;
      final refreshed = await _ensureRefreshed(usedToken, usedGeneration);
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
    try {
      final decoded = _decode(res);
      if (diagnosticRequest) {
        _logDocumentResponseShape(decoded);
      }
      return decoded;
    } on ApiException catch (e) {
      _logDocumentRequest(method, normalizedPath, res.statusCode, stopwatch,
          exceptionType: e.runtimeType.toString());
      rethrow;
    }
  }

  static bool normalizedDocumentStatusPath(String path) =>
      path.split('?').first == '/v1/documents';

  static void _logDocumentRequest(
    String method,
    String path,
    int status,
    Stopwatch? stopwatch, {
    String? exceptionType,
  }) {
    if (!kDebugMode || stopwatch == null) return;
    debugPrint(
      'Document API $method $path status=$status durationMs=${stopwatch.elapsedMilliseconds}'
      '${exceptionType == null ? '' : ' exceptionType=$exceptionType'}',
    );
  }

  static String _shapeType(Object? value) {
    if (value == null) return 'null';
    if (value is List) return 'list';
    if (value is Map) return 'map';
    if (value is String) return 'string';
    if (value is bool) return 'bool';
    if (value is num) return 'number';
    return value.runtimeType.toString();
  }

  static void _logDocumentResponseShape(dynamic value) {
    if (!kDebugMode) return;
    if (value is! Map) {
      debugPrint('Document API response shape=${_shapeType(value)}');
      return;
    }
    const allowed = {'documents', 'missing', 'verifiedCount', 'requiredCount',
      'type', 'status', 'submittedAt', 'validUntil', 'expiringSoon',
      'numberMasked', 'rejectionReason', 'id'};
    String shape(Map map) => map.entries
        .where((entry) => allowed.contains(entry.key))
        .map((entry) => '${entry.key}:${_shapeType(entry.value)}')
        .join(',');
    final fields = shape(value);
    final docs = value['documents'];
    final recordFields = docs is List && docs.isNotEmpty && docs.first is Map
        ? shape(docs.first as Map)
        : 'none';
    debugPrint('Document API response fields={$fields} recordFields={$recordFields}');
  }

  /// All refresh paths funnel through here so no two requests rotate the same
  /// refresh token. Callers that arrive after a rotation simply reuse the new
  /// access token instead of replaying the old refresh token.
  Future<bool> _ensureRefreshed(String usedToken, int usedGeneration) async {
    if (usedGeneration != _generation || usedToken != refreshToken) return true;

    final pending = _refreshing ??= _performRefresh(usedToken)
        .whenComplete(() => _refreshing = null);
    final ok = await pending;
    if (!ok) {
      await expireSession();
      throw ApiException(
        401,
        'UNAUTHENTICATED',
        'Your session has expired. Sign in again.',
      );
    }
    return true;
  }

  Future<bool> _performRefresh(String usedToken) async {
    final generation = _generation;
    try {
      final res = await _http
          .post(
            Uri.parse('$effectiveBaseUrl/v1/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': usedToken}),
          )
          .timeout(_authTimeout);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        // The session was cleared (logout/expiry) while this refresh was in
        // flight. Discard the response instead of restoring the old account.
        if (generation != _generation) return false;
        final applied = await _applyTokenResponse(
          _decode(res),
          requireRefreshToken: true,
        );
        if (!applied) return false;
        _generation++;
        return true;
      }
      if (res.statusCode >= 500) {
        throw ApiException(
          res.statusCode,
          'SERVER',
          'Server error while renewing the session.',
        );
      }
      if (res.statusCode == 403 || res.statusCode == 429 || res.statusCode == 404) {
        throw ApiException(res.statusCode, 'REFRESH_UNAVAILABLE', 'Session renewal is temporarily unavailable.');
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

  Future<bool> _applyTokenResponse(
    dynamic decoded, {
    required bool requireRefreshToken,
  }) async {
    if (decoded is! Map) return false;
    final access = decoded['accessToken'] as String?;
    final rotated = decoded['refreshToken'] as String?;
    if (access == null || access.isEmpty) return false;
    if (requireRefreshToken && (rotated == null || rotated.isEmpty)) {
      return false;
    }

    final refresh = (rotated != null && rotated.isNotEmpty)
        ? rotated
        : refreshToken;
    if (refresh == null || refresh.isEmpty) return false;

    accessToken = access;
    refreshToken = refresh;
    expiresAt = _parseExpiry(decoded['expiresIn']);
    await _vault.write(
      TokenPair(
        accessToken: access,
        refreshToken: refresh,
        expiresAt: expiresAt,
      ),
    );
    return true;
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
    if (duration == null || duration.inSeconds <= 0) return null;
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
  /// (`delivery_radius_km`, `allowed_radii_km`, â€¦), while this app reads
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

  static String _safeErrorMessage(String message) {
    final internal = RegExp(
      r'BadSqlGrammarException|SQLException|PSQLException|transaction (?:is )?aborted|\b(?:SELECT|INSERT INTO|UPDATE|DELETE FROM)\s+\w+\s+(?:FROM|SET|WHERE|VALUES)\b|\bat\s+[\w.]+\([^)]*\.java:\d+\)',
      caseSensitive: false,
    );
    return internal.hasMatch(message) || message.length > 300
        ? 'Request could not be completed. Please try again.'
        : message;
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
    // Server errors may contain SQL, stack traces or infrastructure details.
    if (res.statusCode >= 500) {
      throw ApiException(
        res.statusCode,
        _errorCode(res),
        'Service temporarily unavailable. Please try again.',
      );
    }
    if (data is Map && data['error'] is Map) {
      final e = data['error'] as Map;
      var message = '${e['message'] ?? 'Something went wrong'}';
      final details = e['details'];
      if ((message == 'Some fields are invalid' || message.isEmpty) && details is List && details.isNotEmpty) {
        final parts = details.whereType<Map>().map((d) => '${d['field'] ?? 'field'}: ${d['message'] ?? 'invalid'}').join('; ');
        if (parts.isNotEmpty) message = parts;
      }
      throw ApiException(
        res.statusCode,
        '${e['code'] ?? 'ERROR'}',
        _safeErrorMessage(message),
        details,
      );
    }
    // Spring Boot default error shape: {"status":403,"error":"Forbidden","message":"...","path":"..."}
    if (data is Map && data['error'] is String) {
      final message = (data['message'] is String && (data['message'] as String).trim().isNotEmpty)
          ? (data['message'] as String).trim()
          : (data['error'] as String).trim();
      final code = (data['code'] is String && (data['code'] as String).trim().isNotEmpty)
          ? (data['code'] as String).trim()
          : _errorCode(res);
      throw ApiException(res.statusCode, code, _safeErrorMessage(message), data);
    }
    if (data is String && data.trim().isNotEmpty) {
      final trimmed = data.trim();
      // Avoid surfacing raw HTML error pages to users.
      final looksLikeHtml = trimmed.startsWith('<') || trimmed.contains('<html');
      if (!looksLikeHtml) {
        throw ApiException(res.statusCode, _errorCode(res), _safeErrorMessage(trimmed));
      }
    }
    throw ApiException(
      res.statusCode,
      _errorCode(res),
      'Request failed (${res.statusCode}). Please try again.',
    );
  }

  Future<void> upload(String url, Uint8List bytes, String contentType) async {
    late http.Response res;
    try {
      final target = Uri.parse(url);
      final backend = Uri.parse(effectiveBaseUrl);
      final sameOrigin = target.scheme == backend.scheme &&
          target.host == backend.host && target.port == backend.port;
      res = await _http
          .put(
            target,
            headers: {
              if (sameOrigin && accessToken != null) 'Authorization': 'Bearer $accessToken',
              'Content-Type': contentType,
              if (!sameOrigin) 'If-None-Match': '*',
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


