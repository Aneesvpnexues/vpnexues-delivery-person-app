package com.vpnexues.partner.security;

/** Boundary for Firebase ID-token verification, replaceable in tests. */
public interface FirebaseTokenVerifier {
    FirebaseIdentity verify(String idToken);
}
