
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
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.util.Map;
import java.util.Set;

/**
 * Verifies Firebase ID tokens with the Firebase Admin SDK.
 *
 * <p>The Admin SDK checks the signature, expiry, issuer, audience, and
 * (with {@code checkRevoked=true}) revocation.
 *
 * Credentials are obtained from Application Default Credentials.
 * Android google-services.json is never used as a server credential.
 */
@Service
@ConditionalOnProperty(
        prefix = "app.firebase",
        name = "enabled",
        havingValue = "true"
)
public class FirebaseAdminTokenVerifier implements FirebaseTokenVerifier {

    private static final Logger log =
            LoggerFactory.getLogger(FirebaseAdminTokenVerifier.class);

    public static final String EXPECTED_PROJECT_ID =
            "vpnexues-otp-and-img-s";

    private static final String APP_NAME =
            "vpnexues-partner-api-firebase";

    private static final String EXPECTED_ISSUER =
            "https://securetoken.google.com/" + EXPECTED_PROJECT_ID;

    private static final Set<String> SUPPORTED_PHONE_PROVIDERS =
            Set.of("phone");

    /**
     * Null when Firebase is enabled but ADC is unavailable.
     * Authentication must fail closed in this situation.
     */
    private final FirebaseAuth auth;

    /**
     * Production constructor used by Spring dependency injection.
     *
     * If ADC is unavailable, the application still starts,
     * but Firebase authentication requests fail securely.
     */
    @Autowired
    public FirebaseAdminTokenVerifier(AppProperties props) {
        this(
                props == null ? null : props.firebase(),
                createAdminAuthOrNull(),
                true
        );
    }

    /**
     * Test constructor without initializing ADC.
     */
    FirebaseAdminTokenVerifier(
            FirebaseProperties config,
            FirebaseAuth auth
    ) {
        this(config, auth, false);
    }

    FirebaseAdminTokenVerifier(
            FirebaseProperties config,
            FirebaseAuth auth,
            boolean allowUnavailable
    ) {

        if (config == null
                || !config.enabled()
                || !EXPECTED_PROJECT_ID.equals(config.projectId())) {

            throw new IllegalStateException(
                    "Firebase server verification is not configured "
                            + "for the approved project"
            );
        }

        if (auth == null && !allowUnavailable) {
            throw new IllegalArgumentException(
                    "FirebaseAuth is required for claim verification"
            );
        }

        this.auth = auth;
    }

    /**
     * Initializes Firebase Admin authentication.
     * Returns null if ADC is unavailable.
     */
    private static FirebaseAuth createAdminAuthOrNull() {

        try {
            return createAdminAuth();

        } catch (IOException | IllegalStateException unavailable) {

            log.warn(
                    "[firebase:audit] Admin SDK credentials unavailable; "
                            + "Firebase sign-in will return 503"
            );

            return null;
        }
    }

    /**
     * Creates or retrieves the configured Firebase Admin application.
     */
    private static FirebaseAuth createAdminAuth() throws IOException {

        FirebaseOptions options = FirebaseOptions.builder()
                .setCredentials(
                        GoogleCredentials.getApplicationDefault()
                )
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

    /**
     * Verifies the Firebase ID token and returns a trusted phone identity.
     */
    @Override
    public FirebaseIdentity verify(String idToken) {

        if (auth == null) {
            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.UNAVAILABLE
            );
        }

        if (idToken == null || idToken.isBlank()) {
            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.INVALID_TOKEN
            );
        }

        try {

            // Verify signature, expiry and revocation.
            FirebaseToken token = auth.verifyIdToken(idToken, true);

            // Confirm the token belongs to the approved Firebase project.
            verifyProject(token);

            // Reject disabled Firebase users.
            verifyNotDisabled(token);

            String provider = signInProvider(token);

            if (provider == null
                    || !SUPPORTED_PHONE_PROVIDERS.contains(provider)) {

                throw new FirebaseVerificationException(
                        FirebaseVerificationException.Reason.UNSUPPORTED_SIGN_IN
                );
            }

            String phone = phoneClaim(token);
            String uid = token.getUid();
            Object rawAuthTime = token.getClaims().get("auth_time");
            if (!(rawAuthTime instanceof Number authTime)
                    || authTime.longValue() > java.time.Instant.now().getEpochSecond()
                    || java.time.Instant.now().getEpochSecond() - authTime.longValue() > 300) {
                throw new FirebaseVerificationException(
                        FirebaseVerificationException.Reason.STALE_AUTHENTICATION);
            }

            if (uid == null || uid.isBlank()) {

                throw new FirebaseVerificationException(
                        FirebaseVerificationException.Reason.INVALID_TOKEN
                );
            }

            return new FirebaseIdentity(uid, phone, provider);

        } catch (FirebaseVerificationException e) {

            throw e;

        } catch (FirebaseAuthException e) {

            throw new FirebaseVerificationException(reasonFor(e));

        } catch (IllegalArgumentException e) {

            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.INVALID_TOKEN
            );

        } catch (IllegalStateException e) {

            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.UNAVAILABLE
            );
        }
    }

    /**
     * Confirms that the token belongs to the expected Firebase project.
     */
    private void verifyProject(FirebaseToken token) {

        Object audience = token.getClaims().get("aud");

        if (!EXPECTED_ISSUER.equals(token.getIssuer())
                || !EXPECTED_PROJECT_ID.equals(audience)) {

            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.WRONG_PROJECT
            );
        }
    }

    /**
     * Checks whether the Firebase user account is disabled.
     */
    private void verifyNotDisabled(FirebaseToken token)
            throws FirebaseAuthException {

        UserRecord user = auth.getUser(token.getUid());

        if (user == null || user.isDisabled()) {

            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.REVOKED
            );
        }
    }

    /**
     * Retrieves the authentication provider from Firebase token claims.
     */
    private static String signInProvider(FirebaseToken token) {

        Object firebase = token.getClaims().get("firebase");

        if (!(firebase instanceof Map<?, ?> claims)) {
            return null;
        }

        Object provider = claims.get("sign_in_provider");

        return provider == null
                ? null
                : String.valueOf(provider);
    }

    /**
     * Retrieves and validates the verified phone number in E.164 format.
     */
    private static String phoneClaim(FirebaseToken token) {

        Object claim = token.getClaims().get("phone_number");

        if (!(claim instanceof String phone)
                || !phone.matches("^\\+[1-9]\\d{7,14}$")) {

            throw new FirebaseVerificationException(
                    FirebaseVerificationException.Reason.MISSING_PHONE
            );
        }

        return phone;
    }

    /**
     * Maps Firebase Admin SDK authentication errors.
     */
    private static FirebaseVerificationException.Reason reasonFor(
            FirebaseAuthException e
    ) {

        AuthErrorCode code = e.getAuthErrorCode();

        if (code == AuthErrorCode.EXPIRED_ID_TOKEN) {

            return FirebaseVerificationException.Reason.EXPIRED;
        }

        if (code == AuthErrorCode.REVOKED_ID_TOKEN
                || code == AuthErrorCode.USER_DISABLED) {

            return FirebaseVerificationException.Reason.REVOKED;
        }

        return FirebaseVerificationException.Reason.INVALID_TOKEN;
    }
}
