package com.vpnexues.partner.config;

import com.vpnexues.partner.security.FirebaseAdminTokenVerifier;
import org.junit.jupiter.api.Test;
import org.springframework.boot.SpringApplication;
import org.springframework.mock.env.MockEnvironment;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ProductionConfigurationEnvironmentPostProcessorTest {

    private final ProductionConfigurationEnvironmentPostProcessor guard =
            new ProductionConfigurationEnvironmentPostProcessor();

    private static MockEnvironment production() {
        return new MockEnvironment()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.DATASOURCE_URL,
                        "jdbc:postgresql://db.example.supabase.co:5432/postgres")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.DATASOURCE_USERNAME, "app-user")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.DATASOURCE_PASSWORD, "explicit-secret")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.JWT_SECRET,
                        "a-production-jwt-secret-with-more-than-thirty-two-bytes")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.CORS_ORIGINS,
                        "https://partner.example.com")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_ENABLED, "false")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_PROJECT_ID,
                        FirebaseAdminTokenVerifier.EXPECTED_PROJECT_ID);
    }

    @Test
    void explicitProductionConfigurationIsAllowed() {
        assertDoesNotThrow(() -> guard.postProcessEnvironment(production(), (SpringApplication) null));
    }

    @Test
    void defaultJwtSecretIsRejectedOutsideLocal() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.JWT_SECRET,
                        ProductionConfigurationEnvironmentPostProcessor.DEFAULT_JWT_SECRET);
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> guard.postProcessEnvironment(environment, (SpringApplication) null));
        assertTrue(error.getMessage().contains("JWT secret"));
    }

    @Test
    void wildcardCorsOriginsAreRejectedOutsideLocal() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.CORS_ORIGINS, "*");
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> guard.postProcessEnvironment(environment, (SpringApplication) null));
        assertTrue(error.getMessage().contains("CORS origins"));
    }

    @Test
    void defaultDatasourceCredentialsAreRejectedOutsideLocal() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.DATASOURCE_USERNAME,
                        ProductionConfigurationEnvironmentPostProcessor.DEFAULT_DATASOURCE_USERNAME);
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> guard.postProcessEnvironment(environment, (SpringApplication) null));
        assertTrue(error.getMessage().contains("Datasource username"));
    }

    @Test
    void enabledFirebaseMustUseThePinnedProject() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_ENABLED, "true")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_PROJECT_ID,
                        "another-project");
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> guard.postProcessEnvironment(environment, (SpringApplication) null));
        assertTrue(error.getMessage().contains("Firebase project"));
    }

    @Test
    void productionRejectsFirebaseTestPhoneNormalization() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_TEST_PHONE_NORMALIZATION,
                        "true");
        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> guard.postProcessEnvironment(environment, (SpringApplication) null));
        assertTrue(error.getMessage().contains("local/test profile and loopback datasource"));
    }

    @Test
    void testPhoneNormalizationIsAllowedOnlyInTestProfileWithLoopbackDatabase() {
        MockEnvironment environment = production()
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.DATASOURCE_URL,
                        "jdbc:postgresql://127.0.0.1:5432/testdb")
                .withProperty(ProductionConfigurationEnvironmentPostProcessor.FIREBASE_TEST_PHONE_NORMALIZATION,
                        "true");
        environment.setActiveProfiles("test");
        assertDoesNotThrow(() -> guard.postProcessEnvironment(environment, (SpringApplication) null));
    }

    @Test
    void localLoopbackKeepsDevelopmentDefaults() {
        MockEnvironment environment = new MockEnvironment()
                .withProperty(MigrationSafetyEnvironmentPostProcessor.DATASOURCE_URL,
                        "jdbc:postgresql://localhost:5432/vpnexues");
        environment.setActiveProfiles("local");
        assertDoesNotThrow(() -> guard.postProcessEnvironment(environment, (SpringApplication) null));
    }
}
