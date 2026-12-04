package com.vpnexues.partner.security;

import com.vpnexues.partner.config.AppProperties;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Date;

@Service
public class JwtService {
    private final SecretKey key;
    private final long accessTtlSeconds;
    private static final long ADMIN_TTL_SECONDS = 3600;

    public JwtService(AppProperties props) {
        byte[] raw = props.jwtSecret().getBytes(StandardCharsets.UTF_8);
        if (raw.length < 32) {
            try {
                raw = MessageDigest.getInstance("SHA-256").digest(raw);
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        }
        this.key = Keys.hmacShaKeyFor(raw);
        this.accessTtlSeconds = props.accessTokenTtlSeconds();
    }

    public String issueAccess(String partnerId) {
        return issueAccess(partnerId, null);
    }

    public String issueAccess(String partnerId, String sessionId) {
        Date now = new Date();
        var builder = Jwts.builder()
                .subject(partnerId)
                .claim("typ", "access")
                .issuedAt(now)
                .expiration(new Date(now.getTime() + accessTtlSeconds * 1000));
        if (sessionId != null && !sessionId.isBlank()) {
            builder.claim("sid", sessionId);
        }
        return builder.signWith(key).compact();
    }

    public String issueAdmin(String adminId, String role) {
        return issueAdmin(adminId, role, new Date());
    }

    /**
     * Issues an admin token at the database revocation boundary recorded during
     * login, so the login's own updated_at trigger does not immediately revoke it.
     */
    public String issueAdmin(String adminId, String role, Date issuedAt) {
        // JWT NumericDate is encoded at whole-second precision. Round up so the
        // token is never considered older than the DB update that created it.
        long issuedAtSeconds = Math.floorDiv(issuedAt.getTime() + 999, 1000) * 1000;
        Date now = new Date(issuedAtSeconds);
        return Jwts.builder()
                .subject(adminId)
                .claim("typ", "admin")
                .claim("role", role)
                .issuedAt(now)
                .expiration(new Date(Math.max(System.currentTimeMillis(), now.getTime()) + ADMIN_TTL_SECONDS * 1000))
                .signWith(key)
                .compact();
    }

    public long adminTtlSeconds() {
        return ADMIN_TTL_SECONDS;
    }

    public Claims parse(String token) {
        return Jwts.parser().verifyWith(key).build().parseSignedClaims(token).getPayload();
    }

    public long accessTtlSeconds() {
        return accessTtlSeconds;
    }
}
