package com.vpnexues.partner.security;

/**
 * Identity extracted from a verified Firebase ID token.
 *
 * <p>Only server-verified claims are represented here. The phone number is the
 * {@code phone_number} claim from the signed token, never a client-supplied value.
 */
public record FirebaseIdentity(String uid, String phone, String signInProvider, long authTimeSeconds) {
    /** Test/application boundary helper; production identities are created from signed Firebase claims. */
    public FirebaseIdentity(String uid, String phone, String signInProvider) {
        this(uid, phone, signInProvider, java.time.Instant.now().getEpochSecond());
    }
}
