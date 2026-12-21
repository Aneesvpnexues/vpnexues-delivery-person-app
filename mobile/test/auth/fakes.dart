import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:vpnexues_partner/core/token_vault.dart';

class MemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> values = {};
  bool failWrites = false;

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) throw StateError('secure storage unavailable');
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async => values.remove(key);
}

class MemoryVault implements TokenVault {
  TokenPair? pair;
  final List<String> pendingRevocations = [];
  CachedPartnerProfile? cachedProfile;
  bool initialized = false;
  bool failWrites = false;

  MemoryVault({this.pair, String? pendingRevocation, this.cachedProfile}) {
    if (pendingRevocation != null) pendingRevocations.add(pendingRevocation);
  }

  String? get pendingRevocation =>
      pendingRevocations.isEmpty ? null : pendingRevocations.first;

  @override
  Future<void> initialize() async => initialized = true;

  @override
  Future<TokenPair?> read() async => pair;

  @override
  Future<void> write(TokenPair tokens) async {
    if (failWrites) throw StateError('secure storage unavailable');
    pair = tokens;
  }

  @override
  Future<void> clear() async {
    pair = null;
    cachedProfile = null;
  }

  @override
  Future<List<String>> readPendingRevocations() async =>
      List<String>.from(pendingRevocations);

  @override
  Future<void> enqueuePendingRevocation(String refreshToken) async {
    if (!pendingRevocations.contains(refreshToken)) {
      pendingRevocations.add(refreshToken);
    }
  }

  @override
  Future<void> removePendingRevocation(String refreshToken) async =>
      pendingRevocations.remove(refreshToken);

  @override
  Future<CachedPartnerProfile?> readCachedProfile() async => cachedProfile;

  @override
  Future<void> writeCachedProfile(CachedPartnerProfile profile) async =>
      cachedProfile = profile;

  @override
  Future<void> clearCachedProfile() async => cachedProfile = null;
}

http.Response jsonResponse(int status, Map<String, dynamic> body) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'Content-Type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> tokenResponse(String access, String refresh) => {
  'accessToken': access,
  'refreshToken': refresh,
  'tokenType': 'Bearer',
  'expiresIn': 300,
};

/// Mirrors the real Fastify `/v1/auth/*` response: `expiresIn` is the string
/// from config (`15m`), not a numeric Dart duration.
Map<String, dynamic> backendTokenResponse(String access, String refresh) => {
  'accessToken': access,
  'refreshToken': refresh,
  'tokenType': 'Bearer',
  'expiresIn': '15m',
};
