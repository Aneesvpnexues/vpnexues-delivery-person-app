package com.vpnexues.partner;

import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.security.FirebaseIdentity;
import com.vpnexues.partner.security.FirebaseTokenVerifier;
import com.vpnexues.partner.security.FirebaseVerificationException;
import com.vpnexues.partner.security.JwtService;
import com.vpnexues.partner.service.AuthService;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.when;

/**
 * Firebase exchange contract against a disposable embedded PostgreSQL database.
 *
 * Firebase verification is mocked: no live OTP, no Firebase credentials, and no
 * remote Supabase connection is used.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.flyway.enabled=true",
                "app.migration-target=local",
                "app.demo-seed=false",
                "app.trial-mode=false",
                "app.otp-dev-echo=false",
                "app.firebase.enabled=false",
                "app.bootstrap-admin-email=",
                "app.bootstrap-admin-password="
        })
@ActiveProfiles("local")
class FirebaseExchangeIntegrationTest {
    private static final String PATH = "/v1/auth/login/firebase";
    private static final String ID_TOKEN = "synthetic-firebase-id-token";

    static EmbeddedPostgres pg;

    static {
        try {
            System.setProperty("ot.epg.working-dir",
                    java.nio.file.Paths.get("target", "pgbin").toAbsolutePath().toString());
            pg = EmbeddedPostgres.builder().start();
        } catch (Exception e) {
            throw new RuntimeException("Could not start embedded PostgreSQL", e);
        }
    }

    @AfterAll
    static void stopPostgres() throws Exception {
        if (pg != null) pg.close();
    }

    @DynamicPropertySource
    static void datasource(DynamicPropertyRegistry r) {
        r.add("spring.datasource.url", () -> pg.getJdbcUrl("postgres", "postgres"));
        r.add("spring.datasource.username", () -> "postgres");
        r.add("spring.datasource.password", () -> "");
    }

    @Autowired TestRestTemplate rest;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;

    @MockitoBean FirebaseTokenVerifier verifier;

    private final ListAppender<ILoggingEvent> auditAppender = new ListAppender<>();

    @BeforeEach
    void attachAuditAppender() {
        auditAppender.list.clear();
        auditAppender.start();
        ((ch.qos.logback.classic.Logger) LoggerFactory.getLogger(AuthService.class))
                .addAppender(auditAppender);
    }

    @AfterEach
    void detachAuditAppender() {
        ((ch.qos.logback.classic.Logger) LoggerFactory.getLogger(AuthService.class))
                .detachAppender(auditAppender);
        auditAppender.stop();
    }

    @Test
    void approvedPartnerGetsExistingBackendSession() {
        String phone = "+919810000001";
        String partnerId = partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));

        assertEquals(200, response.getStatusCode().value());
        assertSession(response, partnerId);
        assertEquals("uid-" + phone,
                jdbc.queryForObject("SELECT firebase_uid FROM partners WHERE id = ?::uuid", String.class, partnerId));
        assertFalse(String.valueOf(response.getBody()).contains(ID_TOKEN), "Firebase token must not be echoed");
    }

    @Test
    void verifiedFirebaseUidCannotBeReplacedByAnotherIdentity() {
        String phone = "+919810000014";
        String partnerId = partner(phone, "active", true);
        jdbc.update("UPDATE partners SET firebase_uid = 'original-owner' WHERE id = ?::uuid", partnerId);
        when(verifier.verify(ID_TOKEN)).thenReturn(new FirebaseIdentity("different-owner", phone, "phone"));

        assertError(403, "FIREBASE_IDENTITY_CONFLICT");
        assertEquals("original-owner",
                jdbc.queryForObject("SELECT firebase_uid FROM partners WHERE id = ?::uuid", String.class, partnerId));
        assertEquals(0, countSessionsForPhone(phone));
    }

    @Test
    void internationalVerifiedPhoneReturnsTheExistingPartnerSession() {
        String phone = "+971501234567";
        String partnerId = partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));

        assertEquals(200, response.getStatusCode().value());
        assertSession(response, partnerId);
        assertEquals(1, countPartners(phone));
    }

    @Test
    void auditLogsContainOutcomeButNeverTokens() {
        String phone = "+919810000011";
        partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));
        Map<?, ?> body = response.getBody();
        assertNotNull(body);
        String access = String.valueOf(body.get("accessToken"));
        String refresh = String.valueOf(body.get("refreshToken"));
        String logs = auditAppender.list.stream()
                .map(ILoggingEvent::getFormattedMessage)
                .reduce("", (a, b) -> a + "\n" + b);

        assertTrue(logs.contains("[firebase:audit] exchange outcome=success"));
        assertFalse(logs.contains(ID_TOKEN));
        assertFalse(logs.contains(access));
        assertFalse(logs.contains(refresh));
    }

    @Test
    void clientSuppliedPhoneCannotOverrideVerifiedPhone() {
        String verifiedPhone = "+919810000002";
        String otherPhone = "+919810000003";
        String partnerId = partner(verifiedPhone, "active", true);
        partner(otherPhone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(verifiedPhone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN, "phone", otherPhone));

        assertEquals(200, response.getStatusCode().value());
        assertSession(response, partnerId);
    }

    @Test
    void expiredTokenIsRejected() {
        when(verifier.verify(ID_TOKEN)).thenThrow(rejection(FirebaseVerificationException.Reason.EXPIRED));
        assertError(401, "FIREBASE_TOKEN_INVALID");
    }

    @Test
    void wrongProjectTokenIsRejected() {
        when(verifier.verify(ID_TOKEN)).thenThrow(rejection(FirebaseVerificationException.Reason.WRONG_PROJECT));
        assertError(401, "FIREBASE_TOKEN_INVALID");
    }

    @Test
    void revokedTokenIsRejected() {
        when(verifier.verify(ID_TOKEN)).thenThrow(rejection(FirebaseVerificationException.Reason.REVOKED));
        assertError(401, "FIREBASE_TOKEN_INVALID");
    }

    @Test
    void missingPhoneIdentityIsRejected() {
        when(verifier.verify(ID_TOKEN)).thenReturn(new FirebaseIdentity("uid-no-phone", null, "phone"));
        assertError(401, "FIREBASE_TOKEN_INVALID");
    }

    @Test
    void unavailableVerifierFailsClosed() {
        when(verifier.verify(ID_TOKEN)).thenThrow(rejection(FirebaseVerificationException.Reason.UNAVAILABLE));
        assertError(503, "FIREBASE_AUTH_UNAVAILABLE");
    }

    @Test
    void unknownPartnerIsRejectedWithoutCreatingAnAccount() {
        String phone = "+919810000004";
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        assertError(403, "PARTNER_NOT_LINKED");
        assertEquals(0, countPartners(phone));
    }

    @Test
    void blockedPartnerIsRejected() {
        String phone = "+919810000005";
        partner(phone, "suspended", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));
        assertError(403, "PARTNER_BLOCKED");
    }

    @Test
    void deactivatedPartnerIsRejected() {
        String phone = "+919810000013";
        partner(phone, "deactivated", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));
        assertError(403, "PARTNER_BLOCKED");
    }

    @Test
    void onboardingPartnerGetsSessionToContinueOnboarding() {
        String phone = "+919810000006";
        String partnerId = partner(phone, "onboarding", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));

        assertEquals(200, response.getStatusCode().value());
        assertSession(response, partnerId);
        ResponseEntity<Map> me = get("/v1/me", String.valueOf(response.getBody().get("accessToken")));
        assertEquals(200, me.getStatusCode().value());
        assertEquals(partnerId, String.valueOf(me.getBody().get("id")));
        assertEquals("onboarding", me.getBody().get("status"));
    }

    @Test
    void inReviewPartnerGetsSessionForPendingApprovalRoute() {
        String phone = "+919810000012";
        String partnerId = partner(phone, "active", true);
        jdbc.update("UPDATE partners SET kyc_status = 'in_review' WHERE id = ?::uuid", partnerId);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));

        assertEquals(200, response.getStatusCode().value());
        assertSession(response, partnerId);
        ResponseEntity<Map> me = get("/v1/me", String.valueOf(response.getBody().get("accessToken")));
        assertEquals(200, me.getStatusCode().value());
        assertEquals(partnerId, String.valueOf(me.getBody().get("id")));
        assertEquals("in_review", me.getBody().get("kycStatus"));
    }

    @Test
    void partnerWithoutVerifiedPhoneIsRejected() {
        String phone = "+919810000007";
        partner(phone, "active", false);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));
        assertError(403, "PARTNER_NOT_LINKED");
    }

    @Test
    void missingIdTokenIsRejected() {
        assertError(400, "VALIDATION_FAILED", Map.of());
    }

    @Test
    void nonPhoneSignInProviderIsRejected() {
        String phone = "+919810000009";
        partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN))
                .thenReturn(new FirebaseIdentity("uid-password", phone, "password"));

        assertError(401, "FIREBASE_TOKEN_INVALID");
        assertEquals(0, countSessionsForPhone(phone));
    }

    @Test
    void failedExchangeDoesNotCreateASession() {
        int before = countSessions();
        when(verifier.verify(ID_TOKEN))
                .thenThrow(rejection(FirebaseVerificationException.Reason.EXPIRED));

        assertError(401, "FIREBASE_TOKEN_INVALID");
        assertEquals(before, countSessions());
    }

    @Test
    void issuedSessionCanRefreshAndLogout() {
        String phone = "+919810000010";
        String partnerId = partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = exchange(Map.of("idToken", ID_TOKEN));
        assertEquals(200, response.getStatusCode().value());
        Map<?, ?> tokens = response.getBody();
        assertNotNull(tokens);
        String access = String.valueOf(tokens.get("accessToken"));
        String refresh = String.valueOf(tokens.get("refreshToken"));

        assertEquals(200, get("/v1/me", access).getStatusCode().value());
        assertEquals(401, get("/v1/me", null).getStatusCode().value());

        ResponseEntity<Map> refreshed =
                post("/v1/auth/refresh", Map.of("refreshToken", refresh), null);
        assertEquals(200, refreshed.getStatusCode().value());
        assertSession(refreshed, partnerId);
        Map<?, ?> rotatedTokens = refreshed.getBody();
        assertNotNull(rotatedTokens);
        String rotated = String.valueOf(rotatedTokens.get("refreshToken"));

        assertEquals(200, post("/v1/auth/logout",
                Map.of("refreshToken", rotated), null).getStatusCode().value());
        assertEquals(401, get("/v1/me",
                String.valueOf(rotatedTokens.get("accessToken"))).getStatusCode().value(),
                "logout must revoke the associated access JWT immediately");
        assertEquals(401, post("/v1/auth/refresh",
                Map.of("refreshToken", rotated), null).getStatusCode().value());
    }

    @Test
    void logoutRevokesOnlyTheMatchingDeviceSessionFamily() {
        String phone = "+919810000021";
        String partnerId = partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> firstLogin = exchange(Map.of("idToken", ID_TOKEN));
        ResponseEntity<Map> secondLogin = exchange(Map.of("idToken", ID_TOKEN));
        assertEquals(200, firstLogin.getStatusCode().value());
        assertEquals(200, secondLogin.getStatusCode().value());
        assertSession(firstLogin, partnerId);
        assertSession(secondLogin, partnerId);

        Map<?, ?> first = firstLogin.getBody();
        Map<?, ?> second = secondLogin.getBody();
        assertNotNull(first);
        assertNotNull(second);
        assertEquals(200, post("/v1/auth/logout",
                Map.of("refreshToken", first.get("refreshToken")), null).getStatusCode().value());

        assertEquals(401, get("/v1/me", String.valueOf(first.get("accessToken"))).getStatusCode().value());
        assertEquals(200, get("/v1/me", String.valueOf(second.get("accessToken"))).getStatusCode().value());
        assertEquals(200, post("/v1/auth/refresh",
                Map.of("refreshToken", second.get("refreshToken")), null).getStatusCode().value());
    }

    @Test
    void replayedRotatedRefreshRevokesOnlyItsFamily() {
        String phone = "+919810000022";
        String partnerId = partner(phone, "active", true);
        when(verifier.verify(ID_TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> firstLogin = exchange(Map.of("idToken", ID_TOKEN));
        Map<?, ?> first = firstLogin.getBody();
        assertNotNull(first);
        ResponseEntity<Map> rotation = post("/v1/auth/refresh",
                Map.of("refreshToken", first.get("refreshToken")), null);
        assertEquals(200, rotation.getStatusCode().value());
        Map<?, ?> rotated = rotation.getBody();
        assertNotNull(rotated);

        ResponseEntity<Map> secondLogin = exchange(Map.of("idToken", ID_TOKEN));
        Map<?, ?> second = secondLogin.getBody();
        assertNotNull(second);
        assertSession(secondLogin, partnerId);

        assertEquals(401, post("/v1/auth/refresh",
                Map.of("refreshToken", first.get("refreshToken")), null).getStatusCode().value());
        assertEquals(401, get("/v1/me", String.valueOf(rotated.get("accessToken"))).getStatusCode().value());
        assertEquals(200, get("/v1/me", String.valueOf(second.get("accessToken"))).getStatusCode().value());
        assertEquals(200, post("/v1/auth/refresh",
                Map.of("refreshToken", second.get("refreshToken")), null).getStatusCode().value());
    }

    @Test
    void unknownEndpointIsDeniedByDefault() {
        ResponseEntity<Map> response = rest.getForEntity("/unknown", Map.class);
        assertEquals(401, response.getStatusCode().value());
    }

    private int sessionCount(String phone) {
        Object id = jdbc.queryForObject("SELECT id FROM partners WHERE phone = ? LIMIT 1", Object.class, phone);
        Integer count = jdbc.queryForObject(
                "SELECT count(*) FROM sessions WHERE partner_id = ?::uuid", Integer.class, String.valueOf(id));
        return count == null ? 0 : count;
    }

    private int countSessionsForPhone(String phone) {
        Integer count = jdbc.queryForObject(
                "SELECT count(*) FROM sessions s JOIN partners p ON p.id = s.partner_id WHERE p.phone = ?",
                Integer.class, phone);
        return count == null ? 0 : count;
    }

    private int countSessions() {
        Integer count = jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class);
        return count == null ? 0 : count;
    }

    private ResponseEntity<Map> get(String path, String bearer) {
        HttpHeaders headers = new HttpHeaders();
        headers.setAccept(java.util.List.of(MediaType.APPLICATION_JSON));
        if (bearer != null) headers.setBearerAuth(bearer);
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(headers), Map.class);
    }

    private ResponseEntity<Map> post(String path, Object body, String bearer) {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.setAccept(java.util.List.of(MediaType.APPLICATION_JSON));
        if (bearer != null) headers.setBearerAuth(bearer);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(body, headers), Map.class);
    }

    private ResponseEntity<Map> exchange(Object body) {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.setAccept(java.util.List.of(MediaType.APPLICATION_JSON));
        return rest.exchange(PATH, HttpMethod.POST, new HttpEntity<>(body, headers), Map.class);
    }

    private void assertError(int status, String code) {
        assertError(status, code, Map.of("idToken", ID_TOKEN));
    }

    private void assertError(int status, String code, Object body) {
        ResponseEntity<Map> response = exchange(body);
        assertEquals(status, response.getStatusCode().value());
        assertEquals(code, errorCode(response));
        assertFalse(String.valueOf(response.getBody()).contains(ID_TOKEN), "Firebase token must not be echoed");
    }

    @SuppressWarnings("unchecked")
    private static String errorCode(ResponseEntity<?> response) {
        Object error = response.getBody() == null ? null : ((Map<?, ?>) response.getBody()).get("error");
        return error instanceof Map<?, ?> map ? String.valueOf(map.get("code")) : "<none>";
    }

    private void assertSession(ResponseEntity<Map> response, String partnerId) {
        Map<String, Object> body = response.getBody();
        assertNotNull(body);
        for (String key : new String[]{"accessToken", "refreshToken", "tokenType", "expiresIn", "sessionId"}) {
            assertTrue(body.containsKey(key), "Missing token key: " + key);
        }
        assertEquals("Bearer", body.get("tokenType"));
        String accessToken = String.valueOf(body.get("accessToken"));
        assertEquals(partnerId, jwt.parse(accessToken).getSubject());
        assertEquals("access", jwt.parse(accessToken).get("typ", String.class));
        String sessionId = String.valueOf(body.get("sessionId"));
        assertEquals(sessionId, jwt.parse(accessToken).get("sid", String.class));

        String refreshToken = String.valueOf(body.get("refreshToken"));
        Integer sessions = jdbc.queryForObject(
                "SELECT count(*) FROM sessions WHERE id = ?::uuid AND partner_id = ? AND refresh_token_hash = ? AND revoked_at IS NULL",
                Integer.class, UUID.fromString(sessionId), UUID.fromString(partnerId), Crypto.sha256(refreshToken));
        assertEquals(1, sessions);
    }

    private String partner(String phone, String status, boolean phoneVerified) {
        String tag = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities ORDER BY id LIMIT 1", Integer.class);
        String id = UUID.randomUUID().toString();
        jdbc.update("INSERT INTO partners (id, partner_code, full_name, phone, phone_verified_at, city_id, "
                        + "vehicle_type, status, referral_code) VALUES (?, ?, ?, ?, ?, ?, 'motorbike', ?::partner_status, ?)",
                UUID.fromString(id), "VPN-F-" + tag, "Firebase Partner", phone,
                phoneVerified ? Timestamp.from(Instant.now()) : null, cityId, status, "FIRE-" + tag);
        return id;
    }

    private int countPartners(String phone) {
        Integer count = jdbc.queryForObject("SELECT count(*) FROM partners WHERE phone = ?", Integer.class, phone);
        return count == null ? 0 : count;
    }

    private static FirebaseIdentity identity(String phone) {
        return new FirebaseIdentity("uid-" + phone, phone, "phone");
    }

    private static FirebaseVerificationException rejection(FirebaseVerificationException.Reason reason) {
        return new FirebaseVerificationException(reason);
    }
}
