package com.vpnexues.partner;

import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.http.*;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/** End-to-end smoke test: real PostgreSQL, real migrations, real HTTP. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.flyway.enabled=true",
                "app.migration-target=local",
                "app.demo-seed=true",
                "app.trial-mode=true",
                "app.otp-dev-echo=true",
                "app.bootstrap-admin-email=owner@vpnexues.local",
                "app.bootstrap-admin-password=Owner@12345"
        })
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@ActiveProfiles("local")
class PartnerApiTest {
    static EmbeddedPostgres pg;
    static String partnerToken;
    static String adminToken;
    static String orderId;

    static {
        try {
            System.setProperty("ot.epg.working-dir",
                    java.nio.file.Paths.get("target", "pgbin").toAbsolutePath().toString());
            pg = EmbeddedPostgres.builder().start();
        } catch (Exception e) {
            throw new RuntimeException("Could not start embedded PostgreSQL", e);
        }
    }

    @org.junit.jupiter.api.AfterAll
    static void stopPostgres() throws Exception {
        if (pg != null) pg.close();
    }

    @DynamicPropertySource
    static void datasource(DynamicPropertyRegistry r) {
        r.add("spring.datasource.url", () -> pg.getJdbcUrl("postgres", "postgres"));
        r.add("spring.datasource.username", () -> "postgres");
        r.add("spring.datasource.password", () -> "");
    }

    @Autowired
    TestRestTemplate rest;

    @Autowired
    org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Autowired
    com.vpnexues.partner.security.JwtService jwtService;

    // test-only spy to synchronize concurrency AFTER initial read; production Db behaviour + locking unchanged
    @MockitoSpyBean
    private com.vpnexues.partner.common.Db dbSpy;

    // Mock Firebase in tests: no Application Default Credentials, no production Firebase. Embedded PostgreSQL unchanged.
    @MockitoBean
    private com.vpnexues.partner.service.FirebasePhoneTokenVerifier firebasePhoneTokenVerifier;

    @SuppressWarnings("rawtypes")
    private ResponseEntity<Map> get(String path, String token) {
        HttpHeaders h = new HttpHeaders();
        if (token != null) h.setBearerAuth(token);
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(h), Map.class);
    }

    @SuppressWarnings("rawtypes")
    private ResponseEntity<List> getList(String path, String token) {
        HttpHeaders h = new HttpHeaders();
        if (token != null) h.setBearerAuth(token);
        return rest.exchange(path, HttpMethod.GET, new HttpEntity<>(h), List.class);
    }

    @SuppressWarnings("rawtypes")
    private ResponseEntity<Map> post(String path, Object body, String token, String idem) {
        HttpHeaders h = new HttpHeaders();
        h.setContentType(MediaType.APPLICATION_JSON);
        if (token != null) h.setBearerAuth(token);
        if (idem != null) h.set("Idempotency-Key", idem);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(body, h), Map.class);
    }

    @SuppressWarnings("rawtypes")
    private ResponseEntity<Map> postRaw(String path, String json, String token) {
        HttpHeaders h = new HttpHeaders();
        h.setContentType(MediaType.APPLICATION_JSON);
        if (token != null) h.setBearerAuth(token);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(json, h), Map.class);
    }

    @SuppressWarnings("rawtypes")
    private ResponseEntity<Map> patch(String path, Object body, String token) {
        HttpHeaders h = new HttpHeaders();
        h.setContentType(MediaType.APPLICATION_JSON);
        if (token != null) h.setBearerAuth(token);
        return rest.exchange(path, HttpMethod.PATCH, new HttpEntity<>(body, h), Map.class);
    }

    private static void ok(ResponseEntity<?> r, int status) {
        assertEquals(status, r.getStatusCode().value(), "unexpected status, body=" + r.getBody());
    }

    @Test
    @Order(1)
    void healthIsPublic() {
        ok(get("/health", null), 200);
        ok(get("/health/ready", null), 200);
    }

    @Test
    @Order(2)
    void adminCanLoginAndSeeOverview() {
        ResponseEntity<Map> login = post("/v1/admin/auth/login",
                Map.of("email", "owner@vpnexues.local", "password", "Owner@12345"), null, null);
        ok(login, 200);
        adminToken = (String) login.getBody().get("accessToken");
        assertNotNull(adminToken);
        ok(get("/v1/admin/me", adminToken), 200);
        ResponseEntity<Map> overview = get("/v1/admin/overview", adminToken);
        ok(overview, 200);
        assertNotNull(overview.getBody().get("activePartners"));
    }

    @Test
    @Order(3)
    void partnerCanLogin() {
        ResponseEntity<Map> login = post("/v1/auth/login",
                Map.of("phone", "+919876543210", "password", "Demo@12345"), null, null);   // E.164; seeded partner +919876543210
        ok(login, 200);
        partnerToken = (String) login.getBody().get("accessToken");
        assertNotNull(partnerToken, "partner token populated");
        ResponseEntity<Map> me = get("/v1/me", partnerToken);
        ok(me, 200);
        assertEquals("+919876543210", me.getBody().get("phone"));
    }

    @Test
    @Order(4)
    void citiesArePublic() {
        ok(getList("/v1/cities", null), 200);
    }

    @Test
    @Order(5)
    void demoOrderFullLifecycle() {
        ResponseEntity<Map> demo = post("/v1/demo-order", Map.of(), partnerToken, null);
        ok(demo, 201);
        orderId = (String) demo.getBody().get("orderId");
        assertEquals("7391", demo.getBody().get("demoCode"));
        List<Map<String, Object>> crates = (List<Map<String, Object>>) demo.getBody().get("crates");
        assertEquals(2, crates.size());

        ok(post("/v1/orders/" + orderId + "/accept", Map.of(), partnerToken, null), 200);
        ok(post("/v1/orders/" + orderId + "/at-pickup", Map.of("lat", 13.08, "lng", 80.21), partnerToken, null), 200);
        int scanned = 0;
        for (Map<String, Object> crate : crates) {
            ResponseEntity<Map> scan = post("/v1/orders/" + orderId + "/crates/scan",
                    Map.of("qrCode", crate.get("qrCode")), partnerToken, null);
            ok(scan, 200);
            assertEquals(++scanned, ((Number) scan.getBody().get("scanned")).intValue());
        }
        ok(post("/v1/orders/" + orderId + "/pickup", Map.of("lat", 13.08, "lng", 80.21), partnerToken, null), 200);
        ok(post("/v1/orders/" + orderId + "/arrive", Map.of("lat", 13.07, "lng", 80.27), partnerToken, null), 200);

        ResponseEntity<Map> wrong = post("/v1/orders/" + orderId + "/deliver", Map.of("code", "0000"), partnerToken, null);
        ok(wrong, 400);
        assertEquals("CODE_INVALID", ((Map<?, ?>) wrong.getBody().get("error")).get("code"));

        ResponseEntity<Map> done = post("/v1/orders/" + orderId + "/deliver", Map.of("code", "7391"), partnerToken, null);
        ok(done, 200);
        assertEquals("delivered", done.getBody().get("status"));
        assertEquals(8300, ((Number) done.getBody().get("earnedPaise")).intValue());

        ResponseEntity<Map> detail = get("/v1/orders/" + orderId, partnerToken);
        ok(detail, 200);
        assertEquals("delivered", detail.getBody().get("status"));
    }

    @Test
    @Order(6)
    void earningsAndLedgerReflectDelivery() {
        ResponseEntity<Map> summary = get("/v1/earnings/summary?range=today", partnerToken);
        ok(summary, 200);
        assertEquals(33300, ((Number) summary.getBody().get("availableBalancePaise")).intValue());

        ResponseEntity<Map> tx = get("/v1/transactions", partnerToken);
        ok(tx, 200);
        assertFalse(((List<?>) tx.getBody().get("items")).isEmpty());
    }

    @Test
    @Order(7)
    void notificationsAndSupport() {
        ResponseEntity<Map> notes = get("/v1/notifications", partnerToken);
        ok(notes, 200);
        assertTrue(((Number) notes.getBody().get("unreadCount")).intValue() >= 1);

        ResponseEntity<Map> ticket = post("/v1/support/tickets",
                Map.of("topic", "Order issue", "message", "Customer was not reachable", "orderId", orderId), partnerToken, null);
        ok(ticket, 201);
        String ticketId = (String) ((Map<?, ?>) ticket.getBody().get("ticket")).get("id");
        ok(get("/v1/support/tickets/" + ticketId, partnerToken), 200);
        ok(post("/v1/support/tickets/" + ticketId + "/messages", Map.of("message", "Any update?"), partnerToken, null), 201);

        ok(post("/v1/sos", Map.of("kind", "sos", "lat", 13.07, "lng", 80.27), partnerToken, null), 201);

        ResponseEntity<Map> contact = post("/v1/emergency-contacts",
                Map.of("name", "Amma", "relationship", "parent", "phone", "9876500000"), partnerToken, null);
        ok(contact, 201);
        String contactId = (String) contact.getBody().get("id");
        HttpHeaders h = new HttpHeaders();
        h.setBearerAuth(partnerToken);
        ok(rest.exchange("/v1/emergency-contacts/" + contactId, HttpMethod.DELETE, new HttpEntity<>(h), Map.class), 200);
    }

    @Test
    @Order(8)
    void instantPayoutIsIdempotent() {
        ResponseEntity<Map> first = post("/v1/payouts/instant", Map.of("amountPaise", 10000), partnerToken, "test-idem-key-1");
        ok(first, 201);
        String id = (String) first.getBody().get("id");
        ResponseEntity<Map> again = post("/v1/payouts/instant", Map.of("amountPaise", 10000), partnerToken, "test-idem-key-1");
        ok(again, 201);
        assertEquals(id, again.getBody().get("id"));
        ok(getList("/v1/payouts", partnerToken), 200);
    }

    @Test
    @Order(9)
    void adminConsoleReadsWork() {
        ok(getList("/v1/admin/partners", adminToken), 200);
        ok(getList("/v1/admin/orders", adminToken), 200);
        ok(getList("/v1/admin/documents", adminToken), 200);
        ok(getList("/v1/admin/payouts", adminToken), 200);
        ok(getList("/v1/admin/tickets", adminToken), 200);
        ok(getList("/v1/admin/sos", adminToken), 200);
        ok(getList("/v1/admin/zone-requests", adminToken), 200);
        ok(getList("/v1/admin/audit", adminToken), 200);
        ok(getList("/v1/admin/staff", adminToken), 200);
        ok(get("/v1/admin/lookups", adminToken), 200);
    }

    @Test
    @Order(10)
    void adminCreatesAndAssignsOrder() {
        ResponseEntity<Map> lookups = get("/v1/admin/lookups", adminToken);
        List<Map<String, Object>> hubs = (List<Map<String, Object>>) lookups.getBody().get("hubs");
        String hubId = (String) hubs.get(0).get("id");
        List<Map<String, Object>> partners = (List<Map<String, Object>>) getList("/v1/admin/partners", adminToken).getBody();
        String partnerId = (String) partners.get(0).get("id");

        Map<String, Object> newOrder = new java.util.HashMap<>();
        newOrder.put("hubId", hubId);
        newOrder.put("customerName", "Ops Customer");
        newOrder.put("customerPhone", "9000000001");
        newOrder.put("dropAddress", "5 Test Street");
        newOrder.put("dropLat", 13.05);
        newOrder.put("dropLng", 80.25);
        newOrder.put("distanceKm", 2.5);
        newOrder.put("payBasePaise", 4000);
        newOrder.put("payDistancePaise", 1000);
        newOrder.put("tipPaise", 0);
        newOrder.put("crates", List.of(Map.of("label", "Crate A", "weightGrams", 900)));
        ResponseEntity<Map> created = post("/v1/admin/orders", newOrder, adminToken, null);
        ok(created, 201);
        String newId = (String) created.getBody().get("id");
        ok(post("/v1/admin/orders/" + newId + "/assign", Map.of("partnerId", partnerId), adminToken, null), 200);

        ok(patch("/v1/admin/partners/" + partnerId, Map.of("deliveryRadiusKm", 7, "reason", "Smoke test"), adminToken), 200);
        ok(getList("/v1/admin/audit?entity=partner&entityId=" + partnerId, adminToken), 200);
    }

    @Test
    @Order(11)
    void partnerCannotAccessAnotherPartnersOrder() {
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities ORDER BY id LIMIT 1", Integer.class);
        assertNotNull(cityId);
        String otherId = UUID.randomUUID().toString();
        jdbc.update("INSERT INTO partners (id, partner_code, full_name, phone, city_id, vehicle_type, " +
                        "status, kyc_status, referral_code, password_hash) VALUES (?, ?, ?, ?, ?, 'motorbike', " +
                        "'active', 'verified', ?, 'unused')",
                otherId, "TST-" + UUID.randomUUID(), "Other Partner", "+919" + UUID.randomUUID().toString().replace("-", "").substring(0, 9),
                cityId, "REF-" + UUID.randomUUID());
        String otherToken = jwtService.issueAccess(otherId);

        ResponseEntity<Map> detail = get("/v1/orders/" + orderId, otherToken);
        ok(detail, 404);
        assertEquals("NOT_FOUND", ((Map<?, ?>) detail.getBody().get("error")).get("code"));
        ok(post("/v1/orders/" + orderId + "/accept", Map.of(), otherToken, null), 404);
    }

    @Test
    @Order(12)
    void invalidRequestsReturnStableSafeErrors() {
        ResponseEntity<Map> tab = get("/v1/orders?tab=bogus", partnerToken);
        ok(tab, 400);
        assertEquals("INVALID_TAB", ((Map<?, ?>) tab.getBody().get("error")).get("code"));

        ResponseEntity<Map> limit = get("/v1/orders?limit=0", partnerToken);
        ok(limit, 400);
        assertEquals("INVALID_LIMIT", ((Map<?, ?>) limit.getBody().get("error")).get("code"));

        ResponseEntity<Map> malformed = postRaw("/v1/admin/orders", "{not json", adminToken);
        ok(malformed, 400);
        assertEquals("INVALID_BODY", ((Map<?, ?>) malformed.getBody().get("error")).get("code"));
        assertFalse(String.valueOf(malformed.getBody()).contains("Exception"));
    }

    @Test
    @Order(99)
    void twoPartnersAcceptingSameAvailableOrderConcurrentlyOneWinsOtherGets409() throws Exception {
        // build a seller-confirmed, unassigned available order on an active hub
        String hubId = jdbc.queryForObject("SELECT id::text FROM hubs WHERE is_active ORDER BY name LIMIT 1", String.class);
        assertNotNull(hubId);
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities ORDER BY id LIMIT 1", Integer.class);

        // partner 1 (existing) -> active + online
        String partner1Id = jdbc.queryForObject("SELECT id::text FROM partners ORDER BY created_at LIMIT 1", String.class);
        jdbc.update("UPDATE partners SET status='active', kyc_status='verified', is_online=true WHERE id = ?::uuid", partner1Id);
        String token1 = jwtService.issueAccess(partner1Id);

        // partner 2 (new) -> active + online
        String partner2Id = java.util.UUID.randomUUID().toString();
        jdbc.update("INSERT INTO partners (id, partner_code, full_name, phone, city_id, vehicle_type, status, kyc_status, is_online, referral_code, password_hash) " +
                        "VALUES (?::uuid, ?, ?, ?, ?, 'motorbike', 'active', 'verified', true, ?, 'unused')",
                partner2Id, "TST-" + java.util.UUID.randomUUID(), "Partner Two",
                "+919" + java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 9), cityId, "REF-" + java.util.UUID.randomUUID());
        String token2 = jwtService.issueAccess(partner2Id);

        // seller-confirmed, unassigned 'created' order
        String orderId = java.util.UUID.randomUUID().toString();
        jdbc.update("INSERT INTO orders (id, order_code, hub_id, partner_id, status, customer_name, customer_phone, drop_address, drop_lat, drop_lng, " +
                        "distance_km, delivery_code_hash, pay_base_paise, pay_distance_paise, tip_paise, seller_confirmed_at) " +
                        "VALUES (?::uuid, 'VPN-'||lpad(nextval('order_number_seq')::text,5,'0'), ?::uuid, NULL, 'created', 'Available Customer', '+919000000000', " +
                        "'9 Available Street', 13.05, 80.25, 2.5, 'x', 4000, 1000, 0, now())",
                orderId, hubId);

        // it is visible as available to partner 1 before acceptance
        ResponseEntity<Map> avail = get("/v1/orders/available?limit=100", token1);
        ok(avail, 200);
        @SuppressWarnings("unchecked")
        java.util.List<Map<String, Object>> availList = (java.util.List<Map<String, Object>>) avail.getBody().get("orders");
        boolean seen = availList.stream().anyMatch(o -> orderId.equals(o.get("id")));
        assertTrue(seen, "seller-confirmed unassigned order should be available");
        assertFalse(String.valueOf(avail.getBody()).contains("delivery_code_hash"), "no delivery_code_hash exposed");

        // fire two simultaneous accepts, but DETERMINISTICALLY synchronize both AFTER their initial UNLOCKED order read.
        // (test-only spy on Db.one; production locking + guarded UPDATE unchanged; nothing weakened.)
        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        java.util.concurrent.CountDownLatch bothReadAvailable = new java.util.concurrent.CountDownLatch(2);
        java.util.concurrent.CountDownLatch releaseToClaim = new java.util.concurrent.CountDownLatch(1);
        org.mockito.Mockito.doAnswer(invocation -> {
            Object sql = invocation.getArgument(0);
            Object result = invocation.callRealMethod();
            // only intercept the INITIAL unlocked read of THIS order (not SELECT ... FOR UPDATE, not UPDATE...RETURNING)
            if (sql != null
                    && "SELECT * FROM orders WHERE id = ?".equals(sql.toString())
                    && result instanceof java.util.Map<?, ?> m
                    && orderId.equals(String.valueOf(m.get("id")))) {
                bothReadAvailable.countDown();           // this request has observed the order (as available)
                releaseToClaim.await();                  // wait until BOTH requests have observed it before claiming
            }
            return result;
        }).when(dbSpy).one(org.mockito.ArgumentMatchers.anyString(), org.mockito.ArgumentMatchers.any(Object[].class));

        java.util.List<java.util.concurrent.Future<Integer>> futures = new java.util.ArrayList<>();
        futures.add(pool.submit(() -> post("/v1/orders/" + orderId + "/accept", Map.of(), token1, null).getStatusCode().value()));
        futures.add(pool.submit(() -> post("/v1/orders/" + orderId + "/accept", Map.of(), token2, null).getStatusCode().value()));
        // both requests have done their initial read; release both together to race on SELECT FOR UPDATE + guarded UPDATE
        assertTrue(bothReadAvailable.await(30, java.util.concurrent.TimeUnit.SECONDS), "both partners observed order available");
        releaseToClaim.countDown();
        int s1 = futures.get(0).get();
        int s2 = futures.get(1).get();
        pool.shutdown();

        int oks = (s1 == 200 ? 1 : 0) + (s2 == 200 ? 1 : 0);
        int conflicts = (s1 == 409 ? 1 : 0) + (s2 == 409 ? 1 : 0);
        assertEquals(1, oks, "exactly one partner accepts; statuses=" + s1 + "," + s2);
        assertEquals(1, conflicts, "exactly one partner gets 409; statuses=" + s1 + "," + s2);

        // DB consistent: accepted, exactly one partner, timestamps set
        String status = jdbc.queryForObject("SELECT status::text FROM orders WHERE id = ?::uuid", String.class, orderId);
        assertEquals("accepted", status);
        Long assignedPartners = jdbc.queryForObject(
                "SELECT count(DISTINCT partner_id) FROM orders WHERE id = ?::uuid AND partner_id IS NOT NULL", Long.class, orderId);
        assertEquals(1L, assignedPartners);
        String winner = jdbc.queryForObject("SELECT partner_id::text FROM orders WHERE id = ?::uuid", String.class, orderId);
        assertTrue(winner.equals(partner1Id) || winner.equals(partner2Id));
        assertNotNull(jdbc.queryForObject("SELECT assigned_at FROM orders WHERE id = ?::uuid", java.time.OffsetDateTime.class, orderId));
        assertNotNull(jdbc.queryForObject("SELECT accepted_at FROM orders WHERE id = ?::uuid", java.time.OffsetDateTime.class, orderId));

        // order_events: assigned + accepted recorded once for the winner
        Long acceptedEvents = jdbc.queryForObject("SELECT count(*) FROM order_events WHERE order_id = ?::uuid AND status = 'accepted'", Long.class, orderId);
        assertEquals(1L, acceptedEvents);
        Long assignedEvents = jdbc.queryForObject("SELECT count(*) FROM order_events WHERE order_id = ?::uuid AND status = 'assigned'", Long.class, orderId);
        assertTrue(assignedEvents >= 1L);

        // no longer available to other partners; visible in winner's my-orders
        ResponseEntity<Map> availAfter = get("/v1/orders/available?limit=100", token1);
        assertFalse(((java.util.List<?>) availAfter.getBody().get("orders")).stream().anyMatch(o -> orderId.equals(((Map<?, ?>) o).get("id"))));
        ok(getList("/v1/orders?tab=active", winner.equals(partner1Id) ? token1 : token2), 200);
    }
}