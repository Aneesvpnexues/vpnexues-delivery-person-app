package com.vpnexues.partner.service;

import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

/**
 * Local-only Firebase verifier. Provides a FirebasePhoneTokenVerifier bean so AuthService + context can initialize
 * WITHOUT FirebaseApp / FirebaseAuth / Google Application Default Credentials. Firebase signup is explicitly rejected;
 * arbitrary/mocked tokens are NEVER accepted. No Mockito, no production dependency, no order/partner changes.
 */
@Service
@Profile("local")
public class LocalFirebasePhoneTokenVerifier implements FirebasePhoneTokenVerifier {

    @Override
    public VerifiedFirebasePhone verify(String idToken) {
        throw new FirebaseTokenVerificationException("Firebase phone signup is unavailable in the local profile");
    }
}
