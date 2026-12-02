package com.vpnexues.partner.service;

/** Firebase token verification failed (or is disabled in local mode). */
public class FirebaseTokenVerificationException extends RuntimeException {
    public FirebaseTokenVerificationException(String message) {
        super(message);
    }

    public FirebaseTokenVerificationException(String message, Throwable cause) {
        super(message, cause);
    }
}
