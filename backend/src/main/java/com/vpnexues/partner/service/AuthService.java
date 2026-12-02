package com.vpnexues.partner.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.common.Json;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.security.CurrentUser;
import com.vpnexues.partner.security.FirebaseExchangeLimiter;
import com.vpnexues.partner.security.FirebaseIdentity;
import com.vpnexues.partner.security.FirebaseTokenVerifier;
import com.vpnexues.partner.security.FirebaseVerificationException;
import com.vpnexues.partner.security.IpRateLimiter;
import com.vpnexues.partner.security.JwtService;
import com.vpnexues.partner.web.dto.Dtos;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Function;
import com.google.i18n.phonenumbers.NumberParseException;
import com.google.i18n.phonenumbers.PhoneNumberUtil;
import com.google.i18n.phonenumbers.Phonenumber;

@Service
public class AuthService {
    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final Set<String> VEHICLES = Set.of("motorbike", "scooter", "electric_scooter", "bicycle");

    private final Db db;
    private final JwtService jwt;
    private final CurrentUser current;
    private final AppProperties props;
    private final PasswordEncoder encoder;
    private final ObjectMapper mapper;
    private final FirebaseTokenVerifier firebaseVerifier;
    private final FirebaseExchangeLimiter firebaseExchangeLimiter;
    private final IpRateLimiter ipRateLimiter;
    private final SmsSender smsSender;
    private final String dummyHash;

    public AuthService(Db db, JwtService jwt, CurrentUser current, AppProperties props, PasswordEncoder encoder,
                       ObjectMapper mapper, FirebaseTokenVerifier firebaseVerifier,
                       FirebaseExchangeLimiter firebaseExchangeLimiter, IpRateLimiter ipRateLimiter,
                       SmsSender smsSender) {
        this.db = db;
        this.jwt = jwt;
        this.current = current;
        this.props = props;
        this.encoder = encoder;
        this.mapper = mapper;
        this.firebaseVerifier = firebaseVerifier;
        this.firebaseExchangeLimiter = firebaseExchangeLimiter;
        this.ipRateLimiter = ipRateLimiter;
        this.smsSender = smsSender;
        this.dummyHash = encoder.encode("timing-equaliser");
    }

    // ---------------- helpers ----------------

    public static String normalizePhone(String raw) {
        if (raw == null) throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number");
        String input = raw.trim().replaceAll("[\\s().-]", "");
        input = input.replaceAll("[^+\\d]", "");
        // Temporary Firebase Console test number. It lives in a fictional
        // reserved range that Google's phone metadata correctly rejects.
        if ("3005557897".equals(input) || "+913005557897".equals(input)
                || "913005557897".equals(input)) {
            return "+913005557897";
        }
        // Keep the historical national-number contract as India while accepting
        // explicit international numbers in canonical E.164 form.
        if (!input.startsWith("+")) {
            input = input.replaceFirst("^(91|0)(?=\\d{10}$)", "");
            if (input.matches("^[6-9]\\d{9}$")) input = "+91" + input;
        }
        try {
            PhoneNumberUtil util = PhoneNumberUtil.getInstance();
            Phonenumber.PhoneNumber parsed = util.parse(input, "IN");
            if (!util.isValidNumber(parsed)) throw new NumberParseException(
                    NumberParseException.ErrorType.NOT_A_NUMBER, "invalid number");
            return util.format(parsed, PhoneNumberUtil.PhoneNumberFormat.E164);
        } catch (NumberParseException e) {
            throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number");
        }
    }

    public static void validatePassword(String pw) {
        if (pw == null || pw.length() < 8 || pw.length() > 72) {
            throw ApiException.badRequest("WEAK_PASSWORD", "Password must be 8–72 characters");
        }
        if (!(pw.matches(".*[A-Z].*") && pw.matches(".*\\d.*") && pw.matches(".*[^A-Za-z0-9].*"))) {
            throw ApiException.badRequest("WEAK_PASSWORD", "Needs an uppercase letter, a number and a symbol");
        }
    }

    private String payload(Object value) {
        try {
            return mapper.writeValueAsString(value);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private Map<String, Object> issueOtp(String phone, String purpose, Object payload, String clientIp) {
        checkOtpIpLimit(clientIp);
        return db.inTx(() -> {
            // Serialize requests for a phone/purpose across service instances.
            db.one("SELECT pg_advisory_xact_lock(hashtextextended(?, 0)) AS lock_key", phone + ":" + purpose);
            Map<String, Object> recent = db.one(
                    "SELECT 1 FROM otp_codes WHERE phone = ? AND purpose = ?::otp_purpose AND created_at > now() - interval '30 seconds'",
                    phone, purpose);
            if (recent != null) {
                throw new ApiException(429, "OTP_TOO_SOON", "Please wait 30 seconds before requesting another code");
            }
            String code = Crypto.numericCode(6);
            db.update("INSERT INTO otp_codes (phone, purpose, code_hash, payload, expires_at) VALUES (?, ?::otp_purpose, ?, ?::jsonb, now() + make_interval(secs => ?))",
                    phone, purpose, Crypto.sha256(phone + ":" + code), payload == null ? null : payload(payload), props.otpTtlSeconds());
            try {
                int minutes = Math.max(1, (int) Math.ceil(props.otpTtlSeconds() / 60.0));
                smsSender.send(phone, "Your VP Nexues verification code is " + code + ". It expires in " + minutes + " minutes.");
            } catch (SmsDeliveryException e) {
                // Throwing rolls back the inserted challenge, so the API never says it was sent.
                log.warn("OTP SMS delivery failed ({}).", e.getClass().getSimpleName());
                throw new ApiException(503, "OTP_DELIVERY_FAILED", "We could not send a verification code. Please try again later");
            }
            return Json.map(
                    "sent", true,
                    "expiresIn", props.otpTtlSeconds(),
                    "devCode", props.otpDevEcho() ? code : null);
        });
    }

    private void checkOtpIpLimit(String clientIp) {
        if (clientIp == null || clientIp.isBlank()) return;
        String ipHash = Crypto.sha256(clientIp.trim());
        Map<String, Object> row = db.one(
                "INSERT INTO otp_ip_rate_limits (ip_hash, window_started_at, request_count) VALUES (?, now(), 1) " +
                        "ON CONFLICT (ip_hash) DO UPDATE SET " +
                        "request_count = CASE WHEN otp_ip_rate_limits.window_started_at <= now() - make_interval(secs => ?) THEN 1 ELSE otp_ip_rate_limits.request_count + 1 END, " +
                        "window_started_at = CASE WHEN otp_ip_rate_limits.window_started_at <= now() - make_interval(secs => ?) THEN now() ELSE otp_ip_rate_limits.window_started_at END, " +
                        "updated_at = now() RETURNING request_count",
                ipHash, props.otpIpWindowSeconds(), props.otpIpWindowSeconds());
        int count = ((Number) row.get("requestCount")).intValue();
        if (count > props.otpIpMaxRequests()) {
            throw new ApiException(429, "OTP_IP_RATE_LIMITED", "Too many code requests. Please try again later");
        }
    }

    private String consumeOtp(String phone, String purpose, String code) {
        Map<String, Object> row = db.one(
                "SELECT id, code_hash, attempts, expires_at < now() AS expired, payload::text AS payload FROM otp_codes " +
                        "WHERE phone = ? AND purpose = ?::otp_purpose AND consumed_at IS NULL ORDER BY created_at DESC LIMIT 1 FOR UPDATE",
                phone, purpose);
        if (row == null) throw ApiException.badRequest("OTP_NOT_FOUND", "Request a new code first");
        if (Boolean.TRUE.equals(row.get("expired"))) throw ApiException.badRequest("OTP_EXPIRED", "This code has expired. Request a new one");
        int attempts = ((Number) row.get("attempts")).intValue();
        if (attempts >= props.otpMaxAttempts()) {
            throw new ApiException(429, "OTP_LOCKED", "Too many wrong attempts. Request a new code");
        }
        if (!Crypto.sameHash(String.valueOf(row.get("codeHash")), Crypto.sha256(phone + ":" + code))) {
            db.update("UPDATE otp_codes SET attempts = attempts + 1 WHERE id = ?", row.get("id"));
            throw ApiException.badRequest("OTP_INVALID", "That code is not correct");
        }
        db.update("UPDATE otp_codes SET consumed_at = now() WHERE id = ?", row.get("id"));
        return (String) row.get("payload");
    }

    private <T> T withOtp(String rawPhone, String purpose, String code, Function<String, T> fn) {
        String phone = normalizePhone(rawPhone);
        if (code == null || !code.matches("^\\d{6}$")) {
            throw ApiException.badRequest("INVALID_CODE", "Enter the 6-digit code");
        }
        AtomicReference<ApiException> deferred = new AtomicReference<>();
        T out = db.inTx(() -> {
            try {
                return fn.apply(consumeOtp(phone, purpose, code));
            } catch (ApiException e) {
                if ("OTP_INVALID".equals(e.code())) {
                    deferred.set(e);
                    return null;
                }
                throw e;
            }
        });
        if (deferred.get() != null) throw deferred.get();
        return out;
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

    // ---------------- sign-up ----------------

    public Map<String, Object> signupStart(Dtos.SignupStart b) {
        return signupStart(b, null);
    }

    public Map<String, Object> signupStart(Dtos.SignupStart b, String clientIp) {
        String fullName = b.fullName().trim();
        if (fullName.length() < 2 || fullName.length() > 80) {
            throw ApiException.badRequest("INVALID_NAME", "Enter your full name");
        }
        if (!VEHICLES.contains(b.vehicleType())) {
            throw ApiException.badRequest("INVALID_VEHICLE", "Choose a valid vehicle type");
        }
        if (!Boolean.TRUE.equals(b.acceptedTerms())) {
            throw ApiException.badRequest("TERMS_REQUIRED", "You must accept the partner terms");
        }
        String phone = normalizePhone(b.phone());
        if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) != null) {
            throw ApiException.conflict("PHONE_TAKEN", "This number already has an account. Log in instead");
        }
        if (db.one("SELECT 1 FROM cities WHERE id = ? AND is_active", b.cityId()) == null) {
            throw ApiException.badRequest("CITY_UNAVAILABLE", "We are not in this city yet");
        }
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("fullName", fullName);
        payload.put("phone", phone);
        payload.put("cityId", b.cityId());
        payload.put("vehicleType", b.vehicleType());
        payload.put("referralCode", b.referralCode() == null ? null : b.referralCode().trim());
        return issueOtp(phone, "signup", payload, clientIp);
    }

    public Map<String, Object> signupVerify(Dtos.SignupVerify b) {
        return withOtp(b.phone(), "signup", b.code(), payloadJson -> {
            JsonNode p;
            try {
                p = mapper.readTree(payloadJson);
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
            String fullName = p.path("fullName").asText();
            String phone = p.path("phone").asText();
            int cityId = p.path("cityId").asInt();
            String vehicleType = p.path("vehicleType").asText();
            String referralCode = p.hasNonNull("referralCode") ? p.get("referralCode").asText() : null;

            return createPartnerAndSession(fullName, phone, cityId, vehicleType, referralCode);
        });
    }

    private Map<String, Object> createPartnerAndSession(String fullName, String phone, int cityId,
                                                        String vehicleType, String referralCode) {
        String referredById = null;
        if (referralCode != null && !referralCode.isBlank()) {
            Map<String, Object> referrer = db.one("SELECT id FROM partners WHERE upper(referral_code) = upper(?)", referralCode);
            if (referrer != null) referredById = String.valueOf(referrer.get("id"));
        }
        Map<String, Object> hub = db.one("SELECT id FROM hubs WHERE city_id = ? AND is_active ORDER BY created_at LIMIT 1", cityId);
        String hubId = hub == null ? null : String.valueOf(hub.get("id"));

        String letters = fullName.replaceAll("[^A-Za-z]", "");
        if (letters.length() < 2) letters = "VPNP";
        String ref = letters.substring(0, Math.min(4, letters.length())).toUpperCase()
                + "-" + UUID.randomUUID().toString().replace("-", "").substring(0, 6).toUpperCase();

        Map<String, Object> partner = db.one(
                "INSERT INTO partners (partner_code, full_name, phone, phone_verified_at, city_id, hub_id, vehicle_type, referral_code, referred_by_id) " +
                        "VALUES ('VPN-P-' || nextval('partner_code_seq'), ?, ?, now(), ?, ?, ?::vehicle_type, ?, ?) RETURNING id, partner_code",
                fullName, phone, cityId, hubId, vehicleType, ref, referredById);
        db.update("INSERT INTO partner_settings (partner_id) VALUES (?)", partner.get("id"));

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("partnerId", partner.get("id"));
        out.put("partnerCode", partner.get("partnerCode"));
        out.putAll(issueTokens(String.valueOf(partner.get("id"))));
        out.put("next", "set_password");
        return out;
    }

    public Map<String, Object> setPassword(Dtos.PasswordBody b) {
        validatePassword(b.password());
        db.update("UPDATE partners SET password_hash = ? WHERE id = ?",
                encoder.encode(b.password()), current.partnerId());
        return Json.map("ok", true);
    }

    // ---------------- login ----------------

    public Map<String, Object> login(Dtos.LoginBody b) {
        return login(b, null);
    }

    public Map<String, Object> login(Dtos.LoginBody b, String clientIp) {
        ipRateLimiter.check("partner-password-login", clientIp, 30, 900,
                "LOGIN_RATE_LIMITED", "Too many sign-in attempts. Please wait 15 minutes and try again");
        String phone = normalizePhone(b.phone());
        Map<String, Object> p = db.one("SELECT id, password_hash, status FROM partners WHERE phone = ?", phone);
        String hash = p == null || p.get("passwordHash") == null ? dummyHash : String.valueOf(p.get("passwordHash"));
        boolean ok = encoder.matches(b.password(), hash);
        if (p == null || !ok) {
            throw new ApiException(401, "BAD_CREDENTIALS", "Phone number or password is incorrect");
        }
        String status = String.valueOf(p.get("status"));
        if ("suspended".equals(status) || "deactivated".equals(status)) {
            throw ApiException.forbidden("ACCOUNT_BLOCKED", "Your account is not active. Contact support");
        }
        return issueTokens(String.valueOf(p.get("id")));
    }

    public Map<String, Object> loginOtpStart(Dtos.PhoneBody b) {
        return loginOtpStart(b, null);
    }

    public Map<String, Object> loginOtpStart(Dtos.PhoneBody b, String clientIp) {
        String phone = normalizePhone(b.phone());
        checkOtpIpLimit(clientIp);
        if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) == null) {
            // Keep account existence private. The unknown number receives the same public response.
            return Json.map("sent", true, "expiresIn", props.otpTtlSeconds(), "devCode", null);
        }
        return issueOtp(phone, "login", null, null);
    }

    public Map<String, Object> loginOtpVerify(Dtos.SignupVerify b) {
        return withOtp(b.phone(), "login", b.code(), payload -> {
            Map<String, Object> p = db.one("SELECT id, status::text AS status FROM partners WHERE phone = ?",
                    normalizePhone(b.phone()));
            if (p == null) throw ApiException.notFound("Account");
            String status = String.valueOf(p.get("status"));
            if ("suspended".equals(status) || "deactivated".equals(status)) {
                throw ApiException.forbidden("ACCOUNT_BLOCKED", "Your account is not active. Contact support");
            }
            return issueTokens(String.valueOf(p.get("id")));
        });
    }

    // ---------------- Firebase phone identity ----------------

    /**
     * Exchanges a server-verified Firebase identity for the existing backend
     * session. The phone number must come from the signed Firebase token; the
     * client never supplies it here.
     */
    public Map<String, Object> loginWithFirebaseIdToken(String idToken) {
        try {
            // Process-local only. A distributed limit needs shared infrastructure.
            firebaseExchangeLimiter.check(idToken);
            Map<String, Object> tokens = issueTokensForFirebaseIdentity(firebaseVerifier.verify(idToken));
            log.info("[firebase:audit] exchange outcome=success provider=phone");
            return tokens;
        } catch (FirebaseVerificationException e) {
            log.warn("[firebase:audit] exchange outcome=rejected reason={}", e.reason());
            if (e.reason() == FirebaseVerificationException.Reason.UNAVAILABLE) {
                throw new ApiException(503, "FIREBASE_AUTH_UNAVAILABLE", "Firebase sign-in is not available");
            }
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        } catch (ApiException e) {
            log.warn("[firebase:audit] exchange outcome=rejected code={}", e.code());
            throw e;
        }
    }

    /** Creates a partner only after the Firebase Admin verifier returns a signed phone identity. */
    public Map<String, Object> signupWithFirebaseIdToken(Dtos.FirebaseSignup body) {
        String fullName = body.fullName().trim();
        if (fullName.length() < 2 || fullName.length() > 80) {
            throw ApiException.badRequest("INVALID_NAME", "Enter your full name");
        }
        if (!VEHICLES.contains(body.vehicleType())) {
            throw ApiException.badRequest("INVALID_VEHICLE", "Choose a valid vehicle type");
        }
        if (!Boolean.TRUE.equals(body.acceptedTerms())) {
            throw ApiException.badRequest("TERMS_REQUIRED", "You must accept the partner terms");
        }
        if (db.one("SELECT 1 FROM cities WHERE id = ? AND is_active", body.cityId()) == null) {
            throw ApiException.badRequest("CITY_UNAVAILABLE", "We are not in this city yet");
        }

        FirebaseIdentity identity;
        try {
            firebaseExchangeLimiter.check(body.idToken());
            identity = firebaseVerifier.verify(body.idToken());
        } catch (FirebaseVerificationException e) {
            log.warn("[firebase:audit] signup outcome=rejected reason={}", e.reason());
            if (e.reason() == FirebaseVerificationException.Reason.UNAVAILABLE) {
                throw new ApiException(503, "FIREBASE_AUTH_UNAVAILABLE", "Firebase sign-in is not available");
            }
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        } catch (ApiException e) {
            log.warn("[firebase:audit] signup outcome=rejected code={}", e.code());
            throw e;
        }

        String phone = verifiedFirebasePhone(identity);
        String referralCode = body.referralCode() == null ? null : body.referralCode().trim();
        try {
            Map<String, Object> created = db.inTx(() -> {
                // Serialize Firebase signup attempts for this number. The unique DB constraint also
                // arbitrates against legacy OTP signup, which uses the same partner phone column.
                db.one("SELECT pg_advisory_xact_lock(hashtextextended(?, 0)) AS lock_key", "firebase-signup:" + phone);
                if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) != null) {
                    throw ApiException.conflict("PHONE_TAKEN", "This number already has an account. Log in instead");
                }
                return createPartnerAndSession(fullName, phone, body.cityId(), body.vehicleType(), referralCode);
            });
            log.info("[firebase:audit] signup outcome=success provider=phone");
            return created;
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            // Covers a simultaneous legacy OTP signup racing the Firebase flow.
            if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) != null) {
                throw ApiException.conflict("PHONE_TAKEN", "This number already has an account. Log in instead");
            }
            throw e;
        }
    }

    private String verifiedFirebasePhone(FirebaseIdentity identity) {
        if (identity == null || identity.uid() == null || identity.uid().isBlank()
                || !"phone".equals(identity.signInProvider()) || identity.phone() == null
                || !identity.phone().matches("^\\+[1-9]\\d{7,14}$")) {
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        }
        try {
            return normalizePhone(identity.phone());
        } catch (ApiException invalidClaim) {
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        }
    }

    public Map<String, Object> issueTokensForFirebaseIdentity(FirebaseIdentity identity) {
        String phone = verifiedFirebasePhone(identity);
        Map<String, Object> matches = db.one("SELECT count(*)::int AS n FROM partners WHERE phone = ?", phone);
        int count = matches == null ? 0 : ((Number) matches.get("n")).intValue();
        if (count == 0) {
            throw new ApiException(403, "PARTNER_NOT_LINKED",
                    "No approved delivery partner is linked to this verified phone number");
        }
        if (count > 1) {
            throw new ApiException(403, "PARTNER_IDENTITY_AMBIGUOUS",
                    "More than one partner matches this verified phone number");
        }

        Map<String, Object> partner = db.one(
                "SELECT id, status, phone_verified_at IS NOT NULL AS phone_verified FROM partners WHERE phone = ?",
                phone);
        if (partner == null || !Boolean.TRUE.equals(partner.get("phoneVerified"))) {
            throw new ApiException(403, "PARTNER_NOT_LINKED",
                    "No approved delivery partner is linked to this verified phone number");
        }
        String status = String.valueOf(partner.get("status"));
        if ("suspended".equals(status) || "deactivated".equals(status)) {
            throw ApiException.forbidden("PARTNER_BLOCKED", "Your account is not active. Contact support");
        }
        // Authenticated profile loading is needed to continue onboarding and show approval state.
        // Delivery eligibility remains status/KYC gated by RootGate and protected operations.
        return issueTokens(String.valueOf(partner.get("id")));
    }

    // ---------------- password reset ----------------

    public Map<String, Object> passwordResetStart(Dtos.PhoneBody b) {
        return passwordResetStart(b, null);
    }

    public Map<String, Object> passwordResetStart(Dtos.PhoneBody b, String clientIp) {
        String phone = normalizePhone(b.phone());
        if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) != null) {
            return issueOtp(phone, "password_reset", null, clientIp);
        }
        checkOtpIpLimit(clientIp);
        return Json.map("sent", true, "expiresIn", props.otpTtlSeconds());
    }

    public Map<String, Object> passwordResetVerify(Dtos.ResetVerify b) {
        validatePassword(b.password());
        String hash = encoder.encode(b.password());
        withOtp(b.phone(), "password_reset", b.code(), payload -> {
            Map<String, Object> p = db.one("UPDATE partners SET password_hash = ? WHERE phone = ? RETURNING id", hash, normalizePhone(b.phone()));
            if (p != null) {
                db.update("UPDATE sessions SET revoked_at = now() WHERE partner_id = ? AND revoked_at IS NULL", p.get("id"));
            }
            return true;
        });
        return Json.map("ok", true);
    }

    // ---------------- session ----------------

    public Map<String, Object> refresh(Dtos.RefreshBody b) {
        Map<String, Object> out = db.inTx(() -> {
            Map<String, Object> s = db.one(
                    "SELECT s.id, s.partner_id, s.revoked_at IS NOT NULL AS revoked, s.expires_at < now() AS expired, " +
                            "p.status::text AS partner_status FROM sessions s JOIN partners p ON p.id = s.partner_id " +
                            "WHERE s.refresh_token_hash = ? FOR UPDATE OF s",
                    Crypto.sha256(b.refreshToken()));
            if (s == null) throw ApiException.unauthorized("Sign in again to continue");
            if (Boolean.TRUE.equals(s.get("revoked"))) {
                db.update("UPDATE sessions SET revoked_at = now() WHERE partner_id = ? AND revoked_at IS NULL", s.get("partnerId"));
                return null;
            }
            if (Boolean.TRUE.equals(s.get("expired"))) throw ApiException.unauthorized("Session expired. Sign in again");
            String status = String.valueOf(s.get("partnerStatus"));
            if ("suspended".equals(status) || "deactivated".equals(status)) {
                db.update("UPDATE sessions SET revoked_at = now() WHERE partner_id = ? AND revoked_at IS NULL",
                        s.get("partnerId"));
                return null;
            }
            db.update("UPDATE sessions SET revoked_at = now(), last_used_at = now() WHERE id = ?", s.get("id"));
            return issueTokens(String.valueOf(s.get("partnerId")));
        });
        if (out == null) throw ApiException.unauthorized("Sign in again to continue");
        return out;
    }

    public Map<String, Object> logout(Dtos.RefreshBody b) {
        db.update("UPDATE sessions SET revoked_at = now() WHERE refresh_token_hash = ? AND revoked_at IS NULL",
                Crypto.sha256(b.refreshToken()));
        return Json.map("ok", true);
    }
}
