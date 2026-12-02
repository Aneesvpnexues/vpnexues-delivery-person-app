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
        doAnswer(invocation -> {
            ((Runnable) invocation.getArgument(0)).run();
            return null;
        }).when(db).inTx(any(Runnable.class));
        when(db.one(anyString(), any())).thenReturn(Map.of("id", ORDER_ID, "status", "assigned", "partnerId", PARTNER_ID));

        Map<String, Object> result = service.accept(ORDER_ID);
        assertEquals("accepted", result.get("status"));

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db, org.mockito.Mockito.atLeast(1)).one(sql.capture(), any());
        assertTrue(sql.getAllValues().stream().anyMatch(s -> s.contains("FOR UPDATE")),
                "order locked FOR UPDATE");
        verify(db).update(anyString(), any(), any());
        verify(db).update(anyString(), any(), any(), any(), any(), any(), any());
    }

    @Test
    void acceptRejectsAnInvalidTransition() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        doAnswer(invocation -> {
            ((Runnable) invocation.getArgument(0)).run();
            return null;
        }).when(db).inTx(any(Runnable.class));
        when(db.one(anyString(), any())).thenReturn(Map.of("id", ORDER_ID, "status", "delivered", "partnerId", PARTNER_ID));

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("BAD_ORDER_STATE", error.code());
    }

    // ---- Available Orders (seller-confirmed, unassigned, eligible partner) ----

    private void runTx() {
        org.mockito.Mockito.doAnswer(invocation -> {
            ((Runnable) invocation.getArgument(0)).run();
            return null;
        }).when(db).inTx(any(Runnable.class));
    }

    @Test
    void availableRequiresSellerConfirmedUnassignedCreatedAndEligiblePartner() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        when(db.query(anyString(), any(), any(), any())).thenReturn(java.util.List.of());
        when(db.scalar(anyString(), any())).thenReturn(0L);

        Map<String, Object> out = service.available(20, 0);
        assertEquals(0L, out.get("total"));

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db).query(sql.capture(), any(), any(), any());
        String s = sql.getValue();
        assertTrue(s.contains("o.partner_id IS NULL"));
        assertTrue(s.contains("o.seller_confirmed_at IS NOT NULL"));
        assertTrue(s.contains("o.status = 'created'::order_status"));
        assertTrue(s.contains("h.is_active = true"));
        assertTrue(s.contains("p.status = 'active'"));
        assertTrue(s.contains("p.is_online"));
        // safe response: no delivery_code_hash; masked phone only
        assertTrue(!s.contains("delivery_code_hash"));
        assertTrue(s.contains("customer_phone_masked"));
    }

    @Test
    void unconfirmedCreatedOrderIsNotClaimable() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTx();
        // order exists, created, unassigned, but seller_confirmed_at NULL
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "hubId", "33333333-3333-4333-8333-333333333333"));
        // no seller_confirmed_at -> initiallyAvailable=false -> BAD_ORDER_STATE before FOR UPDATE;
        // no stub for partners/hubs, no UPDATE...RETURNING.

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("BAD_ORDER_STATE", error.code());
    }

    @Test
    void claimsUnassignedSellerConfirmedOrderAtomicallyAndReturnsAccepted() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTx();
        String hubId = "33333333-3333-4333-8333-333333333333";
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                        "sellerConfirmedAt", "2026-01-01T00:00:00Z"));
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                        "sellerConfirmedAt", "2026-01-01T00:00:00Z"));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("SELECT p.id FROM partners"), any()))
                .thenReturn(java.util.Map.of("id", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("SELECT h.id FROM hubs"), any()))
                .thenReturn(java.util.Map.of("id", hubId));
        // guarded atomic UPDATE ... RETURNING
        when(db.one(org.mockito.ArgumentMatchers.startsWith("UPDATE orders "), any(), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "accepted", "orderCode", "VPN-02001", "partnerId", PARTNER_ID));

        Map<String, Object> res = service.accept(ORDER_ID);
        assertEquals("accepted", res.get("status"));

        // single guarded update sets partner_id + status accepted + assigned_at + accepted_at
        ArgumentCaptor<String> upd = ArgumentCaptor.forClass(String.class);
        verify(db, org.mockito.Mockito.atLeastOnce()).one(upd.capture(), any(), any());
        boolean foundGuarded = upd.getAllValues().stream().anyMatch(q ->
                q.contains("status = 'accepted'::order_status") &&
                q.contains("assigned_at = now()") && q.contains("accepted_at = now()") &&
                q.contains("partner_id IS NULL") && q.contains("seller_confirmed_at IS NOT NULL") && q.contains("RETURNING"));
        assertTrue(foundGuarded, "guarded atomic UPDATE ... RETURNING must set accepted + timestamps + require unassigned");

        // order_events assigned + accepted recorded (Db.update(sql, ...args); these inserts have THREE args after SQL)
        verify(db, org.mockito.Mockito.atLeast(2)).update(org.mockito.ArgumentMatchers.contains("order_events"), any(), any(), any());
        verify(db, org.mockito.Mockito.atLeast(1)).update(
                org.mockito.ArgumentMatchers.argThat((String sql) -> sql != null
                        && sql.contains("order_events") && sql.contains("'assigned'::order_status")), any(), any(), any());
        verify(db, org.mockito.Mockito.atLeast(1)).update(
                org.mockito.ArgumentMatchers.argThat((String sql) -> sql != null
                        && sql.contains("order_events") && sql.contains("'accepted'::order_status")), any(), any(), any());
        // in-app notification
        verify(db, org.mockito.Mockito.atLeastOnce()).update(org.mockito.ArgumentMatchers.contains("INSERT INTO notifications"),
                any(), any(), any(), any());
    }

    @Test
    void secondPartnerReceives409WhenClaimLost() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        runTx();
        String hubId = "33333333-3333-4333-8333-333333333333";
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ?"), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                        "sellerConfirmedAt", "2026-01-01T00:00:00Z"));
        when(db.one(org.mockito.ArgumentMatchers.eq("SELECT * FROM orders WHERE id = ? FOR UPDATE"), any()))
                .thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "hubId", hubId,
                        "sellerConfirmedAt", "2026-01-01T00:00:00Z"));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("SELECT p.id FROM partners"), any()))
                .thenReturn(java.util.Map.of("id", PARTNER_ID));
        when(db.one(org.mockito.ArgumentMatchers.startsWith("SELECT h.id FROM hubs"), any()))
                .thenReturn(java.util.Map.of("id", hubId));
        // guarded UPDATE returns no row (another partner already claimed under lock)
        when(db.one(org.mockito.ArgumentMatchers.startsWith("UPDATE orders "), any(), any())).thenReturn(null);

        ApiException error = assertThrows(ApiException.class, () -> service.accept(ORDER_ID));
        assertEquals("ALREADY_ASSIGNED", error.code());
        assertEquals(409, error.status());
    }

    // ---- Seller confirmation (OrderService.confirmOrder) ----

    private void runTxSupplier() {
        org.mockito.Mockito.doAnswer(invocation ->
                ((java.util.function.Supplier<?>) invocation.getArgument(0)).get()
        ).when(db).inTx(org.mockito.ArgumentMatchers.any(java.util.function.Supplier.class));
    }

    @Test
    void confirmOrderMarksSellerConfirmedWhenUnassignedAndOpen() {
        runTxSupplier();
        when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created")); // partner_id NULL

        Map<String, Object> res = service.confirmOrder(ORDER_ID, "seller:abc");
        assertEquals("created", res.get("status"));
        verify(db).update(org.mockito.ArgumentMatchers.contains("UPDATE orders SET seller_confirmed_at"), any());
        verify(db).update(org.mockito.ArgumentMatchers.contains("order_events"), any(), any(), any(), any());
    }

    @Test
    void confirmOrderRequiresPartnerIdNull() {
        runTxSupplier();
        // assigned order: partner_id set -> cannot seller-confirm
        when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", "assigned", "partnerId", PARTNER_ID));

        ApiException error = assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "seller"));
        assertEquals("BAD_ORDER_STATE", error.code());
        assertEquals(409, error.status());
    }

    @Test
    void confirmOrderRejectsCreatedOrderWithPartnerButUnassignedStatus() {
        runTxSupplier();
        // even if status='created', a non-null partner_id must block confirmation
        when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", "created", "partnerId", PARTNER_ID));

        ApiException error = assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "seller"));
        assertEquals("BAD_ORDER_STATE", error.code());
    }

    @Test
    void confirmOrderCannotConfirmCancelledOrCompleted() {
        runTxSupplier();
        when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", "cancelled"));
        assertEquals("BAD_ORDER_STATE", assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "s")).code());

        when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", "delivered"));
        assertEquals("BAD_ORDER_STATE", assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "s")).code());
    }

    @Test
    void confirmOrderCannotConfirmAssignedOrInProgress() {
        runTxSupplier();
        for (String s : new String[]{"assigned", "accepted", "at_pickup", "picked_up", "arrived"}) {
            when(db.one(anyString(), any())).thenReturn(java.util.Map.of("id", ORDER_ID, "status", s, "partnerId", PARTNER_ID));
            assertEquals("BAD_ORDER_STATE", assertThrows(ApiException.class, () -> service.confirmOrder(ORDER_ID, "s")).code());
        }
    }

    @Test
    void confirmOrderIsIdempotent() {
        runTxSupplier();
        when(db.one(anyString(), any())).thenReturn(java.util.Map.of(
                "id", ORDER_ID, "status", "created", "sellerConfirmedAt", "2026-01-01T00:00:00Z")); // partner_id NULL, already confirmed

        Map<String, Object> res = service.confirmOrder(ORDER_ID, "seller");
        assertEquals("created", res.get("status"));
        // no second write, no second order_events
        org.mockito.Mockito.verify(db, org.mockito.Mockito.never())
                .update(org.mockito.ArgumentMatchers.contains("UPDATE orders SET seller_confirmed_at"), any());
        org.mockito.Mockito.verify(db, org.mockito.Mockito.never())
                .update(org.mockito.ArgumentMatchers.contains("order_events"), any(), any(), any(), any());
    }

    @Test
    void orderEventsTimelineOrdersByCreatedAtThenId() {
        // order_events.id (bigserial) tie-breaker for events sharing created_at in one transaction
        String src;
        try {
            src = new String(java.nio.file.Files.readAllBytes(java.nio.file.Paths.get(
                    "src/main/java/com/vpnexues/partner/service/OrderService.java")));
        } catch (java.io.IOException e) {
            throw new RuntimeException(e);
        }
        assertTrue(src.contains("ORDER BY e.created_at, e.id"), "timeline must order order_events by created_at then id");
    }
}