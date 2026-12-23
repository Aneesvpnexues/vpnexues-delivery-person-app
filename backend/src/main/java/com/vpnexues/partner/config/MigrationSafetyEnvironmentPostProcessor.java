package com.vpnexues.partner.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;

import java.util.Locale;
import java.util.Arrays;

/**
 * Fail-closed guard that runs while the Environment is being prepared, before
 * Flyway auto-configuration or any application bean is created.
 *
 * The Java Flyway scripts are not equivalent to the SQL migrations in the
 * historical owner-applied lineage. They must never
 * be run, baselined, or repaired against a remote database. Flyway is disabled
 * by default; this guard additionally refuses to let it initialise unless the
 * target is explicitly local and the datasource URL is loopback.
 */
public class MigrationSafetyEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    public static final String FLYWAY_ENABLED = "spring.flyway.enabled";
    public static final String MIGRATION_TARGET = "app.migration-target";
    public static final String DATASOURCE_URL = "spring.datasource.url";
    public static final String TEST_PHONE_NORMALIZATION = "app.firebase.allow-test-phone-normalization";
    public static final String TEST_PHONE_NUMBERS = "app.firebase.test-phone-numbers";

    @Override
    public int getOrder() {
        // ConfigDataEnvironmentPostProcessor uses HIGHEST_PRECEDENCE + 10; run
        // just after it so application.yml/profile values are visible, but
        // still before Flyway auto-configuration creates any bean.
        return Ordered.HIGHEST_PRECEDENCE + 11;
    }

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        boolean testPhoneNormalization = environment.getProperty(
                TEST_PHONE_NORMALIZATION, Boolean.class, Boolean.FALSE);
        boolean localProfile = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(profile -> "local".equalsIgnoreCase(profile) || "test".equalsIgnoreCase(profile));
        boolean loopbackDatasource = isLoopback(environment.getProperty(DATASOURCE_URL, ""));
        if (testPhoneNormalization && !hasCanonicalE164Allowlist(
                environment.getProperty(TEST_PHONE_NUMBERS, ""))) {
            throw new IllegalStateException(
                    "Firebase test phone normalization requires an explicit canonical E.164 allowlist");
        }
        if (testPhoneNormalization && (!localProfile || !loopbackDatasource)) {
            throw new IllegalStateException(
                    "Firebase test phone normalization requires a local/test profile and loopback datasource");
        }

        boolean flywayEnabled = environment.getProperty(FLYWAY_ENABLED, Boolean.class, Boolean.FALSE);
        if (!flywayEnabled) {
            return;
        }
        String target = environment.getProperty(MIGRATION_TARGET, "");
        if (!"local".equalsIgnoreCase(target.trim())) {
            throw new IllegalStateException(
                    "Flyway may only run with app.migration-target=local; refusing to initialise migrations");
        }
        if (!isLoopback(environment.getProperty(DATASOURCE_URL, ""))) {
            throw new IllegalStateException(
                    "Flyway may only run against a loopback database; refusing to initialise migrations for a remote target");
        }
    }

    private static boolean hasCanonicalE164Allowlist(String configured) {
        if (configured == null || configured.isBlank()) return false;
        for (String value : configured.split(",")) {
            if (!value.trim().matches("^\\+[1-9]\\d{7,14}$")) return false;
        }
        return true;
    }

    /** Returns true only for localhost/127.0.0.1/::1 JDBC URLs. Never logs the URL itself. */
    public static boolean isLoopback(String jdbcUrl) {
        if (jdbcUrl == null || jdbcUrl.isBlank()) return false;
        String url = jdbcUrl.trim();
        int authorityStart = url.indexOf("://");
        if (authorityStart < 0) return false;
        authorityStart += 3;

        int authorityEnd = url.length();
        for (char delimiter : new char[]{'/', '?', '#'}) {
            int at = url.indexOf(delimiter, authorityStart);
            if (at >= 0) authorityEnd = Math.min(authorityEnd, at);
        }
        String authority = url.substring(authorityStart, authorityEnd);
        int at = authority.lastIndexOf('@');
        if (at >= 0) authority = authority.substring(at + 1);

        String host;
        if (authority.startsWith("[")) {
            int close = authority.indexOf(']');
            if (close < 0) return false;
            host = authority.substring(1, close);
        } else {
            int colon = authority.indexOf(':');
            host = colon < 0 ? authority : authority.substring(0, colon);
        }
        if (host.isBlank()) return false;
        String h = host.toLowerCase(Locale.ROOT);
        return h.equals("localhost") || h.equals("127.0.0.1")
                || h.equals("::1") || h.equals("0:0:0:0:0:0:0:1");
    }
}
