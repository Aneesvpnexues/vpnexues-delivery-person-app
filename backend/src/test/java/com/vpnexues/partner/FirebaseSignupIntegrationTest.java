package com.vpnexues.partner;

import com.vpnexues.partner.security.FirebaseIdentity;
import com.vpnexues.partner.security.FirebaseTokenVerifier;
import com.vpnexues.partner.security.FirebaseVerificationException;
import com.vpnexues.partner.security.JwtService;
import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.util.*;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Firebase signup contract with mocked token verification and disposable PostgreSQL. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.flyway.enabled=true", "app.migration-target=local",
                "app.demo-seed=false", "app.trial-mode=false", "app.otp-dev-echo=false",
                "app.firebase.enabled=false", "app.bootstrap-admin-email=",
                "app.bootstrap-admin-password="
        })
@ActiveProfiles("local")
class FirebaseSignupIntegrationTest {
    private static final String PATH = "/v1/auth/signup/firebase";
    private static final String TOKEN = "mocked-firebase-signup-id-token";
    private static EmbeddedPostgres pg;

    static {
        try {
            System.setProperty("ot.epg.working-dir", java.nio.file.Paths.get("target", "pgbin").toAbsolutePath().toString());
            pg = EmbeddedPostgres.builder().start();
        } catch (Exception e) {
            throw new RuntimeException("Could not start isolated embedded PostgreSQL", e);
        }
    }

    @AfterAll static void stopPostgres() throws Exception { if (pg != null) pg.close(); }

    @DynamicPropertySource static void datasource(DynamicPropertyRegistry r) {
        r.add("spring.datasource.url", () -> pg.getJdbcUrl("postgres", "postgres"));
        r.add("spring.datasource.username", () -> "postgres");
        r.add("spring.datasource.password", () -> "");
    }

    @Autowired TestRestTemplate rest;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;
    @MockitoBean FirebaseTokenVerifier verifier;

    @BeforeEach void clearPartners() {
        jdbc.update("DELETE FROM sessions");
        jdbc.update("DELETE FROM partner_settings");
        jdbc.update("DELETE FROM partners");
        reset(verifier);
    }

    @Test void verifiedInternationalPhoneCreatesOnePostgresIdentityAndBackendSession() {
        String phone = "+971501234567";
        when(verifier.verify(TOKEN)).thenReturn(identity(phone));

        ResponseEntity<Map> response = post(request("Rashini Test"));

        assertEquals(201, response.getStatusCode().value());
        Map<?, ?> body = response.getBody();
        assertNotNull(body);
        String id = String.valueOf(body.get("partnerId"));
        assertDoesNotThrow(() -> UUID.fromString(id));
        assertEquals(id, jdbc.queryForObject("SELECT id::text FROM partners WHERE phone = ?", String.class, phone));
        assertEquals("onboarding", jdbc.queryForObject("SELECT status::text FROM partners WHERE id = ?::uuid", String.class, id));
        assertEquals("not_started", jdbc.queryForObject("SELECT kyc_status::text FROM partners WHERE id = ?::uuid", String.class, id));
        assertNotNull(jdbc.queryForObject("SELECT phone_verified_at FROM partners WHERE id = ?::uuid", Object.class, id));
        assertEquals("uid-" + phone,
                jdbc.queryForObject("SELECT firebase_uid FROM partners WHERE id = ?::uuid", String.class, id));
        assertNull(jdbc.queryForObject("SELECT password_hash FROM partners WHERE id = ?::uuid", String.class, id));
        assertEquals(1, count(phone));
        assertEquals(1, jdbc.queryForObject("SELECT count(*) FROM partner_settings WHERE partner_id = ?::uuid", Integer.class, id));
        String access = String.valueOf(body.get("accessToken"));
        assertEquals(id, jwt.parse(access).getSubject());
        ResponseEntity<Map> me = get("/v1/me", access);
        assertEquals(200, me.getStatusCode().value());
        assertEquals(id, String.valueOf(me.getBody().get("id")));
        assertEquals("onboarding", me.getBody().get("status"));
        assertEquals(401, get("/v1/me", null).getStatusCode().value());

        ResponseEntity<Map> rotated = postPath("/v1/auth/refresh",
                Map.of("refreshToken", body.get("refreshToken")));
        assertEquals(200, rotated.getStatusCode().value());
        String rotatedAccess = String.valueOf(rotated.getBody().get("accessToken"));
        String rotatedRefresh = String.valueOf(rotated.getBody().get("refreshToken"));
        assertEquals(id, jwt.parse(rotatedAccess).getSubject());
        assertEquals(id, String.valueOf(get("/v1/me", rotatedAccess).getBody().get("id")));
        assertEquals(200, postPath("/v1/auth/logout", Map.of("refreshToken", rotatedRefresh)).getStatusCode().value());
        assertEquals(401, postPath("/v1/auth/refresh", Map.of("refreshToken", rotatedRefresh)).getStatusCode().value());
    }

    @Test void clientPhoneCannotOverrideVerifiedFirebaseClaim() {
        String verifiedPhone = "+442079460018";
        when(verifier.verify(TOKEN)).thenReturn(identity(verifiedPhone));
        Map<String, Object> body = request("Verified Claim");
        body.put("phone", "+919810000001");
        body.put("partnerId", UUID.randomUUID().toString());

        ResponseEntity<Map> response = post(body);

        assertEquals(201, response.getStatusCode().value());
        assertEquals(1, count(verifiedPhone));
        assertEquals(0, count("+919810000001"));
    }


    @Test void duplicatePhoneIsRejectedWithoutAnotherPartnerOrSession() {
        String phone = "+94112345678";
        when(verifier.verify(TOKEN)).thenReturn(identity(phone));
        assertEquals(201, post(request("First Partner")).getStatusCode().value());
        int sessions = jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class);

        ResponseEntity<Map> duplicate = post(request("Second Partner"));

        assertEquals(409, duplicate.getStatusCode().value());
        assertEquals("PHONE_TAKEN", errorCode(duplicate));
        assertEquals(1, count(phone));
        assertEquals(sessions, jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class));
    }

    @Test void invalidTokenAndInvalidVerifiedPhoneCreateNothing() {
        when(verifier.verify(TOKEN)).thenThrow(new FirebaseVerificationException(FirebaseVerificationException.Reason.EXPIRED));
        ResponseEntity<Map> invalidToken = post(request("Invalid Token"));
        assertEquals(401, invalidToken.getStatusCode().value());
        assertEquals("FIREBASE_TOKEN_INVALID", errorCode(invalidToken));
        doReturn(new FirebaseIdentity("uid-missing-phone", null, "phone")).when(verifier).verify(TOKEN);
        ResponseEntity<Map> missingPhone = post(request("Missing Phone"));
        assertEquals(401, missingPhone.getStatusCode().value());
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM partners", Integer.class));
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class));
    }

    @Test void concurrentVerifiedSignupAttemptsCreateExactlyOnePartnerAndSession() throws Exception {
        String phone = "+14155552671";
        when(verifier.verify(TOKEN)).thenReturn(identity(phone));
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            List<Future<ResponseEntity<Map>>> attempts = List.of(
                    pool.submit(() -> { start.await(); return post(request("Concurrent One")); }),
                    pool.submit(() -> { start.await(); return post(request("Concurrent Two")); }));
            start.countDown();
            List<Integer> statuses = new ArrayList<>();
            for (Future<ResponseEntity<Map>> attempt : attempts) statuses.add(attempt.get(30, TimeUnit.SECONDS).getStatusCode().value());
            assertEquals(1, statuses.stream().filter(s -> s == 201).count());
            assertEquals(1, statuses.stream().filter(s -> s == 409).count());
            assertEquals(1, count(phone));
            assertEquals(1, jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class));
        } finally {
            pool.shutdownNow();
        }
    }

    private Map<String, Object> request(String name) {
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities WHERE is_active ORDER BY id LIMIT 1", Integer.class);
        return new LinkedHashMap<>(Map.of("idToken", TOKEN, "fullName", name, "cityId", cityId,
                "vehicleType", "motorbike", "acceptedTerms", true));
    }

    private ResponseEntity<Map> post(Object body) {
        return postPath(PATH, body);
    }

    private ResponseEntity<Map> postPath(String path, Object body) {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(body, headers), Map.class);
    }

    private ResponseEntity<Map> get(String path, String access) {
        HttpHeaders headers = new HttpHeaders();
        if (access != null) headers.setBearerAuth(access);
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(headers), Map.class);
    }

    private int count(String phone) {
        return jdbc.queryForObject("SELECT count(*) FROM partners WHERE phone = ?", Integer.class, phone);
    }

    private static FirebaseIdentity identity(String phone) { return new FirebaseIdentity("uid-" + phone, phone, "phone"); }
    private static String errorCode(ResponseEntity<Map> response) {
        Object error = response.getBody() == null ? null : response.getBody().get("error");
        return error instanceof Map<?, ?> map ? String.valueOf(map.get("code")) : "<none>";
    }
}
