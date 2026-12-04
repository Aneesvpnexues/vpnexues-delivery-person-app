package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.security.CurrentUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OrderServiceTest {

    private static final String ORDER_ID = "11111111-1111-4111-8111-111111111111";
    private static final String PARTNER_ID = "22222222-2222-4222-8222-222222222222";

    @Mock
    private Db db;
    @Mock
    private CurrentUser current;
    @Mock
    private AppProperties props;

    private OrderService service;

    private void runTxSupplier() {
        doAnswer(invocation -> ((java.util.function.Supplier<?>) invocation.getArgument(0)).get())
                .when(db).inTx(org.mockito.ArgumentMatchers.any(java.util.function.Supplier.class));
    }

    @BeforeEach
    void setUp() {
        service = new OrderService(db, current, props);
    }

    @Test
    void rejectsUnknownTabAndOutOfRangeLimit() {
        ApiException tab = assertThrows(ApiException.class, () -> service.list("bogus", "today", 30));
        assertEquals("INVALID_TAB", tab.code());

        ApiException limit = assertThrows(ApiException.class, () -> service.list("active", "today", 0));
        assertEquals("INVALID_LIMIT", limit.code());
    }

    @Test
    void detailIsAlwaysScopedToTheSignedInPartner() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        when(props.trialMode()).thenReturn(false);
        when(db.one(anyString(), any(), any(), any())).thenReturn(null);

        ApiException error = assertThrows(ApiException.class, () -> service.detail(ORDER_ID));
        assertEquals("NOT_FOUND", error.code());

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db).one(sql.capture(), any(), any(), any());
        assertTrue(sql.getValue().contains("o.partner_id = ?"));
    }

    @Test
    void acceptMovesOnlyAssignedOrdersAndRecordsAnEvent() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTxSupplier();
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "assigned", "partnerId", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "assigned", "partnerId", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.contains("FROM partners WHERE id = ?"), any()))
                .thenReturn(Map.of("status", "active", "kycStatus", "verified"));

        Map<String, Object> result = service.accept(ORDER_ID);
        assertEquals("accepted", result.get("status"));

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db, org.mockito.Mockito.atLeast(1)).one(sql.capture(), any());
        assertTrue(sql.getAllValues().stream().anyMatch(q -> q.contains("FOR UPDATE")));
        verify(db).update(anyString(), any(), any());
        verify(db).update(anyString(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void acceptRejectsAnInvalidTransition() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTxSupplier();
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "delivered", "partnerId", PARTNER_ID));

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("BAD_ORDER_STATE", error.code());
    }

    @Test
    void availableQueryRequiresSellerConfirmationAndEligiblePartner() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        when(db.query(anyString(), any(), any(), any())).thenReturn(java.util.List.of());
        when(db.scalar(anyString(), any())).thenReturn(0L);

        Map<String, Object> result = service.available(20, 0);
        assertEquals(0L, result.get("total"));

        ArgumentCaptor<String> query = ArgumentCaptor.forClass(String.class);
        verify(db).query(query.capture(), any(), any(), any());
        String sql = query.getValue();
        assertTrue(sql.contains("o.partner_id IS NULL"));
        assertTrue(sql.contains("o.seller_confirmed_at IS NOT NULL"));
        assertTrue(sql.contains("o.status = 'created'::order_status"));
        assertTrue(sql.contains("h.is_active = true"));
        assertTrue(sql.contains("p.status = 'active'"));
        assertTrue(sql.contains("p.kyc_status = 'verified'"));
        assertTrue(sql.contains("p.is_online"));
        assertFalse(sql.contains("delivery_code_hash"));
    }

    @Test
    void availableRejectsInvalidPagination() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        assertEquals("INVALID_LIMIT", assertThrows(ApiException.class,
                () -> service.available(0, 0)).code());
        assertEquals("INVALID_OFFSET", assertThrows(ApiException.class,
                () -> service.available(20, -1)).code());
    }

    @Test
    void unconfirmedOrderCannotBeClaimed() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTxSupplier();
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "created"));

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("BAD_ORDER_STATE", error.code());
        verify(db, org.mockito.Mockito.never()).update(anyString(), any(), any());
    }

    @Test
    void failedAtomicClaimReturnsConflict() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTxSupplier();
        String hubId = "33333333-3333-4333-8333-333333333333";
        Map<String, Object> available = Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                "sellerConfirmedAt", "2026-01-01T00:00:00Z");
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(available);
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(available);
        when(db.one(org.mockito.ArgumentMatchers.contains("FROM partners WHERE id = ?"), any()))
                .thenReturn(Map.of("id", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.contains("FROM hubs WHERE id = ?"), any()))
                .thenReturn(Map.of("id", hubId));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("UPDATE orders "), any(), any(), any()))
                .thenReturn(null);

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("ALREADY_ASSIGNED", error.code());
        assertEquals(409, error.status());
    }

    @Test
    void sellerConfirmedOrderClaimIsGuardedAndRecordsLifecycle() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTxSupplier();
        String hubId = "33333333-3333-4333-8333-333333333333";
        Map<String, Object> available = Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                "sellerConfirmedAt", "2026-01-01T00:00:00Z");
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(available);
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(available);
        when(db.one(org.mockito.ArgumentMatchers.contains("FROM partners WHERE id = ?"), any()))
                .thenReturn(Map.of("id", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.contains("FROM hubs WHERE id = ?"), any()))
                .thenReturn(Map.of("id", hubId));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("UPDATE orders "), any(), any(), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "accepted", "orderCode", "VPN-02001"));

        assertEquals("accepted", service.accept(ORDER_ID).get("status"));

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db).one(sql.capture(), any(), any(), any());
        assertTrue(sql.getValue().contains("partner_id IS NULL"));
        assertTrue(sql.getValue().contains("seller_confirmed_at IS NOT NULL"));
        verify(db).update(org.mockito.ArgumentMatchers.contains("'assigned'::order_status"), any(), any(), any());
        verify(db).update(org.mockito.ArgumentMatchers.contains("'accepted'::order_status"), any(), any(), any());
        verify(db).update(org.mockito.ArgumentMatchers.contains("INSERT INTO notifications"), any(), any(), any(), any());
    }

    @Test
    void sellerConfirmationMarksOnlyOpenUnassignedOrders() {
        runTxSupplier();
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "created"));

        Map<String, Object> result = service.confirmOrder(ORDER_ID, "seller:test");
        assertEquals("created", result.get("status"));
        verify(db).update(org.mockito.ArgumentMatchers.contains("UPDATE orders SET seller_confirmed_at"), any());
        verify(db).update(org.mockito.ArgumentMatchers.contains("INSERT INTO order_events"), any(), any(), any(), any());
    }

    @Test
    void sellerConfirmationIsIdempotentAndRejectsAssignedOrder() {
        runTxSupplier();
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "created", "sellerConfirmedAt", "2026-01-01T00:00:00Z"));
        Map<String, Object> result = service.confirmOrder(ORDER_ID, "seller:test");
        assertEquals("created", result.get("status"));
        verify(db, org.mockito.Mockito.never()).update(org.mockito.ArgumentMatchers.contains("seller_confirmed_at"), any());

        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(Map.of("id", ORDER_ID, "status", "assigned", "partnerId", PARTNER_ID));
        ApiException error = assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "seller:test"));
        assertEquals("BAD_ORDER_STATE", error.code());
    }
}
