package com.vpnexues.partner.security;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.auth.AuthErrorCode;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthException;
import com.google.firebase.auth.FirebaseToken;
import com.google.firebase.auth.UserRecord;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.config.FirebaseProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.util.Map;
import java.util.Set;

/**
 * Verifies Firebase ID tokens with the Firebase Admin SDK.
 *
 * <p>The Admin SDK checks the signature, expiry, issuer, audience, and (with
 * {@code checkRevoked=true}) revocation. The project ID is pinned in server
 * configuration and re-checked below. Credentials are always obtained from
 * Application Default Credentials; Android {@code google-services.json} is
 * never used as a server credential.
 */
@Service
@ConditionalOnProperty(prefix = "app.firebase", name = "enabled", havingValue = "true")
public class FirebaseAdminTokenVerifier implements FirebaseTokenVerifier {
    private static final Logger log = LoggerFactory.getLogger(FirebaseAdminTokenVerifier.class);

    public static final String EXPECTED_PROJECT_ID = "vpnexues-otp-and-img-s";
    private static final String APP_NAME = "vpnexues-partner-api-firebase";
    private static final String EXPECTED_ISSUER = "https://securetoken.google.com/" + EXPECTED_PROJECT_ID;
    private static final Set<String> SUPPORTED_PHONE_PROVIDERS = Set.of("phone");

    /** Null only when Firebase is enabled but ADC is unavailable; fail closed per request. */
    private final FirebaseAuth auth;

    /**
     * If ADC is unavailable the application still starts, but every Firebase
     * exchange fails closed with a clean 503 instead of a bean-creation crash.
     * Credential details are never logged.
     */
    public FirebaseAdminTokenVerifier(AppProperties props) {
        this(props == null ? null : props.firebase(), createAdminAuthOrNull(), true);
    }

    /** Test seam: verifies token claims without initializing ADC. */
    FirebaseAdminTokenVerifier(FirebaseProperties config, FirebaseAuth auth) {
        this(config, auth, false);
    }

    FirebaseAdminTokenVerifier(FirebaseProperties config, FirebaseAuth auth, boolean allowUnavailable) {
        if (config == null || !config.enabled() || !EXPECTED_PROJECT_ID.equals(config.projectId())) {
            throw new IllegalStateException("Firebase server verification is not configured for the approved project");
        }
        if (auth == null && !allowUnavailable) {
            throw new IllegalArgumentException("FirebaseAuth is required for claim verification");
        }
        this.auth = auth;
    }

    private static FirebaseAuth createAdminAuthOrNull() {
        try {
            return createAdminAuth();
        } catch (IOException | IllegalStateException unavailable) {
            log.warn("[firebase:audit] Admin SDK credentials unavailable; Firebase sign-in will return 503");
            return null;
        }
    }

    private static FirebaseAuth createAdminAuth() throws IOException {
        FirebaseOptions options = FirebaseOptions.builder()
                .setCredentials(GoogleCredentials.getApplicationDefault())
                .setProjectId(EXPECTED_PROJECT_ID)
                .build();
        FirebaseApp app;
        try {
            app = FirebaseApp.getInstance(APP_NAME);
        } catch (IllegalStateException missing) {
            app = FirebaseApp.initializeApp(options, APP_NAME);
        }
        return FirebaseAuth.getInstance(app);
    }

    @Override
    public FirebaseIdentity verify(String idToken) {
        if (auth == null) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.UNAVAILABLE);
        }
        if (idToken == null || idToken.isBlank()) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.INVALID_TOKEN);
        }
        try {
            FirebaseToken token = auth.verifyIdToken(idToken, true);
            verifyProject(token);
            verifyNotDisabled(token);

            String provider = signInProvider(token);
            if (provider == null || !SUPPORTED_PHONE_PROVIDERS.contains(provider)) {
                throw new FirebaseVerificationException(FirebaseVerificationException.Reason.UNSUPPORTED_SIGN_IN);
            }
            String phone = phoneClaim(token);
            String uid = token.getUid();
            if (uid == null || uid.isBlank()) {
                throw new FirebaseVerificationException(FirebaseVerificationException.Reason.INVALID_TOKEN);
            }
            return new FirebaseIdentity(uid, phone, provider);
        } catch (FirebaseVerificationException e) {
            throw e;
        } catch (FirebaseAuthException e) {
            throw new FirebaseVerificationException(reasonFor(e));
        } catch (IllegalArgumentException e) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.INVALID_TOKEN);
        } catch (IllegalStateException e) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.UNAVAILABLE);
        }
    }

    private void verifyProject(FirebaseToken token) {
        Object audience = token.getClaims().get("aud");
        if (!EXPECTED_ISSUER.equals(token.getIssuer()) || !EXPECTED_PROJECT_ID.equals(audience)) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.WRONG_PROJECT);
        }
    }

    private void verifyNotDisabled(FirebaseToken token) throws FirebaseAuthException {
        UserRecord user = auth.getUser(token.getUid());
        if (user == null || user.isDisabled()) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.REVOKED);
        }
    }

    private static String signInProvider(FirebaseToken token) {
        Object firebase = token.getClaims().get("firebase");
        if (!(firebase instanceof Map<?, ?> claims)) return null;
        Object provider = claims.get("sign_in_provider");
        return provider == null ? null : String.valueOf(provider);
    }

    private static String phoneClaim(FirebaseToken token) {
        Object claim = token.getClaims().get("phone_number");
        if (!(claim instanceof String phone) || !phone.matches("^\\+[1-9]\\d{7,14}$")) {
            throw new FirebaseVerificationException(FirebaseVerificationException.Reason.MISSING_PHONE);
        }
        return phone;
    }

    private static FirebaseVerificationException.Reason reasonFor(FirebaseAuthException e) {
        AuthErrorCode code = e.getAuthErrorCode();
        if (code == AuthErrorCode.EXPIRED_ID_TOKEN) {
            return FirebaseVerificationException.Reason.EXPIRED;
        }
        if (code == AuthErrorCode.REVOKED_ID_TOKEN || code == AuthErrorCode.USER_DISABLED) {
            return FirebaseVerificationException.Reason.REVOKED;
        }
        return FirebaseVerificationException.Reason.INVALID_TOKEN;
    }
}
