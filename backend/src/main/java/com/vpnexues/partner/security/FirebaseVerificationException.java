package com.vpnexues.partner.security;

/** Failure while verifying a Firebase credential. Never carries raw token data. */
public final class FirebaseVerificationException extends RuntimeException {
    public enum Reason {
        UNAVAILABLE,
        INVALID_TOKEN,
        EXPIRED,
        WRONG_PROJECT,
        REVOKED,
        MISSING_PHONE,
        UNSUPPORTED_SIGN_IN,
        STALE_AUTHENTICATION
    }

    private final Reason reason;

    public FirebaseVerificationException(Reason reason) {
        super("Firebase credential verification failed");
        this.reason = reason;
    }

    public Reason reason() {
        return reason;
    }
}
