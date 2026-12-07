package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.util.Set;

class AuthServicePhoneNumberTest {
    @Test
    void canonicalizesSupportedInternationalNumbersToE164() {
        assertEquals("+94771234567", AuthService.normalizePhone("+94 77 123 4567"));
        assertEquals("+919876543210", AuthService.normalizePhone("9876543210"));
        assertEquals("+971501234567", AuthService.normalizePhone("+971 50 123 4567"));
        assertEquals("+447400123456", AuthService.normalizePhone("+44 7400 123456"));
        assertEquals("+12025550123", AuthService.normalizePhone("+1 (202) 555-0123"));
    }

    @Test
    void rejectsInvalidInternationalNumber() {
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("+1 123"));
    }

    @Test
    void acceptsOnlyExplicitlyConfiguredFirebaseTestNumbers() {
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("3005557887"));
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("+91 300 555 7887"));
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("3005557887", true));
        assertEquals("+913005557887", AuthService.normalizePhone("3005557887", true,
                Set.of("+913005557887")));
        assertEquals("+913005557887", AuthService.normalizePhone("+91 300 555 7887", true,
                Set.of("+913005557887")));
        assertEquals("+94987654321", AuthService.normalizePhone("+94987654321", true,
                Set.of("+94987654321")));
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("+94987654321", true,
                Set.of("+94987654322")));
        assertThrows(ApiException.class, () -> AuthService.normalizePhone("+94987654321", false,
                Set.of("+94987654321")));
    }
}
