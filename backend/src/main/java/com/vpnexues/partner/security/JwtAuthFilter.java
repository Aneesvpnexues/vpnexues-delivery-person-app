package com.vpnexues.partner.security;

import com.vpnexues.partner.common.Db;
import io.jsonwebtoken.Claims;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;

@Component
public class JwtAuthFilter extends OncePerRequestFilter {
    private final JwtService jwt;
    private final Db db;

    public JwtAuthFilter(JwtService jwt, Db db) {
        this.jwt = jwt;
        this.db = db;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String header = request.getHeader("Authorization");
        if (header != null && header.startsWith("Bearer ") && SecurityContextHolder.getContext().getAuthentication() == null) {
            String token = header.substring(7).trim();
            Claims claims;
            try {
                claims = jwt.parse(token);
            } catch (Exception ignored) {
                // Invalid/expired token: leave the context empty; protected routes return 401.
                chain.doFilter(request, response);
                return;
            }

            try {
                String type = claims.get("typ", String.class);
                String subject = claims.getSubject();
                String role = null;
                List<SimpleGrantedAuthority> authorities = new ArrayList<>();
                if ("admin".equals(type)) {
                    long issuedAt = claims.getIssuedAt() == null ? 0 : claims.getIssuedAt().getTime();
                    // JWT iat has millisecond precision; PostgreSQL timestamptz may retain
                    // microseconds. Compare in epoch milliseconds to avoid rejecting a token
                    // issued from the exact timestamp written by the login update.
                    var admin = db.one("SELECT role FROM admin_users WHERE id = ? AND is_active " +
                                    "AND floor(extract(epoch FROM updated_at) * 1000) <= ?",
                            subject, issuedAt);
                    if (admin != null) {
                        role = String.valueOf(admin.get("role"));
                        authorities.add(new SimpleGrantedAuthority("ROLE_ADMIN"));
                        authorities.add(new SimpleGrantedAuthority("ROLE_" + role.toUpperCase()));
                    }
                } else if ("access".equals(type)) {
                    String sessionId = claims.get("sid", String.class);
                    var partner = sessionId == null
                            // Compatibility for access tokens issued before sid was added. They remain
                            // bounded by their existing short JWT expiry and disappear after max TTL.
                            ? db.one("SELECT status::text AS status FROM partners WHERE id = ?", subject)
                            : db.one("SELECT p.status::text AS status FROM sessions s " +
                                    "JOIN partners p ON p.id = s.partner_id " +
                                    "WHERE s.id = ? AND s.partner_id = ? AND s.revoked_at IS NULL " +
                                    "AND s.expires_at > now()", sessionId, subject);
                    if (partner != null
                            && !Set.of("suspended", "deactivated").contains(String.valueOf(partner.get("status")))) {
                        authorities.add(new SimpleGrantedAuthority("ROLE_PARTNER"));
                    }
                }
                if (!authorities.isEmpty()) {
                    AuthPrincipal principal = new AuthPrincipal(subject, type, role);
                    UsernamePasswordAuthenticationToken auth =
                            new UsernamePasswordAuthenticationToken(principal, null, authorities);
                    SecurityContextHolder.getContext().setAuthentication(auth);
                }
            } catch (RuntimeException unavailable) {
                response.setStatus(HttpServletResponse.SC_SERVICE_UNAVAILABLE);
                response.setContentType("application/json");
                response.getWriter().write("{\"error\":{\"code\":\"AUTH_BACKEND_UNAVAILABLE\",\"message\":\"Authentication is temporarily unavailable\"}}");
                return;
            }
        }
        chain.doFilter(request, response);
    }
}
