
package com.vpnexues.partner.config;

import org.springframework.boot.context.properties.bind.ConstructorBinding;

/**
 * Server-side Firebase configuration.
 *
 * Credentials are obtained through Application Default Credentials.
 * Service-account credentials must remain outside the repository.
 */
public record FirebaseProperties(
        boolean enabled,
        String projectId,
        boolean allowTestPhoneNormalization,
        String testPhoneNumbers
) {

    @ConstructorBinding
    public FirebaseProperties {
    }

    public FirebaseProperties(boolean enabled, String projectId) {
        this(enabled, projectId, false, "");
    }
}
