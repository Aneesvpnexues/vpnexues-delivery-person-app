import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vpnexues_partner/core/token_vault.dart';

import 'fakes.dart';

void main() {
  test(
    'legacy tokens move into secure storage and plaintext is deleted',
    () async {
      SharedPreferences.setMockInitialValues({
        'vpnexues.accessToken': 'legacy-access',
        'vpnexues.refreshToken': 'legacy-refresh',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore();
      final vault = SecureTokenVault(store, prefs);

      await vault.initialize();

      expect(store.values['vpn.session.v1'], contains('legacy-access'));
      expect(store.values['vpn.session.v1'], contains('legacy-refresh'));
      expect(store.values.containsKey('vpn.accessToken'), isFalse);
      expect(store.values.containsKey('vpn.refreshToken'), isFalse);
      expect(prefs.getString('vpnexues.accessToken'), isNull);
      expect(prefs.getString('vpnexues.refreshToken'), isNull);
      expect(prefs.getBool('vpn.secureTokenMigrationDone'), isTrue);

      final restored = await vault.read();
      expect(restored?.accessToken, 'legacy-access');
      expect(restored?.refreshToken, 'legacy-refresh');
    },
  );

  test(
    'migration is idempotent and does not overwrite secure values',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore();
      final vault = SecureTokenVault(store, prefs);

      await vault.write(
        const TokenPair(
          accessToken: 'secure-access',
          refreshToken: 'secure-refresh',
        ),
      );
      await vault.initialize();
      await vault.initialize();

      final restored = await vault.read();
      expect(restored?.accessToken, 'secure-access');
      expect(restored?.refreshToken, 'secure-refresh');
    },
  );

  test(
    'failed secure write keeps legacy plaintext for a later retry',
    () async {
      SharedPreferences.setMockInitialValues({
        'vpnexues.accessToken': 'legacy-access',
        'vpnexues.refreshToken': 'legacy-refresh',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore()..failWrites = true;
      final vault = SecureTokenVault(store, prefs);

      await expectLater(vault.initialize(), throwsA(isA<StateError>()));
      expect(prefs.getString('vpnexues.accessToken'), 'legacy-access');
      expect(prefs.getString('vpnexues.refreshToken'), 'legacy-refresh');
      expect(prefs.getBool('vpn.secureTokenMigrationDone'), isNull);
    },
  );

  test(
    'session rotation is stored atomically with its identity binding',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore();
      final vault = SecureTokenVault(store, prefs);
      final expiry = DateTime.utc(2026, 12, 4, 12);

      await vault.write(
        TokenPair(
          accessToken: 'access-2',
          refreshToken: 'refresh-2',
          expiresAt: expiry,
          sessionId: 'session-1',
          partnerId: 'partner-1',
        ),
      );
      await vault.write(
        TokenPair(
          accessToken: 'access-3',
          refreshToken: 'refresh-3',
          expiresAt: expiry.add(const Duration(minutes: 15)),
          sessionId: 'session-2',
          partnerId: 'partner-1',
        ),
      );

      final restartedVault = SecureTokenVault(store, prefs);
      final restored = await restartedVault.read();
      expect(restored?.accessToken, 'access-3');
      expect(restored?.refreshToken, 'refresh-3');
      expect(restored?.sessionId, 'session-2');
      expect(restored?.partnerId, 'partner-1');
    },
  );

  test('logout removes cached profile and all active session data', () async {
    SharedPreferences.setMockInitialValues({
      'vpnexues.accessToken': 'legacy-access',
      'vpnexues.refreshToken': 'legacy-refresh',
    });
    final prefs = await SharedPreferences.getInstance();
    final store = MemorySecureStore();
    final vault = SecureTokenVault(store, prefs);
    await vault.initialize();
    await vault.writeCachedProfile(
      const CachedPartnerProfile(
        partnerId: 'partner-1',
        fullName: 'Test Partner',
      ),
    );

    await vault.clear();

    expect(await vault.read(), isNull);
    expect(await vault.readCachedProfile(), isNull);
    expect(prefs.getString('vpnexues.accessToken'), isNull);
    expect(prefs.getString('vpnexues.refreshToken'), isNull);
  });

  test(
    'corrupt pending logout record is removed without breaking session reads',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore()
        ..values['vpn.pendingLogout.v1'] = '{not-json';
      final vault = SecureTokenVault(store, prefs);

      expect(await vault.readPendingRevocations(), isEmpty);
      expect(store.values.containsKey('vpn.pendingLogout.v1'), isFalse);
    },
  );

  test(
    'corrupt versioned session record is discarded with its cached profile',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = MemorySecureStore()
        ..values['vpn.session.v1'] = '{not-json'
        ..values['vpn.partnerProfile.v1'] = '{"version":1}';
      final vault = SecureTokenVault(store, prefs);

      await vault.initialize();

      expect(await vault.read(), isNull);
      expect(await vault.readCachedProfile(), isNull);
      expect(store.values.containsKey('vpn.session.v1'), isFalse);
      expect(store.values.containsKey('vpn.partnerProfile.v1'), isFalse);
    },
  );
}
