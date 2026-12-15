package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.common.Json;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.security.CurrentUser;
import com.vpnexues.partner.security.JwtService;
import com.vpnexues.partner.web.dto.Dtos;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class AuthService {
    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final Set<String> VEHICLES = Set.of("motorbike", "scooter", "electric_scooter", "bicycle");

    private final Db db;
    private final JwtService jwt;
    private final CurrentUser current;
    private final AppProperties props;
    private final PasswordEncoder encoder;
    private final FirebaseAuth firebaseAuth;
    private final String dummyHash;

    public AuthService(Db db, JwtService jwt, CurrentUser current, AppProperties props,
                       PasswordEncoder encoder, FirebaseAuth firebaseAuth) {
        this.db = db;
        this.jwt = jwt;
        this.current = current;
        this.props = props;
        this.encoder = encoder;
        this.firebaseAuth = firebaseAuth;
        this.dummyHash = encoder.encode("timing-equaliser");
    }

    // ---------------- helpers ----------------

    public static String normalizePhone(String raw) {
        if (raw == null) {
            throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number with country code");
        }
        String phone = raw.trim().replaceAll("[\\s-()]", "");
        if (phone.startsWith("00")) phone = "+" + phone.substring(2);
        // Legacy India-only local numbers are normalized to E.164.
        if (phone.matches("^[6-9]\\d{9}$")) phone = "+91" + phone;
        if (phone.matches("^0[6-9]\\d{9}$")) phone = "+91" + phone.substring(1);
        if (!phone.matches("^\\+[1-9]\\d{7,14}$")) {
            throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number with country code");
        }
        return phone;
    }

    public static void validatePassword(String pw) {
        if (pw == null || pw.length() < 8 || pw.length() > 72) {
            throw ApiException.badRequest("WEAK_PASSWORD", "Password must be 8-72 characters");
        }
        if (!(pw.matches(".*[A-Z].*") && pw.matches(".*\\d.*") && pw.matches(".*[^A-Za-z0-9].*"))) {
            throw ApiException.badRequest("WEAK_PASSWORD", "Password needs an uppercase letter, a number and a symbol");
        }
    }

    private FirebaseToken verifyFirebasePhoneToken(String idToken, String expectedPhoneRaw) {
        if (idToken == null || idToken.isBlank()) {
            throw ApiException.badRequest("INVALID_FIREBASE_TOKEN", "Phone verification is required");
        }
        final FirebaseToken decoded;
        try {
            decoded = firebaseAuth.verifyIdToken(idToken);
        } catch (FirebaseAuthException | IllegalArgumentException e) {
            log.warn("Firebase ID token verification failed: {}", e.getClass().getSimpleName());
            throw ApiException.unauthorized("Phone verification failed. Please verify your number again.");
        }

        Object firebaseClaim = decoded.getClaims().get("firebase");
        if (!(firebaseClaim instanceof Map<?, ?> firebaseDetails)
                || !"phone".equals(firebaseDetails.get("sign_in_provider"))) {
            throw ApiException.unauthorized("Please verify your phone number with SMS OTP");
        }

        Object phoneClaim = decoded.getClaims().get("phone_number");
        if (!(phoneClaim instanceof String verifiedPhoneValue) || verifiedPhoneValue.isBlank()) {
            throw ApiException.unauthorized("Verified phone number is missing. Please verify again.");
        }

        String verifiedPhone = normalizePhone(verifiedPhoneValue);
        String expectedPhone = normalizePhone(expectedPhoneRaw);
        if (!verifiedPhone.equals(expectedPhone)) {
            throw ApiException.unauthorized("Verified phone number does not match the entered phone number");
        }
        return decoded;
    }

    public Map<String, Object> issueTokens(String partnerId) {
        String refreshToken = Crypto.opaqueToken();
        db.update("INSERT INTO sessions (partner_id, refresh_token_hash, expires_at) VALUES (?, ?, now() + make_interval(days => ?))",
                partnerId, Crypto.sha256(refreshToken), props.refreshTokenTtlDays());
        String accessToken = jwt.issueAccess(partnerId);
        return Json.map(
                "accessToken", accessToken,
                "refreshToken", refreshToken,
                "tokenType", "Bearer",
                "expiresIn", props.accessTokenTtlSeconds());
    }

    private void validateSignup(String fullName, String vehicleType, Boolean acceptedTerms) {
        if (fullName == null || fullName.trim().length() < 2 || fullName.trim().length() > 80) {
            throw ApiException.badRequest("INVALID_NAME", "Enter your full name");
        }
        if (!VEHICLES.contains(vehicleType)) {
            throw ApiException.badRequest("INVALID_VEHICLE", "Choose a valid vehicle type");
        }
        if (!Boolean.TRUE.equals(acceptedTerms)) {
            throw ApiException.badRequest("TERMS_REQUIRED", "You must accept the partner terms");
        }
    }

    private Map<String, Object> createPartner(String fullName, String verifiedPhone, int cityId, String vehicleType, String referralCode) {
        if (db.one("SELECT 1 FROM partners WHERE phone = ?", verifiedPhone) != null) {
            throw ApiException.conflict("PHONE_TAKEN", "This number already has an account. Log in instead");
        }
        if (db.one("SELECT 1 FROM cities WHERE id = ? AND is_active", cityId) == null) {
            throw ApiException.badRequest("CITY_UNAVAILABLE", "We are not in this city yet");
        }

        String referredById = null;
        if (referralCode != null && !referralCode.isBlank()) {
            Map<String, Object> referrer = db.one("SELECT id FROM partners WHERE upper(referral_code) = upper(?)", referralCode.trim());
            if (referrer != null) referredById = String.valueOf(referrer.get("id"));
        }

        Map<String, Object> hub = db.one("SELECT id FROM hubs WHERE city_id = ? AND is_active ORDER BY created_at LIMIT 1", cityId);
        String hubId = hub == null ? null : String.valueOf(hub.get("id"));

        String letters = fullName.replaceAll("[^A-Za-z]", "");
        if (letters.length() < 2) letters = "VPNP";
        String referral = letters.substring(0, Math.min(4, letters.length())).toUpperCase()
                + "-" + UUID.randomUUID().toString().replace("-", "").substring(0, 6).toUpperCase();

        Map<String, Object> partner = db.one(
                "INSERT INTO partners (partner_code, full_name, phone, phone_verified_at, city_id, hub_id, vehicle_type, referral_code, referred_by_id) "
                        + "VALUES ('VPN-P-' || nextval('partner_code_seq'), ?, ?, now(), ?, ?, ?::vehicle_type, ?, ?) "
                        + "RETURNING id, partner_code",
                fullName.trim(), verifiedPhone, cityId, hubId, vehicleType, referral, referredById);
        db.update("INSERT INTO partner_settings (partner_id) VALUES (?)", partner.get("id"));

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("partnerId", partner.get("id"));
        out.put("partnerCode", partner.get("partnerCode"));
        out.putAll(issueTokens(String.valueOf(partner.get("id"))));
        out.put("next", "set_password");
        return out;
    }

    // ---------------- sign-up (Firebase SMS OTP only) ----------------

    public Map<String, Object> firebaseSignup(Dtos.FirebaseSignup b) {
        verifyFirebasePhoneToken(b.idToken(), b.phone());
        String verifiedPhone = normalizePhone(b.phone());
        String fullName = b.fullName().trim();
        validateSignup(fullName, b.vehicleType(), b.acceptedTerms());
        return db.inTx(() -> createPartner(fullName, verifiedPhone, b.cityId(), b.vehicleType(), b.referralCode()));
    }

    // ---------------- login ----------------

    public Map<String, Object> login(Dtos.LoginBody b) {
        String phone = normalizePhone(b.phone());
        Map<String, Object> p = db.one("SELECT id, password_hash, status FROM partners WHERE phone = ?", phone);
        String hash = p == null || p.get("passwordHash") == null ? dummyHash : String.valueOf(p.get("passwordHash"));
        boolean ok = encoder.matches(b.password() == null ? "" : b.password(), hash);
        if (p == null || !ok) {
            throw new ApiException(401, "BAD_CREDENTIALS", "Phone number or password is incorrect");
        }
        String status = String.valueOf(p.get("status"));
        if ("suspended".equals(status) || "deactivated".equals(status)) {
            throw ApiException.forbidden("ACCOUNT_BLOCKED", "Your account is not active. Contact support");
        }
        return issueTokens(String.valueOf(p.get("id")));
    }

    public Map<String, Object> firebaseLogin(Dtos.FirebaseLogin b) {
        verifyFirebasePhoneToken(b.idToken(), b.phone());
        String verifiedPhone = normalizePhone(b.phone());
        Map<String, Object> p = db.one("SELECT id, status FROM partners WHERE phone = ?", verifiedPhone);
        if (p == null) {
            throw ApiException.notFound("No account found for this phone number. Please sign up first.");
        }
        String status = String.valueOf(p.get("status"));
        if ("suspended".equals(status) || "deactivated".equals(status)) {
            throw ApiException.forbidden("ACCOUNT_BLOCKED", "Your account is not active. Contact support");
        }
        return issueTokens(String.valueOf(p.get("id")));
    }

    // ---------------- password ----------------

    public Map<String, Object> setPassword(Dtos.PasswordBody b) {
        validatePassword(b.password());
        db.update("UPDATE partners SET password_hash = ? WHERE id = ?", encoder.encode(b.password()), current.partnerId());
        return Json.map("ok", true);
    }

    public Map<String, Object> firebasePasswordReset(Dtos.FirebasePasswordReset b) {
        verifyFirebasePhoneToken(b.idToken(), b.phone());
        validatePassword(b.password());
        String verifiedPhone = normalizePhone(b.phone());
        String hash = encoder.encode(b.password());
        return db.inTx(() -> {
            Map<String, Object> p = db.one("UPDATE partners SET password_hash = ? WHERE phone = ? RETURNING id", hash, verifiedPhone);
            if (p == null) {
                throw ApiException.notFound("No account found for this phone number.");
            }
            db.update("UPDATE sessions SET revoked_at = now() WHERE partner_id = ? AND revoked_at IS NULL", p.get("id"));
            return Json.map("ok", true);
        });
    }

    // ---------------- session ----------------

    public Map<String, Object> refresh(Dtos.RefreshBody b) {
        if (b.refreshToken() == null || b.refreshToken().isBlank()) {
            throw ApiException.unauthorized("Sign in again to continue");
        }
        Map<String, Object> out = db.inTx(() -> {
            Map<String, Object> s = db.one(
                    "SELECT id, partner_id, revoked_at IS NOT NULL AS revoked, expires_at < now() AS expired FROM sessions " +
                            "WHERE refresh_token_hash = ? FOR UPDATE",
                    Crypto.sha256(b.refreshToken()));
            if (s == null) throw ApiException.unauthorized("Sign in again to continue");
            if (Boolean.TRUE.equals(s.get("revoked"))) {
                db.update("UPDATE sessions SET revoked_at = now() WHERE partner_id = ? AND revoked_at IS NULL", s.get("partnerId"));
                return null;
            }
            if (Boolean.TRUE.equals(s.get("expired"))) throw ApiException.unauthorized("Session expired. Sign in again");
            db.update("UPDATE sessions SET revoked_at = now(), last_used_at = now() WHERE id = ?", s.get("id"));
            return issueTokens(String.valueOf(s.get("partnerId")));
        });
        if (out == null) throw ApiException.unauthorized("Sign in again to continue");
        return out;
    }

    public Map<String, Object> logout(Dtos.RefreshBody b) {
        if (b.refreshToken() == null || b.refreshToken().isBlank()) {
            return Json.map("ok", true);
        }
        db.update("UPDATE sessions SET revoked_at = now() WHERE refresh_token_hash = ? AND revoked_at IS NULL",
                Crypto.sha256(b.refreshToken()));
        return Json.map("ok", true);
    }
}
