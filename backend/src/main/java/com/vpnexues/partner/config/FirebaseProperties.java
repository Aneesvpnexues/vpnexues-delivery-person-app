package com.vpnexues.partner.config;

/**
 * Server-side Firebase configuration.
 *
 * <p>Credentials are deliberately not part of this record. The Admin SDK uses
 * Application Default Credentials ({@code GOOGLE_APPLICATION_CREDENTIALS} or a
 * workload identity), so no service-account JSON ever lives in the repository
 * or in the mobile app.
 */
public record FirebaseProperties(boolean enabled, String projectId) {
}
