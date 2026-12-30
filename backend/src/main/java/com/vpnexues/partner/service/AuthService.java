package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.common.Json;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.config.FirebaseProperties;
import com.vpnexues.partner.security.FirebaseExchangeLimiter;
import com.vpnexues.partner.security.FirebaseIdentity;
import com.vpnexues.partner.security.FirebaseTokenVerifier;
import com.vpnexues.partner.security.FirebaseVerificationException;
import com.vpnexues.partner.security.JwtService;
import com.vpnexues.partner.web.dto.Dtos;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.util.Map;
import java.util.LinkedHashMap;
import java.util.Set;
import java.util.UUID;
import com.google.i18n.phonenumbers.NumberParseException;
import com.google.i18n.phonenumbers.PhoneNumberUtil;
import com.google.i18n.phonenumbers.Phonenumber;

@Service
public class AuthService {
    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final Set<String> VEHICLES = Set.of("motorbike", "scooter", "electric_scooter", "bicycle");

    private final Db db;
    private final JwtService jwt;
    private final AppProperties props;
    private final FirebaseTokenVerifier firebaseVerifier;
    private final FirebaseExchangeLimiter firebaseExchangeLimiter;

    public AuthService(Db db, JwtService jwt, AppProperties props,
                       FirebaseTokenVerifier firebaseVerifier,
                       FirebaseExchangeLimiter firebaseExchangeLimiter) {
        this.db = db;
        this.jwt = jwt;
        this.props = props;
        this.firebaseVerifier = firebaseVerifier;
        this.firebaseExchangeLimiter = firebaseExchangeLimiter;
    }

    // ---------------- helpers ----------------

    public static String normalizePhone(String raw) {
        return normalizePhone(raw, false, Set.of());
    }

    public static String normalizePhone(String raw, boolean allowTestPhoneNormalization) {
        return normalizePhone(raw, allowTestPhoneNormalization, Set.of());
    }

    public static String normalizePhone(String raw, boolean allowTestPhoneNormalization,
                                        Set<String> configuredTestPhoneNumbers) {
        if (raw == null) throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number");
        String input = raw.trim().replaceAll("[\\s().-]", "");
        if (!input.matches("^\\+?[0-9]+$")) {
            throw ApiException.badRequest("INVALID_PHONE", "Enter a valid international phone number");
        }
        // Fictional Firebase test numbers bypass only public numbering-plan
        // metadata, never Firebase token verification. Match a canonical E.164
        // value from the explicit local allowlist; retain legacy Indian input.
        if (allowTestPhoneNormalization && configuredTestPhoneNumbers != null) {
            String testCandidate = input.startsWith("+") ? input : "+91" + input.replaceFirst("^0", "");
            if (testCandidate.matches("^\\+[1-9]\\d{7,14}$")
                    && configuredTestPhoneNumbers.contains(testCandidate)) {
                return testCandidate;
            }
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

    private String normalizePhoneInput(String raw) {
        FirebaseProperties firebase = props.firebase();
        boolean enabled = firebase != null && firebase.allowTestPhoneNormalization();
        Set<String> allowlist = enabled
                ? parseTestPhoneAllowlist(firebase.testPhoneNumbers())
                : Set.of();
        return normalizePhone(raw, enabled, allowlist);
    }

    private static Set<String> parseTestPhoneAllowlist(String configured) {
        if (configured == null || configured.isBlank()) return Set.of();
        Set<String> numbers = new java.util.HashSet<>();
        for (String value : configured.split(",")) {
            String number = value.trim();
            if (!number.matches("^\\+[1-9]\\d{7,14}$")) {
                throw new IllegalStateException("Firebase test phone allowlist must contain canonical E.164 numbers");
            }
            numbers.add(number);
        }
        return Set.copyOf(numbers);
    }

    public Map<String, Object> issueTokens(String partnerId) {
        return issueTokens(partnerId, null);
    }

    private Map<String, Object> issueTokens(String partnerId, String familyId) {
        String refreshToken = Crypto.opaqueToken();
        String activeFamilyId = familyId == null ? UUID.randomUUID().toString() : familyId;
        Map<String, Object> session = db.one(
                "INSERT INTO sessions (partner_id, family_id, refresh_token_hash, expires_at) " +
                        "VALUES (?, ?::uuid, ?, now() + make_interval(days => ?)) RETURNING id",
                partnerId, activeFamilyId, Crypto.sha256(refreshToken), props.refreshTokenTtlDays());
        String sessionId = String.valueOf(session.get("id"));
        String accessToken = jwt.issueAccess(partnerId, sessionId);
        return Json.map(
                "accessToken", accessToken,
                "sessionId", sessionId,
                "refreshToken", refreshToken,
                "tokenType", "Bearer",
                "expiresIn", props.accessTokenTtlSeconds());
    }

    // ---------------- Firebase phone signup ----------------

    private Map<String, Object> createPartnerAndSession(String fullName, String phone, Integer cityId,
                                                        String vehicleType, String referralCode, String firebaseUid) {
        String referredById = null;
        if (referralCode != null && !referralCode.isBlank()) {
            Map<String, Object> referrer = db.one("SELECT id FROM partners WHERE upper(referral_code) = upper(?)", referralCode);
            if (referrer != null) referredById = String.valueOf(referrer.get("id"));
        }
        Map<String, Object> hub = cityId == null ? null : db.one(
                "SELECT id FROM hubs WHERE city_id = ? AND is_active ORDER BY created_at LIMIT 1", cityId);
        String hubId = hub == null ? null : String.valueOf(hub.get("id"));

        String letters = fullName.replaceAll("[^A-Za-z]", "");
        if (letters.length() < 2) letters = "VPNP";
        String ref = letters.substring(0, Math.min(4, letters.length())).toUpperCase()
                + "-" + UUID.randomUUID().toString().replace("-", "").substring(0, 6).toUpperCase();

        Map<String, Object> partner = db.one(
                "INSERT INTO partners (partner_code, full_name, phone, phone_verified_at, firebase_uid, city_id, hub_id, vehicle_type, referral_code, referred_by_id) " +
                        "VALUES ('VPN-P-' || nextval('partner_code_seq'), ?, ?, now(), ?, ?, ?, ?::vehicle_type, ?, ?) RETURNING id, partner_code",
                fullName, phone, firebaseUid, cityId, hubId, vehicleType, ref, referredById);
        db.update("INSERT INTO partner_settings (partner_id) VALUES (?)", partner.get("id"));
        db.update("INSERT INTO notifications (partner_id, category, title, body) VALUES (?, 'account', ?, ?)",
                partner.get("id"), "Welcome to VpnExues!", "Your partner account is ready. Complete verification to start delivering.");

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("partnerId", partner.get("id"));
        out.put("partnerCode", partner.get("partnerCode"));
        out.putAll(issueTokens(String.valueOf(partner.get("id"))));
        out.put("next", "complete_profile");
        return out;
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
        if (body.cityId() != null && db.one("SELECT 1 FROM cities WHERE id = ? AND is_active", body.cityId()) == null) {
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
                if (db.one("SELECT 1 FROM partners WHERE firebase_uid = ?", identity.uid()) != null) {
                    throw ApiException.conflict("FIREBASE_IDENTITY_CONFLICT", "This verified identity is already linked to a partner account");
                }
                return createPartnerAndSession(fullName, phone, body.cityId(), body.vehicleType(), referralCode, identity.uid());
            });
            log.info("[firebase:audit] signup outcome=success provider=phone");
            return created;
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            // Covers a simultaneous legacy OTP signup racing the Firebase flow.
            if (db.one("SELECT 1 FROM partners WHERE phone = ?", phone) != null) {
                throw ApiException.conflict("PHONE_TAKEN", "This number already has an account. Log in instead");
            }
            if (db.one("SELECT 1 FROM partners WHERE firebase_uid = ?", identity.uid()) != null) {
                throw ApiException.conflict("FIREBASE_IDENTITY_CONFLICT", "This verified identity is already linked to a partner account");
            }
            throw e;
        }
    }

    private String verifiedFirebasePhone(FirebaseIdentity identity) {
        if (identity == null || identity.uid() == null || identity.uid().isBlank()
                || !"phone".equals(identity.signInProvider()) || identity.phone() == null
                || !identity.phone().matches("^\\+[1-9]\\d{7,14}$")
                || identity.authTimeSeconds() > java.time.Instant.now().getEpochSecond()
                || java.time.Instant.now().getEpochSecond() - identity.authTimeSeconds() > 300) {
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        }
        try {
            return normalizePhoneInput(identity.phone());
        } catch (ApiException invalidClaim) {
            throw new ApiException(401, "FIREBASE_TOKEN_INVALID", "Firebase verification failed. Sign in again");
        }
    }

    public Map<String, Object> issueTokensForFirebaseIdentity(FirebaseIdentity identity) {
        String phone = verifiedFirebasePhone(identity);
        Map<String, Object> partner;
        try {
            partner = db.inTx(() -> {
            db.one("SELECT pg_advisory_xact_lock(hashtextextended(?, 0)) AS lock_key", "firebase-link:" + phone);
            Map<String, Object> matches = db.one("SELECT count(*)::int AS n FROM partners WHERE phone = ?", phone);
            int count = matches == null ? 0 : ((Number) matches.get("n")).intValue();
            if (count == 0) throw new ApiException(403, "PARTNER_NOT_LINKED", "No partner account is linked to this verified phone number");
            if (count > 1) throw new ApiException(403, "PARTNER_IDENTITY_AMBIGUOUS", "More than one partner matches this verified phone number");
            Map<String, Object> verified = db.one("SELECT phone_verified_at IS NOT NULL AS verified FROM partners WHERE phone = ?", phone);
            if (verified == null || !Boolean.TRUE.equals(verified.get("verified"))) {
                throw new ApiException(403, "PARTNER_NOT_LINKED", "No partner account is linked to this verified phone number");
            }
            Map<String, Object> p = db.one("UPDATE partners SET firebase_uid = COALESCE(firebase_uid, ?) " +
                    "WHERE phone = ? AND phone_verified_at IS NOT NULL AND (firebase_uid IS NULL OR firebase_uid = ?) " +
                    "RETURNING id, status::text AS status", identity.uid(), phone, identity.uid());
            if (p == null) throw new ApiException(403, "FIREBASE_IDENTITY_CONFLICT", "This number is linked to another verified account. Contact support.");
            return p;
            });
        } catch (org.springframework.dao.DataIntegrityViolationException conflict) {
            throw ApiException.conflict("FIREBASE_IDENTITY_CONFLICT", "This verified identity is already linked to another partner account");
        }
        String status = String.valueOf(partner.get("status"));
        if ("suspended".equals(status) || "deactivated".equals(status)) {
            throw ApiException.forbidden("PARTNER_BLOCKED", "Your account is not active. Contact support");
        }
        // Authenticated profile loading is needed to continue onboarding and show approval state.
        // Delivery eligibility remains status/KYC gated by RootGate and protected operations.
        return issueTokens(String.valueOf(partner.get("id")));
    }

    // ---------------- session ----------------

    public Map<String, Object> refresh(Dtos.RefreshBody b) {
        Map<String, Object> out = db.inTx(() -> {
            Map<String, Object> s = db.one(
                    "SELECT s.id, s.partner_id, s.family_id, s.revoked_at IS NOT NULL AS revoked, s.expires_at < now() AS expired, " +
                            "p.status::text AS partner_status FROM sessions s JOIN partners p ON p.id = s.partner_id " +
                            "WHERE s.refresh_token_hash = ? FOR UPDATE OF s",
                    Crypto.sha256(b.refreshToken()));
            if (s == null) throw ApiException.unauthorized("Sign in again to continue");
            if (Boolean.TRUE.equals(s.get("revoked"))) {
                db.update("UPDATE sessions SET revoked_at = now() WHERE family_id = ?::uuid AND revoked_at IS NULL",
                        s.get("familyId"));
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
            return issueTokens(String.valueOf(s.get("partnerId")), String.valueOf(s.get("familyId")));
        });
        if (out == null) throw ApiException.unauthorized("Sign in again to continue");
        return out;
    }

    public Map<String, Object> logout(Dtos.RefreshBody b) {
        db.update("UPDATE sessions SET revoked_at = now() WHERE family_id = " +
                        "(SELECT family_id FROM sessions WHERE refresh_token_hash = ?) AND revoked_at IS NULL",
                Crypto.sha256(b.refreshToken()));
        return Json.map("ok", true);
    }
}
