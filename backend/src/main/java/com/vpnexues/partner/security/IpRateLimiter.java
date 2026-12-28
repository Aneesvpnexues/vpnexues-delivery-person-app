package com.vpnexues.partner.security;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import org.springframework.stereotype.Component;

import java.util.Enumeration;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Process-local fixed-window throttling for public credential endpoints.
 * Production deployments with multiple API instances must also enforce these
 * limits at a shared gateway or with a distributed store.
 */
@Component
public class IpRateLimiter {
    private static final int MAX_KEYS = 20_000;
    private final ConcurrentHashMap<String, Bucket> buckets = new ConcurrentHashMap<>();
    private final AtomicInteger cleanupCounter = new AtomicInteger();

    public void check(String scope, String clientIp, int maxRequests, int windowSeconds,
                      String errorCode, String message) {
        if (clientIp == null || clientIp.isBlank()) return;

        String key = Crypto.sha256(scope + ":" + clientIp.trim());
        long now = System.currentTimeMillis();
        Bucket bucket = buckets.compute(key, (ignored, current) ->
                current == null || now - current.startedAt() >= windowSeconds * 1000L
                        ? new Bucket(now, 1)
                        : new Bucket(current.startedAt(), current.count() + 1));
        if ((cleanupCounter.incrementAndGet() & 255) == 0 || buckets.size() > MAX_KEYS) prune(now, windowSeconds);
        int count = bucket.count();
        if (count > maxRequests) {
            throw new ApiException(429, errorCode, message);
        }
    }

    private void prune(long now, int windowSeconds) {
        Enumeration<String> keys = buckets.keys();
        while (keys.hasMoreElements()) {
            String key = keys.nextElement();
            Bucket bucket = buckets.get(key);
            if (bucket != null && now - bucket.startedAt() >= windowSeconds * 1000L) {
                buckets.remove(key, bucket);
            }
        }
    }

    private record Bucket(long startedAt, int count) {}
}
