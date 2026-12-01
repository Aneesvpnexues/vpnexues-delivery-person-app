package com.vpnexues.partner;

import com.vpnexues.partner.security.JwtService;
import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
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
import org.springframework.context.annotation.Import;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Signup OTP and identity integration tests against disposable embedded PostgreSQL. */
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.flyway.enabled=true",
                "app.migration-target=local",
                "app.demo-seed=false",
                "app.trial-mode=false",
                "app.otp-dev-echo=true",
                "app.firebase.enabled=false",
                "app.bootstrap-admin-email=",
                "app.bootstrap-admin-password="
        })
@ActiveProfiles("local")
@Import(SmsTestConfiguration.class)
class SignupIntegrationTest {
    private static final String START_PATH = "/v1/auth/signup/start";
    private static final String VERIFY_PATH = "/v1/auth/signup/verify";
    private static final String PASSWORD = "Partner@12345";

    static EmbeddedPostgres pg;

    static {
        try {
            System.setProperty("ot.epg.working-dir",
                    java.nio.file.Paths.get("target", "pgbin").toAbsolutePath().toString());
            pg = EmbeddedPostgres.builder().start();
        } catch (Exception e) {
            throw new RuntimeException("Could not start isolated signup test PostgreSQL", e);
        }
    }

    @AfterAll
    static void stopPostgres() throws Exception {
        if (pg != null) pg.close();
    }

    @DynamicPropertySource
    static void datasource(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> pg.getJdbcUrl("postgres", "postgres"));
        registry.add("spring.datasource.username", () -> "postgres");
        registry.add("spring.datasource.password", () -> "");
    }

    @Autowired TestRestTemplate rest;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;
    @Autowired SmsTestConfiguration.RecordingSmsSender smsSender;

    @BeforeEach
    void clearSignupData() {
        jdbc.update("DELETE FROM sessions");
        jdbc.update("DELETE FROM partner_settings");
        jdbc.update("DELETE FROM partners");
        jdbc.update("DELETE FROM otp_codes");
        jdbc.update("DELETE FROM otp_ip_rate_limits");
        smsSender.fail(false);
    }

    @Test
    void validStartAndVerifyCreateOneDatabaseIdentifiedOnboardingPartner() {
        String phone = "9000000101";

        ResponseEntity<Map> started = start(phone);

        assertEquals(200, started.getStatusCode().value());
        assertEquals(Boolean.TRUE, started.getBody().get("sent"));
        String code = String.valueOf(started.getBody().get("devCode"));
        assertTrue(code.matches("^\\d{6}$"));
        assertEquals(0, partnerCount(phone));

        ResponseEntity<Map> verified = verify(phone, code);

        assertEquals(201, verified.getStatusCode().value());
        Map<?, ?> body = verified.getBody();
        assertNotNull(body);
        String partnerId = String.valueOf(body.get("partnerId"));
        assertDoesNotEqualZeroUuid(partnerId);
        UUID id = UUID.fromString(partnerId);
        assertEquals(id, jdbc.queryForObject(
                "SELECT id FROM partners WHERE phone = ?", UUID.class, "+91" + phone));
        assertEquals(1, partnerCount(phone));
        assertEquals("onboarding", jdbc.queryForObject(
                "SELECT status::text FROM partners WHERE id = ?", String.class, id));
        assertEquals("not_started", jdbc.queryForObject(
                "SELECT kyc_status::text FROM partners WHERE id = ?", String.class, id));
        assertNotNull(jdbc.queryForObject(
                "SELECT phone_verified_at FROM partners WHERE id = ?", Object.class, id));
        assertEquals("set_password", body.get("next"));
        assertSessionBelongsTo(body, id);

        ResponseEntity<Map> me = getMe(String.valueOf(body.get("accessToken")));
        assertEquals(200, me.getStatusCode().value());
        assertEquals(partnerId, String.valueOf(me.getBody().get("id")));
        assertEquals("onboarding", me.getBody().get("status"));
        assertEquals("not_started", me.getBody().get("kycStatus"));
    }

    @Test
    void internationalSignupPersistsE164AndReturnsTheSameBackendIdentity() {
        String phone = "+971501234567";
        ResponseEntity<Map> started = start(phone);
        assertEquals(200, started.getStatusCode().value());
        String code = String.valueOf(started.getBody().get("devCode"));

        ResponseEntity<Map> verified = verify(phone, code);

        assertEquals(201, verified.getStatusCode().value());
        String partnerId = String.valueOf(verified.getBody().get("partnerId"));
        UUID id = UUID.fromString(partnerId);
        assertEquals(1, jdbc.queryForObject(
                "SELECT count(*) FROM partners WHERE phone = ?", Integer.class, phone));
        assertEquals(id, jdbc.queryForObject(
                "SELECT id FROM partners WHERE phone = ?", UUID.class, phone));
        assertEquals(partnerId, jwt.parse(String.valueOf(verified.getBody().get("accessToken"))).getSubject());

        ResponseEntity<Map> me = getMe(String.valueOf(verified.getBody().get("accessToken")));
        assertEquals(200, me.getStatusCode().value());
        assertEquals(partnerId, String.valueOf(me.getBody().get("id")));
    }

    @Test
    void invalidSignupInputsAreRejectedWithoutOtpOrPartner() {
        String phone = "9000000102";

        ResponseEntity<Map> shortName = start(phone, "A", "motorbike", true);
        assertEquals(400, shortName.getStatusCode().value());
        assertEquals("INVALID_NAME", errorCode(shortName));

        ResponseEntity<Map> invalidPhone = start("12345");
        assertEquals(400, invalidPhone.getStatusCode().value());
        assertEquals("INVALID_PHONE", errorCode(invalidPhone));

        ResponseEntity<Map> invalidVehicle = start(phone, "Integration Partner", "truck", true);
        assertEquals(400, invalidVehicle.getStatusCode().value());
        assertEquals("INVALID_VEHICLE", errorCode(invalidVehicle));

        ResponseEntity<Map> termsRequired = start(phone, "Integration Partner", "motorbike", false);
        assertEquals(400, termsRequired.getStatusCode().value());
        assertEquals("TERMS_REQUIRED", errorCode(termsRequired));

        assertEquals(0, partnerCount(phone));
        assertEquals(0, otpCount(phone));
    }

    @Test
    void duplicatePhoneIsRejectedBeforeIssuingAnotherSignupOtp() {
        String phone = "9000000103";
        completeSignup(phone);

        ResponseEntity<Map> duplicate = start(phone);

        assertEquals(409, duplicate.getStatusCode().value());
        assertEquals("PHONE_TAKEN", errorCode(duplicate));
        assertEquals(1, partnerCount(phone));
        assertEquals(1, otpCount(phone));
    }

    @Test
    void invalidOtpDoesNotCreatePartnerAndValidCodeCanStillCompleteSignup() {
        String phone = "9000000104";
        String code = startAndGetCode(phone);
        String wrongCode = "000000".equals(code) ? "000001" : "000000";

        ResponseEntity<Map> invalid = verify(phone, wrongCode);
        assertEquals(400, invalid.getStatusCode().value());
        assertEquals("OTP_INVALID", errorCode(invalid));
        assertEquals(0, partnerCount(phone));

        ResponseEntity<Map> valid = verify(phone, code);
        assertEquals(201, valid.getStatusCode().value());
        assertEquals(1, partnerCount(phone));
    }

    @Test
    void maximumWrongAttemptsLockChallenge() {
        String phone = "9000000113";
        String code = startAndGetCode(phone);
        String wrongCode = "000000".equals(code) ? "000001" : "000000";
        for (int attempt = 0; attempt < 5; attempt++) {
            ResponseEntity<Map> invalid = verify(phone, wrongCode);
            assertEquals(400, invalid.getStatusCode().value());
            assertEquals("OTP_INVALID", errorCode(invalid));
        }

        ResponseEntity<Map> locked = verify(phone, code);

        assertEquals(429, locked.getStatusCode().value());
        assertEquals("OTP_LOCKED", errorCode(locked));
        assertEquals(0, partnerCount(phone));
    }

    @Test
    void otpStartsAreRateLimitedByClientIp() {
        for (int request = 0; request < 10; request++) {
            ResponseEntity<Map> response = post("/v1/auth/password/reset/start",
                    Map.of("phone", "+9477000" + String.format("%04d", request)), null);
            assertEquals(200, response.getStatusCode().value());
        }

        ResponseEntity<Map> limited = post("/v1/auth/password/reset/start",
                Map.of("phone", "+94770009999"), null);

        assertEquals(429, limited.getStatusCode().value());
        assertEquals("OTP_IP_RATE_LIMITED", errorCode(limited));
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM otp_codes", Integer.class));
    }

    @Test
    void expiredOtpDoesNotCreatePartner() {
        String phone = "9000000105";
        String code = startAndGetCode(phone);
        jdbc.update("UPDATE otp_codes SET expires_at = now() - interval '1 second' WHERE phone = ?", "+91" + phone);

        ResponseEntity<Map> expired = verify(phone, code);

        assertEquals(400, expired.getStatusCode().value());
        assertEquals("OTP_EXPIRED", errorCode(expired));
        assertEquals(0, partnerCount(phone));
    }

    @Test
    void consumedOtpCannotBeReusedOrCreateAnotherPartner() {
        String phone = "9000000106";
        String code = startAndGetCode(phone);
        ResponseEntity<Map> first = verify(phone, code);
        assertEquals(201, first.getStatusCode().value());
        String firstId = String.valueOf(first.getBody().get("partnerId"));

        ResponseEntity<Map> replay = verify(phone, code);

        assertEquals(400, replay.getStatusCode().value());
        assertEquals("OTP_NOT_FOUND", errorCode(replay));
        assertEquals(1, partnerCount(phone));
        assertEquals(firstId, jdbc.queryForObject(
                "SELECT id::text FROM partners WHERE phone = ?", String.class, "+91" + phone));
    }

    @Test
    void concurrentVerificationReplayCreatesOnlyOnePartner() throws Exception {
        String phone = "9000000107";
        String code = startAndGetCode(phone);
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            Future<ResponseEntity<Map>> first = executor.submit(() -> concurrentVerify(phone, code, ready, start));
            Future<ResponseEntity<Map>> second = executor.submit(() -> concurrentVerify(phone, code, ready, start));
            assertTrue(ready.await(5, TimeUnit.SECONDS));
            start.countDown();

            ResponseEntity<Map> firstResponse = first.get(20, TimeUnit.SECONDS);
            ResponseEntity<Map> secondResponse = second.get(20, TimeUnit.SECONDS);

            assertEquals(1, java.util.stream.Stream.of(firstResponse, secondResponse)
                    .filter(response -> response.getStatusCode().value() == 201).count());
            assertEquals(1, java.util.stream.Stream.of(firstResponse, secondResponse)
                    .filter(response -> response.getStatusCode().value() == 400
                            && "OTP_NOT_FOUND".equals(errorCode(response))).count());
            assertEquals(1, partnerCount(phone));
        } finally {
            executor.shutdownNow();
        }
    }

    @Test
    void passwordLoginAfterLogoutResolvesSamePartnerAndIdentity() {
        String phone = "9000000108";
        ResponseEntity<Map> signup = completeSignup(phone);
        String partnerId = String.valueOf(signup.getBody().get("partnerId"));
        String signupRefresh = String.valueOf(signup.getBody().get("refreshToken"));

        ResponseEntity<Map> passwordSet = post("/v1/auth/password", Map.of("password", PASSWORD),
                String.valueOf(signup.getBody().get("accessToken")));
        assertEquals(200, passwordSet.getStatusCode().value());
        assertEquals(200, post("/v1/auth/logout", Map.of("refreshToken", signupRefresh), null)
                .getStatusCode().value());

        ResponseEntity<Map> login = post("/v1/auth/login", Map.of("phone", phone, "password", PASSWORD), null);

        assertEquals(200, login.getStatusCode().value());
        assertEquals(partnerId, jwt.parse(String.valueOf(login.getBody().get("accessToken"))).getSubject());
        assertEquals(1, partnerCount(phone));
        assertSessionBelongsTo(login.getBody(), UUID.fromString(partnerId));
        ResponseEntity<Map> me = getMe(String.valueOf(login.getBody().get("accessToken")));
        assertEquals(200, me.getStatusCode().value());
        assertEquals(partnerId, String.valueOf(me.getBody().get("id")));
    }

    @Test
    void invalidPasswordLoginIsRejectedWithoutCreatingPartnerOrSession() {
        String phone = "9000000109";
        ResponseEntity<Map> login = post("/v1/auth/login", Map.of("phone", phone, "password", PASSWORD), null);

        assertEquals(401, login.getStatusCode().value());
        assertEquals("BAD_CREDENTIALS", errorCode(login));
        assertEquals(0, partnerCount(phone));
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM sessions", Integer.class));
    }

    @Test
    void providerFailureReturnsSafeErrorAndRollsBackChallenge() {
        smsSender.fail(true);
        String phone = "9000000110";

        ResponseEntity<Map> failed = start(phone);

        assertEquals(503, failed.getStatusCode().value());
        assertEquals("OTP_DELIVERY_FAILED", errorCode(failed));
        assertEquals(0, otpCount(phone));
        assertEquals(0, partnerCount(phone));
    }

    @Test
    void concurrentOtpIssuanceForSamePhoneSendsOnlyOnce() throws Exception {
        String phone = "9000000111";
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch startGate = new CountDownLatch(1);
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            Future<ResponseEntity<Map>> first = executor.submit(() -> concurrentStart(phone, ready, startGate));
            Future<ResponseEntity<Map>> second = executor.submit(() -> concurrentStart(phone, ready, startGate));
            assertTrue(ready.await(5, TimeUnit.SECONDS));
            startGate.countDown();
            ResponseEntity<Map> a = first.get(20, TimeUnit.SECONDS);
            ResponseEntity<Map> b = second.get(20, TimeUnit.SECONDS);
            assertEquals(1, java.util.stream.Stream.of(a, b)
                    .filter(response -> response.getStatusCode().value() == 200).count());
            assertEquals(1, java.util.stream.Stream.of(a, b)
                    .filter(response -> response.getStatusCode().value() == 429).count());
            assertEquals(1, otpCount(phone));
        } finally {
            executor.shutdownNow();
        }
    }

    @Test
    void otpLoginReturnsTheSamePartnerIdentity() {
        String phone = "9000000112";
        ResponseEntity<Map> signup = completeSignup(phone);
        String originalPartnerId = String.valueOf(signup.getBody().get("partnerId"));

        ResponseEntity<Map> started = post("/v1/auth/login/otp/start", Map.of("phone", phone), null);
        assertEquals(200, started.getStatusCode().value());
        ResponseEntity<Map> login = post("/v1/auth/login/otp/verify",
                Map.of("phone", phone, "code", smsSender.lastCode()), null);

        assertEquals(200, login.getStatusCode().value());
        assertEquals(originalPartnerId,
                jwt.parse(String.valueOf(login.getBody().get("accessToken"))).getSubject());
        assertEquals(originalPartnerId,
                String.valueOf(getMe(String.valueOf(login.getBody().get("accessToken"))).getBody().get("id")));
        assertEquals(1, partnerCount(phone));
    }

    private ResponseEntity<Map> completeSignup(String phone) {
        return verify(phone, startAndGetCode(phone));
    }

    private String startAndGetCode(String phone) {
        ResponseEntity<Map> response = start(phone);
        assertEquals(200, response.getStatusCode().value());
        return String.valueOf(response.getBody().get("devCode"));
    }

    private ResponseEntity<Map> start(String phone) {
        return start(phone, "Integration Partner", "motorbike", true);
    }

    private ResponseEntity<Map> start(String phone, String name, String vehicle, boolean terms) {
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities WHERE is_active ORDER BY id LIMIT 1", Integer.class);
        return post(START_PATH, Map.of(
                "fullName", name,
                "phone", phone,
                "cityId", cityId,
                "vehicleType", vehicle,
                "acceptedTerms", terms), null);
    }

    private ResponseEntity<Map> verify(String phone, String code) {
        return post(VERIFY_PATH, Map.of("phone", phone, "code", code), null);
    }

    private ResponseEntity<Map> concurrentVerify(
            String phone, String code, CountDownLatch ready, CountDownLatch start) throws Exception {
        ready.countDown();
        assertTrue(start.await(5, TimeUnit.SECONDS));
        return verify(phone, code);
    }

    private ResponseEntity<Map> concurrentStart(String phone, CountDownLatch ready, CountDownLatch start)
            throws Exception {
        ready.countDown();
        assertTrue(start.await(5, TimeUnit.SECONDS));
        return start(phone);
    }

    private ResponseEntity<Map> post(String path, Object body, String bearer) {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.setAccept(java.util.List.of(MediaType.APPLICATION_JSON));
        if (bearer != null) headers.setBearerAuth(bearer);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(body, headers), Map.class);
    }

    private ResponseEntity<Map> getMe(String bearer) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(bearer);
        return rest.exchange("/v1/me", HttpMethod.GET, new HttpEntity<>(headers), Map.class);
    }

    private int partnerCount(String phone) {
        return jdbc.queryForObject("SELECT count(*) FROM partners WHERE phone = ?", Integer.class, "+91" + phone);
    }

    private int otpCount(String phone) {
        return jdbc.queryForObject("SELECT count(*) FROM otp_codes WHERE phone = ? AND purpose = 'signup'",
                Integer.class, "+91" + phone);
    }

    private void assertSessionBelongsTo(Object rawBody, UUID partnerId) {
        Map<?, ?> body = (Map<?, ?>) rawBody;
        String accessToken = String.valueOf(body.get("accessToken"));
        String refreshToken = String.valueOf(body.get("refreshToken"));
        assertNotNull(accessToken);
        assertNotNull(refreshToken);
        assertEquals(partnerId.toString(), jwt.parse(accessToken).getSubject());
        assertEquals("access", jwt.parse(accessToken).get("typ", String.class));
        assertEquals(1, jdbc.queryForObject(
                "SELECT count(*) FROM sessions WHERE partner_id = ? AND refresh_token_hash = ? AND revoked_at IS NULL",
                Integer.class, partnerId, com.vpnexues.partner.common.Crypto.sha256(refreshToken)));
    }

    private static String errorCode(ResponseEntity<?> response) {
        Object raw = response.getBody();
        if (!(raw instanceof Map<?, ?> body) || !(body.get("error") instanceof Map<?, ?> error)) return "<none>";
        return String.valueOf(error.get("code"));
    }

    private static void assertDoesNotEqualZeroUuid(String value) {
        UUID id = UUID.fromString(value);
        assertFalse(new UUID(0, 0).equals(id), "partner ID must be generated as a non-zero UUID");
    }
}
