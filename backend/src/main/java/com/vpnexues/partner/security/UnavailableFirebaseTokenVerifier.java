package com.vpnexues.partner.security;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** Fail-closed verifier used when Firebase exchange is not explicitly enabled. */
@Component
@ConditionalOnProperty(prefix = "app.firebase", name = "enabled", havingValue = "false", matchIfMissing = true)
public class UnavailableFirebaseTokenVerifier implements FirebaseTokenVerifier {
    @Override
    public FirebaseIdentity verify(String idToken) {
        throw new FirebaseVerificationException(FirebaseVerificationException.Reason.UNAVAILABLE);
    }
}
