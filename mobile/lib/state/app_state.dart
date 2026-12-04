import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/firebase_startup.dart';
import '../core/format.dart';
import '../core/token_vault.dart';

class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = _handleSessionExpired;
  }

  final ApiClient api;

  bool booting = true;
  bool offline = false;
  bool retrying = false;
  bool firebaseReady = false;
  String? firebaseNotice;
  Future<void>? _resuming;
  Map<String, dynamic>? partner;
  CachedPartnerProfile? cachedPartner;
  Map<String, dynamic> settings = {};
  List<Map<String, dynamic>> cities = [];
  bool citiesLoading = false;
  bool citiesFailed = false;
  int unread = 0;
  int _authGeneration = 0;

  bool get loggedIn => partner != null;
  String? get partnerId {
    final id = partner?['id']?.toString();
    return id == null || id.isEmpty ? null : id;
  }

  bool get online => asBool(partner?['isOnline']);
  String get name => asString(partner?['fullName'], 'Partner');
  String get kycStatus => asString(partner?['kycStatus'], 'not_started');
  String get accountStatus => asString(partner?['status'], 'onboarding');

  void _handleSessionExpired() {
    _authGeneration++;
    partner = null;
    cachedPartner = null;
    settings = {};
    cities = [];
    citiesFailed = false;
    unread = 0;
    notifyListeners();
  }

  static bool _invalidSession(ApiException e) =>
      e.status == 401 ||
      e.code == 'UNAUTHENTICATED' ||
      e.code == 'INVALID_SESSION' ||
      e.code == 'REVOKED';

  void _clearSessionState() {
    partner = null;
    cachedPartner = null;
    settings = {};
    cities = [];
    citiesFailed = false;
    unread = 0;
  }

  Future<void> _handleAuthBootstrapFailure(
    Object error, {
    required int attempt,
    required int sessionEpoch,
  }) async {
    if (attempt != _authGeneration) return;
    _clearSessionState();
    final definitive =
        error is ApiException &&
        (_invalidSession(error) ||
            error.code == 'INVALID_PROFILE' ||
            error.code == 'SESSION_IDENTITY_MISMATCH');
    if (sessionEpoch >= 0 && definitive) {
      await api.clearIfSessionGeneration(sessionEpoch);
    } else if (sessionEpoch >= 0 &&
        error is ApiException &&
        (error.status == 0 || error.status >= 500)) {
      offline = true;
    }
    notifyListeners();
  }

  /// Records the non-fatal Firebase startup result for UI notice and gating.
  void applyFirebaseStartup(FirebaseStartupResult result) {
    firebaseReady = result.ready;
    firebaseNotice = result.ready ? null : result.message;
    notifyListeners();
  }

  void dismissFirebaseNotice() {
    firebaseNotice = null;
    notifyListeners();
  }

  /// Retries startup data after a network failure without discarding tokens.
  Future<void> retryAfterOffline() async {
    if (booting || retrying) return;
    final epoch = api.sessionGeneration;
    retrying = true;
    notifyListeners();
    try {
      await api.flushPendingLogout();
      if (epoch != api.sessionGeneration) return;
      await loadCities();
      if (epoch != api.sessionGeneration) return;
      if (api.hasSession) {
        await api.ensureFreshToken();
        if (epoch != api.sessionGeneration) return;
        await loadMe();
      }
      offline = citiesFailed;
    } on ApiException catch (e) {
      if (epoch != api.sessionGeneration) return;
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
        offline = false;
      } else {
        offline = true;
      }
    } catch (_) {
      if (epoch != api.sessionGeneration) return;
      offline = true;
    } finally {
      retrying = false;
      notifyListeners();
    }
  }

  Future<void> boot() async {
    try {
      await api.restore();
      cachedPartner = await api.readCachedPartnerProfile();
      await api.flushPendingLogout();
      await loadCities();
      if (api.hasSession) {
        await api.ensureFreshToken();
        await loadMe();
      }
      offline = false;
    } on ApiException catch (e) {
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        // Network/server errors must not destroy a valid stored session.
        offline = true;
        cachedPartner = await api.readCachedPartnerProfile();
      }
    } catch (_) {
      offline = true;
    } finally {
      booting = false;
      notifyListeners();
    }
  }

  /// Called when the app returns to the foreground. Shares the single-flight
  /// refresh with boot so startup and resume cannot double-spend a token.
  Future<void> resumeSession() {
    if (booting || !api.hasSession) return Future.value();
    return _resuming ??= _doResume().whenComplete(() => _resuming = null);
  }

  Future<void> _doResume() async {
    final epoch = api.sessionGeneration;
    try {
      await api.flushPendingLogout();
      if (epoch != api.sessionGeneration) return;
      await api.ensureFreshToken();
      if (epoch != api.sessionGeneration) return;
      await loadMe();
      if (epoch != api.sessionGeneration) return;
      offline = false;
    } on ApiException catch (e) {
      if (epoch != api.sessionGeneration) return;
      if (_invalidSession(e)) {
        await api.expireSession();
        _clearSessionState();
      } else {
        offline = true;
      }
    } catch (_) {
      if (epoch != api.sessionGeneration) return;
      offline = true;
    }
    notifyListeners();
  }

  Future<void> loadCities() async {
    if (citiesLoading) return;
    citiesLoading = true;
    citiesFailed = false;
    notifyListeners();
    try {
      cities = mapList(await api.get('/v1/cities'));
      citiesFailed = cities.isEmpty;
    } catch (_) {
      citiesFailed = true;
    } finally {
      citiesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMe() async {
    final epoch = api.sessionGeneration;
    final res = await api.get('/v1/me');
    if (epoch != api.sessionGeneration) return;
    final profile = Map<String, dynamic>.from(res as Map);
    final id = profile['id']?.toString();
    if (id == null || id.isEmpty) {
      throw ApiException(
        502,
        'INVALID_PROFILE',
        'The server returned an invalid partner profile',
      );
    }
    // Drop all user-scoped state before applying another identity. This keeps
    // settings and notification counts from a previous account out of view.
    if (partnerId != id) {
      settings = {};
      unread = 0;
    }
    partner = profile;
    await api.saveValidatedPartnerProfile(profile);
    if (epoch != api.sessionGeneration) return;
    cachedPartner = CachedPartnerProfile(
      partnerId: id,
      fullName: asString(profile['fullName'], 'Partner'),
      partnerCode: profile['partnerCode']?.toString(),
    );
    try {
      final s = await api.get('/v1/me/settings');
      settings = s is Map ? Map<String, dynamic>.from(s) : {};
    } catch (_) {}
    await refreshUnread();
    notifyListeners();
  }

  Future<void> refreshUnread() async {
    try {
      final n = await api.get('/v1/notifications', query: {'limit': '1'});
      unread = n is Map ? asInt(n['unreadCount']) : 0;
      notifyListeners();
    } catch (_) {}
  }

  /// Exchanges a server-verified Firebase ID token for the existing backend
  /// session. The phone identity comes only from the token; the client sends
  /// no phone number and stores no Firebase credential.
  Future<void> loginWithFirebaseIdToken(String idToken) async {
    final attempt = ++_authGeneration;
    var epoch = -1;
    if (idToken.trim().isEmpty) {
      throw ApiException(
        401,
        'FIREBASE_TOKEN_INVALID',
        'Firebase verification failed. Sign in again',
      );
    }
    try {
      final res = await api.post(
        '/v1/auth/login/firebase',
        body: {'idToken': idToken},
        auth: false,
      );
      if (attempt != _authGeneration) return;
      epoch = await api.setTokens(Map<String, dynamic>.from(res as Map));
      if (attempt != _authGeneration) {
        await api.clearIfSessionGeneration(epoch);
        return;
      }
      _clearSessionState();
      await loadMe();
    } catch (error) {
      if (attempt == _authGeneration && epoch < 0 && api.hasSession) {
        await api.clear(retainForRevocation: true);
      }
      await _handleAuthBootstrapFailure(
        error,
        attempt: attempt,
        sessionEpoch: epoch,
      );
      rethrow;
    }
  }

  /// Creates a partner only after the backend verifies the Firebase ID token.
  /// The phone is deliberately omitted; Spring derives it from the signed token.
  Future<void> signupWithFirebaseIdToken(
    String idToken, {
    required String fullName,
    required int? cityId,
    required String vehicleType,
    String? referralCode,
  }) async {
    final attempt = ++_authGeneration;
    var epoch = -1;
    if (idToken.trim().isEmpty) {
      throw ApiException(
        401,
        'FIREBASE_TOKEN_INVALID',
        'Firebase verification failed. Sign in again',
      );
    }
    try {
      final res = await api.post(
        '/v1/auth/signup/firebase',
        body: {
          'idToken': idToken,
          'fullName': fullName,
          'cityId': cityId,
          'vehicleType': vehicleType,
          'referralCode': (referralCode == null || referralCode.trim().isEmpty)
              ? null
              : referralCode.trim(),
          'acceptedTerms': true,
        },
        auth: false,
      );
      if (attempt != _authGeneration) return;
      epoch = await api.setTokens(Map<String, dynamic>.from(res as Map));
      if (attempt != _authGeneration) {
        await api.clearIfSessionGeneration(epoch);
        return;
      }
      _clearSessionState();
      await loadMe();
    } catch (error) {
      if (attempt == _authGeneration && epoch < 0 && api.hasSession) {
        await api.clear(retainForRevocation: true);
      }
      await _handleAuthBootstrapFailure(
        error,
        attempt: attempt,
        sessionEpoch: epoch,
      );
      rethrow;
    }
  }

  Future<void> toggleOnline(bool value) async {
    final res = await api.put('/v1/me/online', body: {'online': value});
    partner?['isOnline'] = res is Map ? res['online'] : value;
    notifyListeners();
  }

  Future<void> saveSettings(Map<String, dynamic> patch) async {
    final res = await api.patch('/v1/me/settings', body: patch);
    settings = res is Map ? Map<String, dynamic>.from(res) : settings;
    notifyListeners();
  }

  Future<void> saveProfile(Map<String, dynamic> patch) async {
    await api.patch('/v1/me', body: patch);
    await loadMe();
  }

  Future<void> logout() async {
    final token = api.refreshToken;
    _authGeneration++;
    final clearing = api.clear(retainForRevocation: token != null);
    _clearSessionState();
    offline = false;
    notifyListeners();
    await clearing;
    if (token != null) {
      try {
        await api.post(
          '/v1/auth/logout',
          body: {'refreshToken': token},
          auth: false,
          timeout: const Duration(seconds: 15),
        );
        await api.removePendingLogout(token);
      } on ApiException catch (e) {
        if (e.status == 0 || e.status >= 500) {
          offline = true;
          notifyListeners();
          return;
        }
        // 401/404 means the session is already invalid on the server.
        if (e.status == 401 || e.status == 404) {
          await api.removePendingLogout(token);
        }
      } catch (_) {
        offline = true;
        notifyListeners();
        return;
      }
    }
  }
}
