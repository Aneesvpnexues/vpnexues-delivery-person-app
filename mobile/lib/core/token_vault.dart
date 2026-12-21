import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal interface so storage can be faked in unit tests.
abstract class SecureKeyValueStore {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    this.expiresAt,
    this.sessionId,
    this.partnerId,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime? expiresAt;
  final String? sessionId;
  final String? partnerId;
}

/// Minimal account-scoped profile cache for offline display only.
/// It is never used to authorize access to protected screens.
class CachedPartnerProfile {
  const CachedPartnerProfile({
    required this.partnerId,
    required this.fullName,
    this.partnerCode,
  });

  final String partnerId;
  final String fullName;
  final String? partnerCode;
}

/// Platform-backed home for authentication credentials and minimal profile data.
abstract class TokenVault {
  Future<void> initialize();
  Future<TokenPair?> read();
  Future<void> write(TokenPair pair);
  Future<void> clear();
  Future<List<String>> readPendingRevocations();
  Future<void> enqueuePendingRevocation(String refreshToken);
  Future<void> removePendingRevocation(String refreshToken);
  Future<CachedPartnerProfile?> readCachedProfile();
  Future<void> writeCachedProfile(CachedPartnerProfile profile);
  Future<void> clearCachedProfile();
}

/// Stores credentials and profile cache in Android Keystore / iOS Keychain.
/// SharedPreferences is limited to migration bookkeeping and old token cleanup.
class SecureTokenVault implements TokenVault {
  SecureTokenVault(this._store, this._prefs);

  final SecureKeyValueStore _store;
  final SharedPreferences _prefs;
  Future<void> _tail = Future<void>.value();
  bool _initialized = false;

  static const _sessionKey = 'vpn.session.v1';
  static const _profileKey = 'vpn.partnerProfile.v1';
  static const _pendingKey = 'vpn.pendingLogout.v1';
  static const _migrated = 'vpn.secureTokenMigrationDone';
  static const _legacyPending = 'vpn.pendingLogoutRefreshToken';
  static const _legacyAccess = 'vpn.accessToken';
  static const _legacyRefresh = 'vpn.refreshToken';
  static const _legacyExpiry = 'vpn.accessTokenExpiresAt';
  static const _legacyPlainAccess = 'vpnexues.accessToken';
  static const _legacyPlainRefresh = 'vpnexues.refreshToken';

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  @override
  Future<void> initialize() => _serialize(() async {
    if (_initialized) return;

    final record = await _store.read(key: _sessionKey);
    if (record != null) {
      try {
        _decodePair(record);
        await _cleanupLegacyTokens();
        await _markMigrationComplete();
        await _migratePendingRevocation();
        _initialized = true;
        return;
      } on FormatException {
        await _store.delete(key: _sessionKey);
        await _store.delete(key: _profileKey);
      }
    }

    final secureAccess = await _store.read(key: _legacyAccess);
    final secureRefresh = await _store.read(key: _legacyRefresh);
    final plainAccess = _prefs.getString(_legacyPlainAccess);
    final plainRefresh = _prefs.getString(_legacyPlainRefresh);
    final access = _nonEmpty(secureAccess) ? secureAccess : plainAccess;
    final refresh = _nonEmpty(secureRefresh) ? secureRefresh : plainRefresh;
    final secureExpiry = await _store.read(key: _legacyExpiry);
    final expiryText = secureExpiry;
    final expiry = expiryText == null
        ? null
        : DateTime.tryParse(expiryText)?.toUtc();

    if (_nonEmpty(access) && _nonEmpty(refresh)) {
      await _writePairUnlocked(
        TokenPair(
          accessToken: access!,
          refreshToken: refresh!,
          expiresAt: expiry,
        ),
      );
    }
    await _cleanupLegacyTokens();
    await _markMigrationComplete();
    await _migratePendingRevocation();
    _initialized = true;
  });

  static bool _nonEmpty(String? value) => value != null && value.isNotEmpty;

  @override
  Future<TokenPair?> read() => _serialize(() async {
    final raw = await _store.read(key: _sessionKey);
    if (raw == null) return null;
    try {
      return _decodePair(raw);
    } on FormatException {
      await _store.delete(key: _sessionKey);
      await _store.delete(key: _profileKey);
      return null;
    }
  });

  TokenPair _decodePair(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['version'] != 1) {
      throw const FormatException('Unsupported secure session record');
    }
    final access = decoded['accessToken'];
    final refresh = decoded['refreshToken'];
    if (access is! String ||
        access.isEmpty ||
        refresh is! String ||
        refresh.isEmpty) {
      throw const FormatException('Invalid secure session record');
    }
    final expiryValue = decoded['expiresAt'];
    final expiry = expiryValue is String
        ? DateTime.tryParse(expiryValue)?.toUtc()
        : null;
    if (expiryValue != null && expiry == null) {
      throw const FormatException('Invalid secure session expiry');
    }
    return TokenPair(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: expiry,
      sessionId: _optionalString(decoded['sessionId']),
      partnerId: _optionalString(decoded['partnerId']),
    );
  }

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  String _encodePair(TokenPair pair) => jsonEncode({
    'version': 1,
    'accessToken': pair.accessToken,
    'refreshToken': pair.refreshToken,
    'expiresAt': pair.expiresAt?.toUtc().toIso8601String(),
    'sessionId': pair.sessionId,
    'partnerId': pair.partnerId,
  });

  Future<void> _writePairUnlocked(TokenPair pair) async {
    final encoded = _encodePair(pair);
    await _store.write(key: _sessionKey, value: encoded);
    final stored = await _store.read(key: _sessionKey);
    if (stored != encoded) {
      throw StateError('Secure session persistence could not be verified');
    }
  }

  @override
  Future<void> write(TokenPair pair) =>
      _serialize(() => _writePairUnlocked(pair));

  @override
  Future<void> clear() => _serialize(() async {
    await _deleteAndVerify(_sessionKey);
    await _deleteAndVerify(_profileKey);
    await _deleteAndVerify(_legacyAccess);
    await _deleteAndVerify(_legacyRefresh);
    await _deleteAndVerify(_legacyExpiry);
    await _removePreferenceAndVerify(_legacyPlainAccess);
    await _removePreferenceAndVerify(_legacyPlainRefresh);
  });

  Future<void> _deleteAndVerify(String key) async {
    await _store.delete(key: key);
    if (await _store.read(key: key) != null) {
      throw StateError('Secure session data could not be removed');
    }
  }

  Future<void> _cleanupLegacyTokens() async {
    await _deleteAndVerify(_legacyAccess);
    await _deleteAndVerify(_legacyRefresh);
    await _deleteAndVerify(_legacyExpiry);
    await _removePreferenceAndVerify(_legacyPlainAccess);
    await _removePreferenceAndVerify(_legacyPlainRefresh);
  }

  Future<void> _removePreferenceAndVerify(String key) async {
    await _prefs.remove(key);
    if (_prefs.getString(key) != null) {
      throw StateError('Legacy plaintext session data could not be removed');
    }
  }

  Future<void> _markMigrationComplete() async {
    final saved = await _prefs.setBool(_migrated, true);
    if (!saved || _prefs.getBool(_migrated) != true) {
      throw StateError('Secure session migration could not be recorded');
    }
  }

  Future<void> _migratePendingRevocation() async {
    final legacy = await _store.read(key: _legacyPending);
    if (!_nonEmpty(legacy)) return;
    final pending = await _readPendingUnlocked();
    if (!pending.contains(legacy)) {
      pending.add(legacy!);
      await _writePendingUnlocked(pending);
    }
    await _deleteAndVerify(_legacyPending);
  }

  @override
  Future<List<String>> readPendingRevocations() =>
      _serialize(_readPendingUnlocked);

  Future<List<String>> _readPendingUnlocked() async {
    final raw = await _store.read(key: _pendingKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map ||
          decoded['version'] != 1 ||
          decoded['tokens'] is! List) {
        throw const FormatException('Invalid pending logout record');
      }
      return (decoded['tokens'] as List)
          .whereType<String>()
          .where((token) => token.isNotEmpty)
          .toSet()
          .toList();
    } on FormatException {
      // A corrupt queue cannot be replayed. Remove it so it cannot block
      // session restoration; any unrevokable server session remains bounded
      // by its refresh expiry and access-token lifetime.
      await _deleteAndVerify(_pendingKey);
      return [];
    }
  }

  Future<void> _writePendingUnlocked(List<String> tokens) async {
    final encoded = jsonEncode({
      'version': 1,
      'tokens': tokens.toSet().toList(),
    });
    await _store.write(key: _pendingKey, value: encoded);
    if (await _store.read(key: _pendingKey) != encoded) {
      throw StateError('Pending logout data could not be verified');
    }
  }

  @override
  Future<void> enqueuePendingRevocation(String refreshToken) =>
      _serialize(() async {
        if (refreshToken.isEmpty) return;
        final pending = await _readPendingUnlocked();
        if (!pending.contains(refreshToken)) {
          pending.add(refreshToken);
          await _writePendingUnlocked(pending);
        }
      });

  @override
  Future<void> removePendingRevocation(String refreshToken) =>
      _serialize(() async {
        final pending = await _readPendingUnlocked();
        pending.remove(refreshToken);
        if (pending.isEmpty) {
          await _deleteAndVerify(_pendingKey);
        } else {
          await _writePendingUnlocked(pending);
        }
      });

  @override
  Future<CachedPartnerProfile?> readCachedProfile() => _serialize(() async {
    final raw = await _store.read(key: _profileKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map ||
          decoded['version'] != 1 ||
          decoded['partnerId'] is! String ||
          (decoded['partnerId'] as String).isEmpty ||
          decoded['fullName'] is! String ||
          (decoded['fullName'] as String).isEmpty) {
        throw const FormatException('Invalid cached profile');
      }
      return CachedPartnerProfile(
        partnerId: decoded['partnerId'] as String,
        fullName: decoded['fullName'] as String,
        partnerCode: _optionalString(decoded['partnerCode']),
      );
    } on FormatException {
      await _deleteAndVerify(_profileKey);
      return null;
    }
  });

  @override
  Future<void> writeCachedProfile(CachedPartnerProfile profile) =>
      _serialize(() async {
        if (profile.partnerId.isEmpty || profile.fullName.isEmpty) {
          throw ArgumentError('Cached partner identity must not be empty');
        }
        final encoded = jsonEncode({
          'version': 1,
          'partnerId': profile.partnerId,
          'fullName': profile.fullName,
          'partnerCode': profile.partnerCode,
        });
        await _store.write(key: _profileKey, value: encoded);
        if (await _store.read(key: _profileKey) != encoded) {
          throw StateError('Cached profile persistence could not be verified');
        }
      });

  @override
  Future<void> clearCachedProfile() =>
      _serialize(() => _deleteAndVerify(_profileKey));
}
