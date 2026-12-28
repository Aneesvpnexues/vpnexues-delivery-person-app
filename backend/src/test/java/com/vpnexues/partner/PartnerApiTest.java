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
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import java.util.Set;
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
        r.add("app.upload-dir", () -> "target/test-document-uploads");
    }

    @Autowired
    TestRestTemplate rest;

    @Autowired
    org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Autowired
    com.vpnexues.partner.security.JwtService jwtService;

    @Autowired
    com.vpnexues.partner.service.AuthService authService;

    @MockitoSpyBean
    com.vpnexues.partner.common.Db dbSpy;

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
    void partnerSessionCanAccessProtectedProfile() {
        String partnerId = jdbc.queryForObject("SELECT id::text FROM partners WHERE phone = '+919876543210'", String.class);
        Map<String, Object> session = authService.issueTokens(partnerId);
        partnerToken = String.valueOf(session.get("accessToken"));
        assertNotNull(partnerToken);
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
    @Order(9)
    void settingsRecoverMissingRowAndPreservePartialUpdates() {
        String partnerId = (String) get("/v1/me", partnerToken).getBody().get("id");
        jdbc.update("DELETE FROM partner_settings WHERE partner_id = ?::uuid", partnerId);
        ResponseEntity<Map> off = patch("/v1/me/settings", Map.of("voiceNavigation", false), partnerToken);
        ok(off, 200);
        assertEquals(false, off.getBody().get("voiceNavigation"));
        ok(patch("/v1/me/settings", Map.of("dataSaver", false), partnerToken), 200);
        Map<?, ?> saved = get("/v1/me/settings", partnerToken).getBody();
        assertEquals(false, saved.get("voiceNavigation"));
        assertEquals(false, saved.get("dataSaver"));
        ok(patch("/v1/me/settings", Map.of("voiceNavigation", true), partnerToken), 200);
        assertEquals(true, get("/v1/me/settings", partnerToken).getBody().get("voiceNavigation"));
        assertEquals(false, get("/v1/me/settings", partnerToken).getBody().get("dataSaver"));
        ok(get("/v1/me/settings", null), 401);
    }

    @Test
    @Order(10)
    void contactUpdateKeepsIdentityAndValidates() {
        ResponseEntity<Map> added = post("/v1/emergency-contacts",
                Map.of("name", "Test Contact", "relationship", "friend", "phone", "+919876543210"), partnerToken, null);
        ok(added, 201);
        String id = (String) added.getBody().get("id");
        String route = "/v1/emergency-contacts/" + id;
        Map<String, String> update = Map.of("name", "Anne-Marie", "relationship", "sibling", "phone", "+442079460958");
        ResponseEntity<Map> updated = patch(route, update, partnerToken);
        ok(updated, 200);
        assertEquals(id, updated.getBody().get("id"));
        assertEquals("Anne-Marie", updated.getBody().get("name"));
        ok(patch(route, Map.of("name", "123", "relationship", "sibling", "phone", "+442079460958"), partnerToken), 400);
        ok(patch(route, Map.of("name", "Valid Name", "relationship", "sibling", "phone", "bad"), partnerToken), 400);
        ok(patch("/v1/emergency-contacts/" + UUID.randomUUID(), update, partnerToken), 404);
        ok(patch(route, update, null), 401);
        List<?> contacts = getList("/v1/emergency-contacts", partnerToken).getBody();
        assertTrue(contacts.stream().anyMatch(c -> c instanceof Map<?, ?> m && id.equals(m.get("id")) && "Anne-Marie".equals(m.get("name"))));
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(partnerToken);
        ok(rest.exchange(route, HttpMethod.DELETE, new HttpEntity<>(headers), Map.class), 200);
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
        assertEquals(1, jdbc.queryForObject(
                "SELECT count(*) FROM notifications WHERE partner_id = ?::uuid AND action_url = ? AND title = ?",
                Integer.class, partnerId, "/orders/" + newId, "New order assigned"));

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

        ResponseEntity<Map> contact = post("/v1/emergency-contacts",
                Map.of("name", "Other Contact", "relationship", "friend", "phone", "+919876543210"), otherToken, null);
        ok(contact, 201);
        ok(patch("/v1/emergency-contacts/" + contact.getBody().get("id"),
                Map.of("name", "Changed Contact", "relationship", "parent", "phone", "+919876543210"), partnerToken), 404);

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
    @Order(13)
    void emailAndLanguagePersistWithoutChangingVoice() {
        ok(patch("/v1/me/settings", Map.of("voiceNavigation", false), partnerToken), 200);
        ok(patch("/v1/me", Map.of("email", " partner-test@example.com ", "language", "ta"), partnerToken), 200);
        Map<?, ?> profile = get("/v1/me", partnerToken).getBody();
        assertEquals("partner-test@example.com", profile.get("email"));
        assertEquals("ta", profile.get("language"));
        assertEquals(false, get("/v1/me/settings", partnerToken).getBody().get("voiceNavigation"));
        String partnerId = (String) profile.get("id");
        jdbc.update("UPDATE partners SET email = ? WHERE id = (SELECT id FROM partners WHERE id <> ?::uuid LIMIT 1)",
                "other-test@example.com", partnerId);
        ResponseEntity<Map> conflict = patch("/v1/me", Map.of("email", "other-test@example.com"), partnerToken);
        ok(conflict, 409);
        assertEquals("EMAIL_IN_USE", ((Map<?, ?>) conflict.getBody().get("error")).get("code"));
        ok(patch("/v1/me", Map.of("email", ""), partnerToken), 200);
        assertNull(get("/v1/me", partnerToken).getBody().get("email"));
    }

    @Test
    @Order(99)
    void onlyOnePartnerCanClaimASellerConfirmedAvailableOrder() throws Exception {
        String hubId = jdbc.queryForObject("SELECT id::text FROM hubs WHERE is_active ORDER BY name LIMIT 1", String.class);
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities ORDER BY id LIMIT 1", Integer.class);
        String partner1Id = jdbc.queryForObject("SELECT id::text FROM partners ORDER BY created_at LIMIT 1", String.class);
        assertNotNull(hubId);
        assertNotNull(cityId);
        assertNotNull(partner1Id);
        jdbc.update("UPDATE partners SET status='active', kyc_status='verified', is_online=true WHERE id = ?::uuid", partner1Id);
        String token1 = jwtService.issueAccess(partner1Id);

        String partner2Id = UUID.randomUUID().toString();
        jdbc.update("INSERT INTO partners (id, partner_code, full_name, phone, city_id, vehicle_type, status, kyc_status, is_online, referral_code, password_hash) " +
                        "VALUES (?::uuid, ?, ?, ?, ?, 'motorbike', 'active', 'verified', true, ?, 'unused')",
                partner2Id, "TST-" + UUID.randomUUID(), "Available Order Partner",
                "+919" + UUID.randomUUID().toString().replace("-", "").substring(0, 9),
                cityId, "REF-" + UUID.randomUUID());
        String token2 = jwtService.issueAccess(partner2Id);

        String availableOrderId = UUID.randomUUID().toString();
        jdbc.update("INSERT INTO orders (id, order_code, hub_id, partner_id, status, customer_name, customer_phone, drop_address, drop_lat, drop_lng, " +
                        "distance_km, delivery_code_hash, pay_base_paise, pay_distance_paise, tip_paise, seller_confirmed_at) " +
                        "VALUES (?::uuid, 'VPN-'||lpad(nextval('order_number_seq')::text,5,'0'), ?::uuid, NULL, 'created', 'Available Customer', '+919000000000', " +
                        "'9 Available Street', 13.05, 80.25, 2.5, 'test-hash', 4000, 1000, 0, now())",
                availableOrderId, hubId);

        ResponseEntity<Map> available = get("/v1/orders/available?limit=100", token1);
        ok(available, 200);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> orders = (List<Map<String, Object>>) available.getBody().get("orders");
        assertTrue(orders.stream().anyMatch(row -> availableOrderId.equals(row.get("id"))));
        assertFalse(String.valueOf(available.getBody()).contains("test-hash"));
        assertFalse(String.valueOf(available.getBody()).contains("delivery_code_hash"));

        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        java.util.concurrent.CountDownLatch bothRead = new java.util.concurrent.CountDownLatch(2);
        java.util.concurrent.CountDownLatch release = new java.util.concurrent.CountDownLatch(1);
        org.mockito.Mockito.doAnswer(invocation -> {
            Object sql = invocation.getArgument(0);
            Object result = invocation.callRealMethod();
            if ("SELECT * FROM orders WHERE id = ?".equals(String.valueOf(sql))
                    && result instanceof Map<?, ?> row
                    && availableOrderId.equals(String.valueOf(row.get("id")))) {
                bothRead.countDown();
                release.await();
            }
            return result;
        }).when(dbSpy).one(org.mockito.ArgumentMatchers.anyString(), org.mockito.ArgumentMatchers.any(Object[].class));

        try {
            java.util.concurrent.Future<Integer> first = pool.submit(() ->
                    post("/v1/orders/" + availableOrderId + "/accept", Map.of(), token1, null).getStatusCode().value());
            java.util.concurrent.Future<Integer> second = pool.submit(() ->
                    post("/v1/orders/" + availableOrderId + "/accept", Map.of(), token2, null).getStatusCode().value());
            assertTrue(bothRead.await(30, java.util.concurrent.TimeUnit.SECONDS), "both claimants read the available order");
            release.countDown();
            int status1 = first.get();
            int status2 = second.get();
            assertEquals(1, (status1 == 200 ? 1 : 0) + (status2 == 200 ? 1 : 0));
            assertEquals(1, (status1 == 409 ? 1 : 0) + (status2 == 409 ? 1 : 0));
        } finally {
            release.countDown();
            pool.shutdownNow();
        }

        assertEquals("accepted", jdbc.queryForObject("SELECT status::text FROM orders WHERE id = ?::uuid", String.class, availableOrderId));
        assertEquals(1L, jdbc.queryForObject("SELECT count(DISTINCT partner_id) FROM orders WHERE id = ?::uuid AND partner_id IS NOT NULL", Long.class, availableOrderId));
        assertEquals(1L, jdbc.queryForObject("SELECT count(*) FROM order_events WHERE order_id = ?::uuid AND status = 'accepted'", Long.class, availableOrderId));
        ResponseEntity<Map> after = get("/v1/orders/available?limit=100", token1);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> remaining = (List<Map<String, Object>>) after.getBody().get("orders");
        assertFalse(remaining.stream().anyMatch(row -> availableOrderId.equals(row.get("id"))));
    }

    @Test
    @Order(20)
    void documentLifecycleProtectsVerifiedRecords() {
        String pid = jdbc.queryForObject("SELECT id::text FROM partners WHERE phone = '+919876543210'", String.class);
        String id = jdbc.queryForObject(
                "INSERT INTO partner_documents(partner_id,type,status,valid_until,submitted_at) VALUES (?::uuid,'driving_licence','verified',current_date-1,now()) RETURNING id::text",
                String.class, pid);
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(partnerToken);
        ResponseEntity<Map> deletion = rest.exchange("/v1/documents/" + id, HttpMethod.DELETE,
                new HttpEntity<>(headers), Map.class);
        ok(deletion, 409);
        ok(post("/v1/documents/" + id + "/correction", Map.of("reason","Name correction","description","Please review spelling"), null, null), 401);
        ResponseEntity<Map> ticket = post("/v1/documents/" + id + "/correction",
                Map.of("reason","Name correction","description","Please review spelling"), partnerToken, null);
        ok(ticket, 200);
        ResponseEntity<Map> duplicate = post("/v1/documents/" + id + "/correction",
                Map.of("reason","Name correction","description","Please review spelling"), partnerToken, null);
        assertEquals(ticket.getBody().get("id"), duplicate.getBody().get("id"));
        assertEquals(id, jdbc.queryForObject("SELECT document_id::text FROM support_tickets WHERE id=?::uuid",
                String.class, ticket.getBody().get("id")));

        String key = "partners/" + pid + "/documents/driving_licence/single-" + java.util.UUID.randomUUID() + ".jpg";
        HttpHeaders uploadHeaders = new HttpHeaders();
        uploadHeaders.setBearerAuth(partnerToken);
        uploadHeaders.setContentType(MediaType.IMAGE_JPEG);
        ResponseEntity<Map> upload = rest.exchange("/v1/documents/upload?key=" + key, HttpMethod.PUT,
                new HttpEntity<>(new byte[]{(byte)0xff,(byte)0xd8,(byte)0xff,1}, uploadHeaders), Map.class);
        ok(upload, 200);
        Map<String,Object> body = Map.of("s3Keys", List.of(key), "validUntil", java.time.LocalDate.now().plusYears(1).toString());
        ok(post("/v1/documents/driving_licence/submit",
                Map.of("s3Keys", List.of(key), "validUntil", java.time.LocalDate.now().minusDays(1).toString()), partnerToken, null), 400);
        Integer cityId = jdbc.queryForObject("SELECT id FROM cities ORDER BY id LIMIT 1", Integer.class);
        String otherPartnerId = java.util.UUID.randomUUID().toString();
        jdbc.update("INSERT INTO partners (id, partner_code, full_name, phone, city_id, vehicle_type, " +
                        "status, kyc_status, referral_code, password_hash) VALUES (?::uuid, ?, ?, ?, ?, 'motorbike', " +
                        "'active', 'verified', ?, 'unused')",
                otherPartnerId, "TST-" + java.util.UUID.randomUUID(), "Other Document Partner",
                "+919" + java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 9),
                cityId, "REF-" + java.util.UUID.randomUUID());
        String otherToken = jwtService.issueAccess(otherPartnerId);
        ok(post("/v1/documents/" + id + "/correction", Map.of("reason","Name correction","description","Please review spelling"), otherToken, null), 404);
        var first = java.util.concurrent.CompletableFuture.supplyAsync(() -> post("/v1/documents/driving_licence/submit", body, partnerToken, null));
        var second = java.util.concurrent.CompletableFuture.supplyAsync(() -> post("/v1/documents/driving_licence/submit", body, partnerToken, null));
        var responses = List.of(first.join(), second.join());
        assertEquals(Set.of(201, 409), responses.stream().map(r -> r.getStatusCode().value()).collect(java.util.stream.Collectors.toSet()));
        ResponseEntity<Map> renewal = responses.stream().filter(r -> r.getStatusCode().value() == 201).findFirst().orElseThrow();
        ok(post("/v1/documents/driving_licence/submit", body, partnerToken, null), 409);
        String version = renewal.getBody().get("id").toString();
        ok(post("/v1/admin/document-versions/" + version + "/review", Map.of("decision","approve"), partnerToken, null), 403);
        assertEquals("verified", jdbc.queryForObject("SELECT status::text FROM partner_documents WHERE id=?::uuid", String.class, id));
        ok(post("/v1/admin/document-versions/" + version + "/review", Map.of("decision","reject","reason","Image unclear"), adminToken, null), 200);
        assertEquals("rejected", jdbc.queryForObject("SELECT status::text FROM document_versions WHERE id=?::uuid", String.class, version));
        String nextKey = "partners/" + pid + "/documents/driving_licence/single-" + java.util.UUID.randomUUID() + ".jpg";
        ok(rest.exchange("/v1/documents/upload?key=" + nextKey, HttpMethod.PUT,
                new HttpEntity<>(new byte[]{(byte)0xff,(byte)0xd8,(byte)0xff,2}, uploadHeaders), Map.class), 200);
        ResponseEntity<Map> retry = post("/v1/documents/driving_licence/submit",
                Map.of("s3Keys",List.of(nextKey),"validUntil",java.time.LocalDate.now().plusYears(1).toString()), partnerToken, null);
        ok(retry, 201);
        String nextVersion = retry.getBody().get("id").toString();
        ok(post("/v1/admin/document-versions/" + nextVersion + "/review", Map.of("decision","approve"), adminToken, null), 200);
        ok(post("/v1/admin/document-versions/" + nextVersion + "/review", Map.of("decision","approve"), adminToken, null), 409);
        assertEquals(2, jdbc.queryForObject("SELECT count(*) FROM document_versions WHERE document_id=?::uuid AND status='verified'", Integer.class, id));
    }

    @Test
    @Order(21)
    void partialDocumentReviewDoesNotVerifyMissingRequirements() {
        String pid = jdbc.queryForObject("SELECT id::text FROM partners WHERE phone='+919876543210'", String.class);
        jdbc.update("UPDATE partners SET kyc_status='in_review' WHERE id=?::uuid", pid);
        String id = jdbc.queryForObject("INSERT INTO partner_documents(partner_id,type,status) VALUES (?::uuid,'pucc','in_review') RETURNING id::text",
                String.class, pid);
        ok(post("/v1/admin/documents/" + id + "/review", Map.of("decision","approve"), adminToken, null), 200);
        assertEquals("in_review", jdbc.queryForObject("SELECT kyc_status::text FROM partners WHERE id=?::uuid", String.class, pid));
    }
}
