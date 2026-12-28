package com.vpnexues.partner.config;

import com.vpnexues.partner.security.FirebaseAdminTokenVerifier;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;

import java.util.Arrays;
import java.util.Locale;

/**
 * Fail-closed validation for production-like startups.
 *
 * <p>Local development keeps the convenient defaults from application.yml. Any
 * non-local startup against a non-loopback database must supply explicit
 * secrets and must not keep permissive defaults. This runs during Environment
 * preparation, before beans or Flyway can initialise, and never logs values.
 */
public class ProductionConfigurationEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    public static final String JWT_SECRET = "app.jwt-secret";
    public static final String DATASOURCE_URL = "spring.datasource.url";
    public static final String DATASOURCE_USERNAME = "spring.datasource.username";
    public static final String DATASOURCE_PASSWORD = "spring.datasource.password";
    public static final String CORS_ORIGINS = "app.cors-origins";
    public static final String FIREBASE_ENABLED = "app.firebase.enabled";
    public static final String FIREBASE_PROJECT_ID = "app.firebase.project-id";
    public static final String FIREBASE_TEST_PHONE_NORMALIZATION =
            MigrationSafetyEnvironmentPostProcessor.TEST_PHONE_NORMALIZATION;

    public static final String DEFAULT_JWT_SECRET =
            "dev-only-secret-change-me-dev-only-secret-32bytes";
    public static final String DEFAULT_DATASOURCE_URL =
            "jdbc:postgresql://localhost:5432/vpnexues";
    public static final String DEFAULT_DATASOURCE_USERNAME = "vpnexues";
    public static final String DEFAULT_DATASOURCE_PASSWORD = "vpnexues";

    @Override
    public int getOrder() {
        return Ordered.HIGHEST_PRECEDENCE + 13;
    }

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        boolean firebaseEnabled = environment.getProperty(FIREBASE_ENABLED, Boolean.class, Boolean.FALSE);
        if (firebaseEnabled && !FirebaseAdminTokenVerifier.EXPECTED_PROJECT_ID.equals(
                environment.getProperty(FIREBASE_PROJECT_ID, ""))) {
            throw new IllegalStateException(
                    "Firebase project must be pinned to the approved project; refusing to start");
        }

        boolean localProfile = Arrays.asList(environment.getActiveProfiles()).contains("local");
        boolean localOrTestProfile = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(profile -> "local".equalsIgnoreCase(profile) || "test".equalsIgnoreCase(profile));
        boolean loopback = MigrationSafetyEnvironmentPostProcessor.isLoopback(
                environment.getProperty(DATASOURCE_URL, ""));
        if (environment.getProperty(FIREBASE_TEST_PHONE_NORMALIZATION, Boolean.class, Boolean.FALSE)
                && (!localOrTestProfile || !loopback)) {
            throw new IllegalStateException(
                    "Firebase test phone normalization is permitted only with a local/test profile and loopback datasource");
        }

        boolean local = localProfile && loopback;
        if (local) {
            return;
        }

        requireNonDefault(environment, JWT_SECRET, DEFAULT_JWT_SECRET, "JWT secret");
        requireMinLength(environment, JWT_SECRET, 32, "JWT secret");
        requireNonDefault(environment, DATASOURCE_URL, DEFAULT_DATASOURCE_URL, "Datasource URL");
        requireNonDefault(environment, DATASOURCE_USERNAME,
                DEFAULT_DATASOURCE_USERNAME, "Datasource username", true);
        requireNonDefault(environment, DATASOURCE_PASSWORD,
                DEFAULT_DATASOURCE_PASSWORD, "Datasource password");

        String origins = environment.getProperty(CORS_ORIGINS, "");
        if (origins.isBlank() || origins.contains("*")) {
            throw new IllegalStateException(
                    "CORS origins must be explicitly configured without wildcards; refusing to start");
        }
    }

    private static void requireNonDefault(ConfigurableEnvironment environment, String key,
                                          String defaultValue, String label) {
        requireNonDefault(environment, key, defaultValue, label, false);
    }

    private static void requireNonDefault(ConfigurableEnvironment environment, String key,
                                          String defaultValue, String label,
                                          boolean allowExplicitDefault) {
        String value = environment.getProperty(key, "");
        boolean explicitlyProvided = allowExplicitDefault && isExplicitlyProvided(environment, key);
        if (value.isBlank() || (defaultValue.equals(value) && !explicitlyProvided)) {
            throw new IllegalStateException(
                    label + " must be explicitly configured outside local development; refusing to start");
        }
    }

    private static boolean isExplicitlyProvided(ConfigurableEnvironment environment, String key) {
        String envName = key.replace('.', '_').replace('-', '_').toUpperCase(Locale.ROOT);
        return environment.getSystemEnvironment().containsKey(envName)
                || environment.getSystemProperties().containsKey(key);
    }

    private static void requireMinLength(ConfigurableEnvironment environment, String key,
                                         int minLength, String label) {
        String value = environment.getProperty(key, "");
        if (value.length() < minLength) {
            throw new IllegalStateException(label + " is too short; refusing to start");
        }
    }
}
