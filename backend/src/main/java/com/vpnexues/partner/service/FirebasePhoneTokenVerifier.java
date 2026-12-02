package com.vpnexues.partner.service;

/**
 * Application-level Firebase phone-token verification.
 *
 * Decouples {@code AuthService} from Firebase Admin SDK types. Production uses a real Firebase-backed
 * implementation; the local profile uses a rejecting implementation. No Firebase token is trusted unless verified.
 */
public interface FirebasePhoneTokenVerifier {
    VerifiedFirebasePhone verify(String idToken);
}
