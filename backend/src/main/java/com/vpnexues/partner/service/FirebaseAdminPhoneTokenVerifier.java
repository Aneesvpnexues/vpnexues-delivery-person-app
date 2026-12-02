package com.vpnexues.partner.service;

import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

import java.util.Map;

/**
 * Production Firebase verification. Requires FirebaseAdmin FirebaseAuth (FirebaseApp built with
 * GoogleCredentials.getApplicationDefault()). Unchanged semantics: real token verification + phone provider.
 */
@Service
@Profile("!local")
public class FirebaseAdminPhoneTokenVerifier implements FirebasePhoneTokenVerifier {

    private final FirebaseAuth firebaseAuth;

    public FirebaseAdminPhoneTokenVerifier(FirebaseAuth firebaseAuth) {
        this.firebaseAuth = firebaseAuth;
    }

    @Override
    public VerifiedFirebasePhone verify(String idToken) {
        final FirebaseToken decoded;
        try {
            decoded = firebaseAuth.verifyIdToken(idToken);
        } catch (FirebaseAuthException | IllegalArgumentException e) {
            throw new FirebaseTokenVerificationException("Invalid or expired Firebase verification token", e);
        }

        Object firebaseClaim = decoded.getClaims().get("firebase");
        String provider = null;
        if (firebaseClaim instanceof Map<?, ?> firebaseDetails) {
            Object p = firebaseDetails.get("sign_in_provider");
            provider = p == null ? null : String.valueOf(p);
        }
        Object phoneClaim = decoded.getClaims().get("phone_number");
        String phone = phoneClaim instanceof String s ? s : null;
        // preserve Firebase `phone_number`; provider enforcement kept in AuthService
        return new VerifiedFirebasePhone(phone, provider);
    }
}
