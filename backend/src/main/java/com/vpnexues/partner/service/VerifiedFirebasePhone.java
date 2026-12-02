package com.vpnexues.partner.service;

/**
 * Minimal verified Firebase phone-auth claims needed by order-independent signup.
 * phoneNumber = Firebase `phone_number`; firebaseSignInProvider = `firebase.sign_in_provider`.
 */
public record VerifiedFirebasePhone(String phoneNumber, String firebaseSignInProvider) {}
