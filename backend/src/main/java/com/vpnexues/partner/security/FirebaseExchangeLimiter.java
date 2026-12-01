package com.vpnexues.partner.security;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.Enumeration;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Process-local fixed-window limiter for Firebase ID-token exchange attempts.
 *
 * <p>The raw ID token is never retained: only its SHA-256 digest is used as a
 * key. This protects a single JVM instance from accidental replay storms, but
 * it is deliberately NOT distributed protection. A production-grade limit
 * across multiple instances requires shared infrastructure and remains a
 * separate dependency.
 */
@Component
public class FirebaseExchangeLimiter {
    private static final int DEFAULT_MAX_ATTEMPTS = 30;
    private static final Duration DEFAULT_WINDOW = Duration.ofMinutes(1);
    private static final int MAX_TRACKED_KEYS = 1000;

    private final int maxAttempts;
    private final long windowMillis;
    private final ConcurrentHashMap<String, Bucket> attempts = new ConcurrentHashMap<>();

    public FirebaseExchangeLimiter() {
        this(DEFAULT_MAX_ATTEMPTS, DEFAULT_WINDOW);
    }

    FirebaseExchangeLimiter(int maxAttempts, Duration window) {
        if (maxAttempts < 1) throw new IllegalArgumentException("maxAttempts must be positive");
        if (window == null || window.isZero() || window.isNegative()) {
            throw new IllegalArgumentException("window must be positive");
        }
        this.maxAttempts = maxAttempts;
        this.windowMillis = window.toMillis();
    }

    public void check(String idToken) {
        long now = System.currentTimeMillis();
        prune(now);
        String key = Crypto.sha256(idToken == null ? "" : idToken);
        final int count = attempts.compute(key, (ignored, current) -> {
            if (current == null || now - current.startedAt >= windowMillis) {
                return new Bucket(now, 1);
            }
            return new Bucket(current.startedAt, current.count + 1);
        }).count;

        if (count > maxAttempts) {
            throw new ApiException(429, "FIREBASE_EXCHANGE_TOO_MANY",
                    "Too many sign-in attempts. Please wait a moment and try again.");
        }
    }

    private void prune(long now) {
        if (attempts.size() < MAX_TRACKED_KEYS) return;
        Enumeration<String> keys = attempts.keys();
        while (keys.hasMoreElements()) {
            String key = keys.nextElement();
            Bucket bucket = attempts.get(key);
            if (bucket != null && now - bucket.startedAt >= windowMillis) {
                attempts.remove(key);
            }
        }
    }

    private record Bucket(long startedAt, int count) {
    }
}
