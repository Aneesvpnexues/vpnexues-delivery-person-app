package com.vpnexues.partner.security;

import com.google.firebase.ErrorCode;
import com.google.firebase.auth.AuthErrorCode;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;
import com.google.firebase.auth.UserRecord;
import com.vpnexues.partner.config.FirebaseProperties;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** Verifies claim checks without network calls, real OTP or Firebase credentials. */
@ExtendWith(MockitoExtension.class)
class FirebaseAdminTokenVerifierTest {
    private static final String TOKEN = "synthetic-id-token";
    private static final String PROJECT = FirebaseAdminTokenVerifier.EXPECTED_PROJECT_ID;
    private static final String PHONE = "+919876500001";

    @Mock FirebaseAuth auth;
    @Mock FirebaseToken token;
    @Mock UserRecord user;

    FirebaseAdminTokenVerifier verifier;

    @BeforeEach
    void setUp() {
        verifier = new FirebaseAdminTokenVerifier(new FirebaseProperties(true, PROJECT), auth);
    }

    private void stubValidToken(Map<String, Object> overrides) throws FirebaseAuthException {
        Map<String, Object> claims = new java.util.LinkedHashMap<>();
        claims.put("aud", PROJECT);
        claims.put("firebase", Map.of("sign_in_provider", "phone"));
        claims.put("phone_number", PHONE);
        claims.put("auth_time", java.time.Instant.now().getEpochSecond());
        claims.putAll(overrides);
        when(token.getClaims()).thenReturn(claims);
        lenient().when(token.getIssuer()).thenReturn("https://securetoken.google.com/" + PROJECT);
        lenient().when(token.getUid()).thenReturn("firebase-uid");
        when(auth.verifyIdToken(TOKEN, true)).thenReturn(token);
        lenient().when(auth.getUser("firebase-uid")).thenReturn(user);
        lenient().when(user.isDisabled()).thenReturn(false);
    }

    @Test
    void validPhoneTokenReturnsServerVerifiedIdentity() throws Exception {
        stubValidToken(Map.of());
        FirebaseIdentity identity = verifier.verify(TOKEN);
        assertEquals("firebase-uid", identity.uid());
        assertEquals(PHONE, identity.phone());
        assertEquals("phone", identity.signInProvider());
        verify(auth).verifyIdToken(TOKEN, true);
    }

    @Test
    void fictionalSriLankanTestPhoneStillRequiresVerifiedFirebaseToken() throws Exception {
        stubValidToken(Map.of("phone_number", "+94987654321"));
        FirebaseIdentity identity = verifier.verify(TOKEN);
        assertEquals("firebase-uid", identity.uid());
        assertEquals("+94987654321", identity.phone());
        verify(auth).verifyIdToken(TOKEN, true);
    }

    @Test
    void stalePhoneAuthenticationIsRejected() throws Exception {
        stubValidToken(Map.of("auth_time", java.time.Instant.now().minusSeconds(301).getEpochSecond()));
        assertEquals(FirebaseVerificationException.Reason.STALE_AUTHENTICATION,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void wrongProjectAudienceIsRejected() throws Exception {
        stubValidToken(Map.of("aud", "another-project"));
        assertEquals(FirebaseVerificationException.Reason.WRONG_PROJECT,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void wrongProjectIssuerIsRejected() throws Exception {
        stubValidToken(Map.of());
        when(token.getIssuer()).thenReturn("https://securetoken.google.com/another-project");
        assertEquals(FirebaseVerificationException.Reason.WRONG_PROJECT,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void expiredTokenIsRejected() throws Exception {
        when(auth.verifyIdToken(TOKEN, true)).thenThrow(authError(AuthErrorCode.EXPIRED_ID_TOKEN));
        assertEquals(FirebaseVerificationException.Reason.EXPIRED,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void revokedTokenIsRejected() throws Exception {
        when(auth.verifyIdToken(TOKEN, true)).thenThrow(authError(AuthErrorCode.REVOKED_ID_TOKEN));
        assertEquals(FirebaseVerificationException.Reason.REVOKED,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void missingPhoneIdentityIsRejected() throws Exception {
        stubValidToken(Map.of("phone_number", ""));
        assertEquals(FirebaseVerificationException.Reason.MISSING_PHONE,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void nonPhoneSignInProviderIsRejected() throws Exception {
        stubValidToken(Map.of("firebase", Map.of("sign_in_provider", "password")));
        assertEquals(FirebaseVerificationException.Reason.UNSUPPORTED_SIGN_IN,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void disabledFirebaseUserIsRejected() throws Exception {
        stubValidToken(Map.of());
        when(user.isDisabled()).thenReturn(true);
        assertEquals(FirebaseVerificationException.Reason.REVOKED,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify(TOKEN)).reason());
    }

    @Test
    void blankTokenIsRejectedBeforeSdkCall() {
        assertEquals(FirebaseVerificationException.Reason.INVALID_TOKEN,
                assertThrows(FirebaseVerificationException.class, () -> verifier.verify("  ")).reason());
    }

    @Test
    void missingAdcFailsClosedWithUnavailableReason() {
        FirebaseAdminTokenVerifier degraded =
                new FirebaseAdminTokenVerifier(new FirebaseProperties(true, PROJECT), null, true);

        assertEquals(FirebaseVerificationException.Reason.UNAVAILABLE,
                assertThrows(FirebaseVerificationException.class, () -> degraded.verify(TOKEN)).reason());
    }

    @Test
    void testSeamStillRequiresAnAuthImplementation() {
        assertThrows(IllegalArgumentException.class,
                () -> new FirebaseAdminTokenVerifier(new FirebaseProperties(true, PROJECT), null));
    }

    @Test
    void unexpectedFirebaseProjectConfigurationIsRejected() {
        assertThrows(IllegalStateException.class,
                () -> new FirebaseAdminTokenVerifier(
                        new FirebaseProperties(true, "another-project"), auth));
    }

    private static FirebaseAuthException authError(AuthErrorCode code) {
        return new FirebaseAuthException(
                ErrorCode.INVALID_ARGUMENT, "synthetic failure", null, null, code);
    }
}
