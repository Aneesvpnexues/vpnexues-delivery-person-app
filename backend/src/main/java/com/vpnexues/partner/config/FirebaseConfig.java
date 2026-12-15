package com.vpnexues.partner.config;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.auth.FirebaseAuth;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;

@Configuration
public class FirebaseConfig {
    private static final Logger log = LoggerFactory.getLogger(FirebaseConfig.class);

    @Bean
    public FirebaseApp firebaseApp(
            @Value("${app.firebase-service-account-path:}") String serviceAccountPath,
            @Value("${app.firebase-project-id:vpnexues-otp-and-img-s}") String projectId) throws IOException {
        if (!FirebaseApp.getApps().isEmpty()) {
            return FirebaseApp.getInstance();
        }

        GoogleCredentials credentials;
        String envPath = System.getenv("FIREBASE_SERVICE_ACCOUNT_PATH");
        String googleCreds = System.getenv("GOOGLE_APPLICATION_CREDENTIALS");
        String path = firstNonBlank(serviceAccountPath, envPath, googleCreds);

        if (path != null) {
            try (InputStream in = new FileInputStream(path)) {
                credentials = GoogleCredentials.fromStream(in);
            }
            log.info("Firebase Admin initialized using service account file (path configured).");
        } else {
            credentials = GoogleCredentials.getApplicationDefault();
            log.info("Firebase Admin initialized using Application Default Credentials.");
        }

        FirebaseOptions options = FirebaseOptions.builder()
                .setCredentials(credentials)
                .setProjectId(projectId)
                .build();
        return FirebaseApp.initializeApp(options);
    }

    @Bean
    public FirebaseAuth firebaseAuth(FirebaseApp firebaseApp) {
        return FirebaseAuth.getInstance(firebaseApp);
    }

    private static String firstNonBlank(String... values) {
        if (values == null) return null;
        for (String value : values) {
            if (value != null && !value.isBlank()) return value.trim();
        }
        return null;
    }
}
