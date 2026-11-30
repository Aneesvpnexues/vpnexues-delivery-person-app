package com.vpnexues.partner.security;

import com.vpnexues.partner.common.ApiException;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class FirebaseExchangeLimiterTest {

    @Test
    void allowsAttemptsUpToTheLimitAndThenThrottles() {
        FirebaseExchangeLimiter limiter = new FirebaseExchangeLimiter(2, Duration.ofMinutes(1));
        assertDoesNotThrow(() -> limiter.check("synthetic-token"));
        assertDoesNotThrow(() -> limiter.check("synthetic-token"));
        ApiException error = assertThrows(ApiException.class,
                () -> limiter.check("synthetic-token"));
        assertEquals(429, error.status());
        assertEquals("FIREBASE_EXCHANGE_TOO_MANY", error.code());
    }

    @Test
    void limitsAreScopedToTheTokenDigest() {
        FirebaseExchangeLimiter limiter = new FirebaseExchangeLimiter(1, Duration.ofMinutes(1));
        assertDoesNotThrow(() -> limiter.check("token-a"));
        assertDoesNotThrow(() -> limiter.check("token-b"));
        assertThrows(ApiException.class, () -> limiter.check("token-a"));
    }

    @Test
    void windowResetsAfterExpiry() throws Exception {
        FirebaseExchangeLimiter limiter = new FirebaseExchangeLimiter(1, Duration.ofMillis(20));
        assertDoesNotThrow(() -> limiter.check("token"));
        Thread.sleep(30);
        assertDoesNotThrow(() -> limiter.check("token"));
    }
}
