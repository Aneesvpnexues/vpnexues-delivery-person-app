package com.vpnexues.partner.service;

import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.security.CurrentUser;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class DocumentServiceListTest {
    @Test
    void listIncludesTheAuthoritativeRequiredDocumentTypes() {
        Db db = mock(Db.class);
        CurrentUser current = mock(CurrentUser.class);
        when(current.partnerId()).thenReturn("partner-id");
        when(db.query(anyString(), any(Object[].class))).thenReturn(List.of());

        Map<String, Object> result = new DocumentService(db, current, null).list();

        assertEquals(DocumentService.REQUIRED_DOCS, result.get("requiredDocuments"));
        assertEquals(DocumentService.REQUIRED_DOCS.size(), result.get("requiredCount"));
        assertEquals(0L, result.get("verifiedCount"));
    }

    @Test
    void bicyclePartnersOnlyRequireIdentityAndSelfieDocuments() {
        Db db = mock(Db.class);
        CurrentUser current = mock(CurrentUser.class);
        when(current.partnerId()).thenReturn("partner-id");
        when(db.query(anyString(), any(Object[].class))).thenReturn(List.of());
        when(db.one(anyString(), any(Object[].class))).thenReturn(Map.of("vehicleType", "bicycle"));

        Map<String, Object> result = new DocumentService(db, current, null).list();

        assertEquals(DocumentService.BICYCLE_REQUIRED_DOCS, result.get("requiredDocuments"));
        assertEquals(List.of("aadhaar", "pan", "selfie"), result.get("missing"));
        assertEquals(DocumentService.BICYCLE_REQUIRED_DOCS.size(), result.get("requiredCount"));
    }
}
