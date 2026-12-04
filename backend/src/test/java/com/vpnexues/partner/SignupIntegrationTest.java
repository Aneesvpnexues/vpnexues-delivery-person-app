package com.vpnexues.partner;

import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

/** Guards against accidental re-enablement of partner password or provider-SMS auth routes. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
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
class SignupIntegrationTest {
    static EmbeddedPostgres pg;

    static {
        try {
            System.setProperty("ot.epg.working-dir",
                    java.nio.file.Paths.get("target", "pgbin").toAbsolutePath().toString());
            pg = EmbeddedPostgres.builder().start();
        } catch (Exception e) {
            throw new RuntimeException("Could not start isolated PostgreSQL", e);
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

    @Test
    void obsoletePartnerPasswordAndSmsAuthRoutesFailClosed() {
        assertGone("/v1/auth/login", Map.of("phone", "+919876500001", "password", "OldPassword1!"));
        assertGone("/v1/auth/signup/start", Map.of(
                "fullName", "Test Partner", "phone", "+919876500001", "cityId", 1,
                "vehicleType", "motorbike", "acceptedTerms", true));
        assertGone("/v1/auth/signup/verify", Map.of("phone", "+919876500001", "code", "123456"));
        assertGone("/v1/auth/login/otp/start", Map.of("phone", "+919876500001"));
        assertGone("/v1/auth/login/otp/verify", Map.of("phone", "+919876500001", "code", "123456"));
        assertGone("/v1/auth/password", Map.of("password", "OldPassword1!"));
        assertGone("/v1/auth/password/reset/start", Map.of("phone", "+919876500001"));
        assertGone("/v1/auth/password/reset/verify", Map.of(
                "phone", "+919876500001", "code", "123456", "password", "NewPassword1!"));
    }

    private void assertGone(String path, Map<String, Object> body) {
        ResponseEntity<Map> response = rest.postForEntity(path, body, Map.class);
        assertEquals(410, response.getStatusCode().value(), path);
    }
}
