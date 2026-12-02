package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.common.Json;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.security.CurrentUser;
import com.vpnexues.partner.web.dto.Dtos;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Service
public class OrderService {
    private static final String LIST_COLS = "o.id, o.order_code, o.status, o.customer_name, o.drop_address, o.distance_km, " +
            "o.eta_minutes, o.scheduled_for, (o.pay_base_paise + o.pay_distance_paise + o.tip_paise) AS earning_paise, " +
            "o.created_at, o.delivered_at, h.name AS hub_name, " +
            "(SELECT count(*) FROM order_crates c WHERE c.order_id = o.id) AS crate_count";
    private static final Set<String> TABS = Set.of("active", "upcoming", "completed");
    private static final Set<String> RANGES = Set.of("today", "week", "month", "all");

    private final Db db;
    private final CurrentUser current;
    private final AppProperties props;

    public OrderService(Db db, CurrentUser current, AppProperties props) {
        this.db = db;
        this.current = current;
        this.props = props;
    }

    private static String uuid(String id) {
        try {
            return java.util.UUID.fromString(id).toString();
        } catch (Exception e) {
            throw ApiException.notFound("Order");
        }
    }

    public List<Map<String, Object>> list(String tab, String range, int limit) {
        String t = tab == null ? "active" : tab;
        String r = range == null ? "today" : range;
        if (!TABS.contains(t)) throw ApiException.badRequest("INVALID_TAB", "Choose active, upcoming or completed");
        if (!RANGES.contains(r)) throw ApiException.badRequest("INVALID_RANGE", "Choose today, week, month or all");
        if (limit < 1 || limit > 100) {
            throw ApiException.badRequest("INVALID_LIMIT", "Limit must be between 1 and 100");
        }

        String where;
        String order;
        List<Object> args = new ArrayList<>();
        args.add(current.partnerId());
        switch (t) {
            case "upcoming" -> {
                where = "o.status IN ('assigned','accepted') AND o.scheduled_for > now() + interval '30 minutes'";
                order = "COALESCE(o.scheduled_for, o.created_at)";
            }
            case "completed" -> {
                where = "o.status IN ('delivered','cancelled')";
                if (!"all".equals(r)) {
                    String unit = "today".equals(r) ? "day" : r;
                    where += " AND COALESCE(o.delivered_at, o.cancelled_at) >= date_trunc('" + unit + "', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata'";
                }
                order = "COALESCE(o.delivered_at, o.cancelled_at) DESC";
            }
            default -> {
                where = "o.status IN ('assigned','accepted','at_pickup','picked_up','arrived') " +
                        "AND (o.scheduled_for IS NULL OR o.scheduled_for <= now() + interval '30 minutes')";
                order = "COALESCE(o.scheduled_for, o.created_at)";
            }
        }
        args.add(limit);
        return db.query("SELECT " + LIST_COLS + " FROM orders o JOIN hubs h ON h.id = o.hub_id " +
                "WHERE o.partner_id = ? AND " + where + " ORDER BY " + order + " LIMIT ?", args.toArray());
    }

    public Map<String, Object> detail(String id) {
        String pid = current.partnerId();
        String oid = uuid(id);
        Map<String, Object> o = db.one(
                "SELECT o.id, o.order_code, o.status, o.customer_name, o.drop_address, o.drop_lat, o.drop_lng, o.drop_instructions, " +
                        "o.leave_at_door, o.distance_km, o.eta_minutes, o.scheduled_for, o.pay_base_paise, o.pay_distance_paise, o.tip_paise, " +
                        "o.seller_confirmed_at, o.assigned_at, o.accepted_at, o.hub_id, o.partner_id, " +
                        "'+91 ••••• ' || right(o.customer_phone, 5) AS customer_phone_masked, " +
                        "json_build_object('id', h.id, 'name', h.name, 'address', h.address, 'lat', h.lat, 'lng', h.lng) AS pickup, " +
                        "COALESCE((SELECT json_agg(json_build_object('id', c.id, 'position', c.position, 'label', c.label, 'weightGrams', c.weight_grams, " +
                        "'scanned', c.scanned_at IS NOT NULL, 'trialQr', CASE WHEN ? THEN c.qr_code END) ORDER BY c.position) " +
                        "FROM order_crates c WHERE c.order_id = o.id), '[]') AS crates, " +
                        "COALESCE((SELECT json_agg(json_build_object('status', e.status, 'at', e.created_at) ORDER BY e.created_at, e.id) " +
                        "FROM order_events e WHERE e.order_id = o.id), '[]') AS timeline " +
                        "FROM orders o JOIN hubs h ON h.id = o.hub_id " +
                        "WHERE o.id = ? AND (" +
                        "  o.partner_id = ? OR (" +
                        "    o.partner_id IS NULL AND o.status = 'created' AND o.seller_confirmed_at IS NOT NULL " +
                        "    AND h.is_active AND (o.scheduled_for IS NULL OR o.scheduled_for <= now() + interval '30 minutes')" +
                        "  )" +
                        ")",
                props.trialMode(), oid, pid);
        if (o == null) throw ApiException.notFound("Order");
        // Eligible partner may view an unassigned, seller-confirmed available order before accepting.
        Object orderPartnerId = o.get("partnerId");
        if (orderPartnerId == null && !pid.equals(String.valueOf(orderPartnerId)) && !eligibleAvailable(o, pid)) {
            throw ApiException.notFound("Order");
        }
        return o;
    }

    private Map<String, Object> myOrder(String id, String pid) {
        Map<String, Object> o = db.one("SELECT * FROM orders WHERE id = ? AND partner_id = ? FOR UPDATE", id, pid);
        if (o == null) throw ApiException.notFound("Order");
        return o;
    }

    private void transition(Map<String, Object> order, String to, Set<String> from, String pid,
                            String col, Double lat, Double lng, String note) {
        String status = String.valueOf(order.get("status"));
        if (!from.contains(status)) {
            throw ApiException.conflict("BAD_ORDER_STATE", "Order is " + status + "; cannot move to " + to);
        }
        String sql = "UPDATE orders SET status = ?::order_status" + (col == null ? "" : ", " + col + " = now()") + " WHERE id = ?";
        db.update(sql, to, order.get("id"));
        db.update("INSERT INTO order_events (order_id, status, actor, lat, lng, note) VALUES (?, ?::order_status, ?, ?, ?, ?)",
                order.get("id"), to, "partner:" + pid, lat, lng, note);
    }

    /**
     * Accept an order. Preserves existing assigned→accepted; ALSO atomically claims a
     * seller-confirmed, unassigned available order. Final DB status = 'accepted'.
     * Entire operation in ONE db.inTx; order row locked FOR UPDATE; guarded UPDATE
     * prevents two partners accepting the same order; loser gets HTTP 409 ALREADY_ASSIGNED.
     * partner id is taken from CurrentUser.partnerId(), never from the request.
     */
    public Map<String, Object> accept(String id) {
        String pid = current.partnerId();                 // authenticated partner; NOT from request
        String oid = uuid(id);
        java.util.concurrent.atomic.AtomicReference<Map<String, Object>> result = new java.util.concurrent.atomic.AtomicReference<>();

        // ONE db.inTx; (1) initial unlocked snapshot, (2) SELECT FOR UPDATE + fresh re-read, (3) guarded UPDATE.
        // NOT trusting `before` for final authorization/assignment; recheck latest DB under lock. READ COMMITTED re-evaluates WHERE after wait.
        db.inTx((Runnable) () -> {
            // ---- (1) initial UNLOCKED snapshot (request-start state) ----
            Map<String, Object> before = db.one("SELECT * FROM orders WHERE id = ?", oid);
            if (before == null) throw ApiException.notFound("Order");
            String s0 = String.valueOf(before.get("status"));
            Object p0 = before.get("partnerId");

            // order already assigned to ANOTHER partner before this request starts -> 404 NOT_FOUND (no info leak)
            if (p0 != null && !pid.equals(String.valueOf(p0))) throw ApiException.notFound("Order");

            boolean initiallyAssignedToMe = pid.equals(String.valueOf(p0)) && "assigned".equals(s0);
            // initial availability snapshot uses EXISTING rules (partner_id null + created + seller_confirmed + hub + scheduled + eligible)
            boolean initiallyAvailable = p0 == null && "created".equals(s0)
                    && before.get("sellerConfirmedAt") != null && eligibleAvailable(before, pid);

            if (!initiallyAvailable && !initiallyAssignedToMe) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be accepted");
            }

            // ---- (2) acquire row lock + FRESH re-read after any blocking wait ----
            Map<String, Object> locked = db.one("SELECT * FROM orders WHERE id = ? FOR UPDATE", oid);
            if (locked == null) throw ApiException.notFound("Order");
            String status = String.valueOf(locked.get("status"));
            Object partnerId = locked.get("partnerId");

            // recheck latest authorization + state under lock; do NOT rely on `before`
            if (partnerId != null && !pid.equals(String.valueOf(partnerId))) {
                // claimed by another partner while we were waiting / between checks:
                // if it was available or ours at request start -> 409; otherwise unauthorized -> 404
                if (initiallyAvailable || initiallyAssignedToMe) {
                    throw ApiException.conflict("ALREADY_ASSIGNED", "Another partner has already accepted this order");
                }
                throw ApiException.notFound("Order");
            }

            // ---- PRESERVE existing assigned -> accepted (recheck under lock) ----
            if (initiallyAssignedToMe && pid.equals(String.valueOf(partnerId)) && "assigned".equals(status)) {
                transition(locked, "accepted", Set.of("assigned"), pid, "accepted_at", null, null, null);
                result.set(Json.map("status", "accepted"));  // DB status == accepted
                return;
            }

            // ---- claim seller-confirmed unassigned -> accepted ----
            if (initiallyAvailable && partnerId == null && "created".equals(status)
                    && locked.get("sellerConfirmedAt") != null
                    && eligibleAvailable(locked, pid)) {

                // ONE guarded atomic UPDATE; final DB status='accepted'; assigned_at + accepted_at set.
                Map<String, Object> claimed = db.one(
                        "UPDATE orders " +
                                "SET partner_id = ?, " +
                                "    status = 'accepted'::order_status, " +
                                "    assigned_at = now(), " +
                                "    accepted_at = now() " +
                                "WHERE id = ? " +
                                "  AND partner_id IS NULL " +
                                "  AND status = 'created'::order_status " +
                                "  AND seller_confirmed_at IS NOT NULL " +
                                "RETURNING *", pid, oid);

                if (claimed == null) {                     // lost race / no longer unassigned
                    throw ApiException.conflict("ALREADY_ASSIGNED", "Another partner has already accepted this order");
                }

                // append-only timeline; only after successful claim; created -> assigned -> accepted
                db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, 'assigned'::order_status, ?, ?)",
                        oid, "partner:" + pid, "Claimed available order");
                db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, 'accepted'::order_status, ?, ?)",
                        oid, "partner:" + pid, null);

                notifyOrder(oid, pid, "Order accepted", "You accepted order #" + claimed.get("orderCode"), "/orders/" + oid);
                result.set(Json.map("status", "accepted"));  // DB status == accepted
                return;
            }

            // ---- everything else ----
            if (partnerId != null && !pid.equals(String.valueOf(partnerId))) {
                // unauthorized partner: order belongs to another partner -> NOT_FOUND (preserves myOrder semantics + security;
                // does NOT affect the genuine first-partner-wins concurrency conflict, which returns 409 ALREADY_ASSIGNED on claim==null)
                throw ApiException.notFound("Order");
            }
            throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be accepted");
        });

        return result.get();
    }

    private static boolean isCancelledOrCompleted(String status) {
        return Set.of("cancelled", "delivered", "accepted", "at_pickup", "picked_up", "arrived", "assigned").contains(status);
    }

    /**
     * GET /v1/orders/available: seller-confirmed, ready, UNASSIGNED orders for an eligible partner.
     * partner id from CurrentUser.partnerId(). Never returns delivery_code_hash or raw customer phone.
     */
    public Map<String, Object> available(int limit, int offset) {
        String pid = current.partnerId();
        if (limit < 1 || limit > 100) throw ApiException.badRequest("INVALID_LIMIT", "Limit must be between 1 and 100");
        if (offset < 0) throw ApiException.badRequest("INVALID_OFFSET", "Offset must be >= 0");

        String eligible = partnerEligibilitySql("p");
        String safeCols =
                "o.id, o.order_code, o.status, o.customer_name, o.drop_address, o.distance_km, o.eta_minutes, " +
                "o.scheduled_for, o.pay_base_paise, o.pay_distance_paise, o.tip_paise, " +
                "(o.pay_base_paise + o.pay_distance_paise + o.tip_paise) AS earning_paise, " +
                "o.created_at, o.seller_confirmed_at, o.hub_id, h.name AS hub_name, " +
                "o.drop_lat, o.drop_lng, o.drop_instructions, o.leave_at_door, " +
                "'+91 ••••• ' || right(o.customer_phone, 5) AS customer_phone_masked, " +
                "json_build_object('id', h.id, 'name', h.name, 'address', h.address, 'lat', h.lat, 'lng', h.lng) AS pickup, " +
                "(SELECT count(*) FROM order_crates c WHERE c.order_id = o.id) AS crate_count";
        // NOTE: customer phone masked only; delivery_code_hash intentionally NOT selected.

        String where =
                "o.partner_id IS NULL " +
                "AND o.seller_confirmed_at IS NOT NULL " +
                "AND o.status = 'created'::order_status " +
                "AND o.status NOT IN ('cancelled','delivered','accepted','at_pickup','picked_up','arrived','assigned') " +
                "AND h.is_active = true " +
                "AND (o.scheduled_for IS NULL OR o.scheduled_for <= now() + interval '30 minutes') " +
                "AND " + eligible;

        String fromJoin = "FROM orders o JOIN hubs h ON h.id = o.hub_id JOIN partners p ON p.id = ? ";

        List<Map<String, Object>> orders = db.query(
                "SELECT " + safeCols + " " + fromJoin + "WHERE " + where + " " +
                        "ORDER BY COALESCE(o.scheduled_for, o.created_at), o.created_at LIMIT ? OFFSET ?",
                pid, limit, offset);
        Object totalObj = db.scalar("SELECT count(*) " + fromJoin + "WHERE " + where, pid);
        long total = totalObj instanceof Number n ? n.longValue() : 0L;
        return Json.map("orders", orders, "total", total, "limit", limit, "offset", offset);
    }

    /**
     * reusable eligibility predicate.
     * Mandatory first release: partner active + online. KYC: apply kyc_status='verified' here too if business requires
     * (not enforced by default to avoid breaking partners; flag for business rules). Optional hub/city/radius separate.
     */
    private static String partnerEligibilitySql(String p) {
        return p + ".status = 'active' AND " + p + ".is_online";
    }

    /** Java-side eligibility recheck for accept/detail. */
    private boolean eligibleAvailable(Map<String, Object> order, String pid) {
        Map<String, Object> p = db.one(
                "SELECT p.id FROM partners p WHERE p.id = ? AND p.status = 'active' AND p.is_online", pid);
        if (p == null) return false;
        Object hubId = order.get("hubId");
        if (hubId == null) return false;
        Map<String, Object> h = db.one("SELECT h.id FROM hubs h WHERE h.id = ? AND h.is_active", hubId.toString());
        if (h == null) return false;
        return readyForDelivery(order);
    }

    /** order not cancelled/completed; not already assigned; seller-confirmed; ready. */
    private static boolean readyForDelivery(Map<String, Object> order) {
        String status = String.valueOf(order.get("status"));
        if (order.get("partnerId") != null) return false;
        if (!"created".equals(status)) return false;
        if (order.get("sellerConfirmedAt") == null) return false;
        if (isCancelledOrCompleted(status)) return false;
        Object scheduled = order.get("scheduledFor");
        if (scheduled != null) {
            try {
                java.time.Instant when = java.time.Instant.parse(scheduled.toString());
                if (when.isAfter(java.time.Instant.now().plusSeconds(1800))) return false;
            } catch (Exception ignore) {
                // unparseable scheduled value: rely on SQL-side check
            }
        }
        return true;
    }

    /**
     * PROPOSED seller-confirmation integration point (NOT an unauthenticated endpoint).
     * Seller App team must coordinate + securely invoke this (or emit an event); no SellerController/seller auth here.
     * Marks a not-cancelled, unassigned order seller-confirmed so it can appear in Available Orders.
     * Does NOT require every created order to be confirmed. Idempotent.
     */
    public Map<String, Object> confirmOrder(String id, String actor) {
        String oid = uuid(id);
        return db.inTx(() -> {
            Map<String, Object> o = db.one("SELECT * FROM orders WHERE id = ? FOR UPDATE", oid);
            if (o == null) throw ApiException.notFound("Order");
            String status = String.valueOf(o.get("status"));

            // requirement: seller confirmation only for NOT-yet-assigned orders
            if (o.get("partnerId") != null) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order is already assigned; cannot confirm available order");
            }
            // cannot confirm cancelled or completed orders
            if (Set.of("cancelled", "delivered").contains(status)) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be seller-confirmed in status " + status);
            }
            // cannot confirm already-assigned / in-progress orders (assigned, accepted, at_pickup, picked_up, arrived, ...)
            if (isCancelledOrCompleted(status)) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be seller-confirmed in status " + status);
            }

            // already confirmed -> idempotent no-op (still validates partner_id IS NULL + status above)
            if (o.get("sellerConfirmedAt") != null) {
                return Json.map("status", status, "sellerConfirmedAt", o.get("sellerConfirmedAt"), "orderId", oid);
            }
            db.update("UPDATE orders SET seller_confirmed_at = now() WHERE id = ?", oid);
            db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, ?::order_status, ?, ?)",
                    oid, status, actor == null ? "seller" : actor, "Seller confirmed");
            return Json.map("status", status, "orderId", oid);
        });
    }

    /** in-app notification (no push). */
    private void notifyOrder(String orderId, String partnerId, String title, String body, String actionUrl) {
        db.update("INSERT INTO notifications (partner_id, category, title, body, action_url) VALUES (?, 'order', ?, ?, ?)",
                partnerId, title, body, actionUrl == null ? "/orders/" + orderId : actionUrl);
    }

    public Map<String, Object> atPickup(String id, Dtos.LocBody loc) {
        String pid = current.partnerId();
        db.inTx(() -> transition(myOrder(uuid(id), pid), "at_pickup", Set.of("accepted"), pid, null, loc.lat(), loc.lng(), null));
        return Json.map("status", "at_pickup");
    }

    public Map<String, Object> scanCrate(String id, Dtos.ScanBody b) {
        String pid = current.partnerId();
        String orderId = uuid(id);
        return db.inTx(() -> {
            Map<String, Object> o = myOrder(orderId, pid);
            String status = String.valueOf(o.get("status"));
            if (!Set.of("accepted", "at_pickup").contains(status)) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Crates can only be scanned before pickup");
            }
            boolean damaged = Boolean.TRUE.equals(b.damaged());
            Map<String, Object> crate = db.one(
                    "UPDATE order_crates SET scanned_at = COALESCE(scanned_at, now()), damaged = ? " +
                            "WHERE order_id = ? AND qr_code = ? RETURNING position, label",
                    damaged, orderId, b.qrCode());
            if (crate == null) throw ApiException.badRequest("QR_MISMATCH", "This crate does not belong to this order");
            Map<String, Object> p = db.one("SELECT count(*) FILTER (WHERE scanned_at IS NOT NULL) AS scanned, count(*) AS total " +
                    "FROM order_crates WHERE order_id = ?", orderId);
            long scanned = ((Number) p.get("scanned")).longValue();
            long total = ((Number) p.get("total")).longValue();
            return Json.map("crate", crate, "scanned", scanned, "total", total, "complete", scanned == total);
        });
    }

    public Map<String, Object> pickup(String id, Dtos.LocBody loc) {
        String pid = current.partnerId();
        String orderId = uuid(id);
        db.inTx(() -> {
            Map<String, Object> o = myOrder(orderId, pid);
            Map<String, Object> p = db.one("SELECT count(*) FILTER (WHERE scanned_at IS NULL) AS missing, " +
                    "count(*) FILTER (WHERE damaged) AS damaged FROM order_crates WHERE order_id = ?", orderId);
            long missing = ((Number) p.get("missing")).longValue();
            long damaged = ((Number) p.get("damaged")).longValue();
            if (missing > 0) throw ApiException.badRequest("CRATES_NOT_SCANNED", missing + " crate(s) still need scanning");
            if (damaged > 0) throw ApiException.badRequest("CRATE_DAMAGED", "A crate is damaged — report it to the hub before picking up");
            transition(o, "picked_up", Set.of("accepted", "at_pickup"), pid, "picked_up_at", loc.lat(), loc.lng(), null);
            return null;
        });
        return Json.map("status", "picked_up");
    }

    public Map<String, Object> arrive(String id, Dtos.LocBody loc) {
        String pid = current.partnerId();
        db.inTx(() -> transition(myOrder(uuid(id), pid), "arrived", Set.of("picked_up"), pid, "arrived_at", loc.lat(), loc.lng(), null));
        return Json.map("status", "arrived");
    }

    public Map<String, Object> deliver(String id, Dtos.DeliverBody b) {
        if (b.code() == null || !b.code().matches("^\\d{4}$")) {
            throw ApiException.badRequest("INVALID_CODE", "Enter the 4-digit delivery code");
        }
        String pid = current.partnerId();
        String orderId = uuid(id);
        Map<String, Object> result = db.inTx(() -> {
            Map<String, Object> o = myOrder(orderId, pid);
            if (!"arrived".equals(String.valueOf(o.get("status")))) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Mark the order as arrived first");
            }
            int attempts = ((Number) o.get("deliveryAttempts")).intValue();
            if (attempts >= 5) throw new ApiException(429, "CODE_LOCKED", "Too many wrong codes. Contact support");
            String expected = String.valueOf(o.get("deliveryCodeHash"));
            if (!Crypto.sameHash(expected, Crypto.sha256(orderId + ":" + b.code()))) {
                db.update("UPDATE orders SET delivery_attempts = delivery_attempts + 1 WHERE id = ?", orderId);
                return Json.map("ok", false);
            }
            transition(o, "delivered", Set.of("arrived"), pid, "delivered_at", b.lat(), b.lng(), null);
            long base = ((Number) o.get("payBasePaise")).longValue();
            long dist = ((Number) o.get("payDistancePaise")).longValue();
            long tip = ((Number) o.get("tipPaise")).longValue();
            Object[][] credits = {
                    {"delivery_base", base, "Delivery · " + o.get("orderCode")},
                    {"delivery_distance", dist, "Distance pay · " + o.get("distanceKm") + " km"},
                    {"tip", tip, "Customer tip · " + o.get("orderCode")},
            };
            for (Object[] c : credits) {
                long amt = ((Number) c[1]).longValue();
                if (amt <= 0) continue;
                db.update("INSERT INTO wallet_ledger (partner_id, type, amount_paise, order_id, description) " +
                        "VALUES (?, ?::ledger_entry_type, ?, ?, ?) ON CONFLICT DO NOTHING", pid, c[0], amt, orderId, c[2]);
            }
            return Json.map("ok", true, "earnedPaise", base + dist + tip);
        });
        if (!Boolean.TRUE.equals(result.get("ok"))) {
            throw ApiException.badRequest("CODE_INVALID", "That code is not correct. Ask the customer to check their app");
        }
        return Json.map("status", "delivered", "earnedPaise", result.get("earnedPaise"));
    }

    public Map<String, Object> feedback(String id, Dtos.FeedbackBody b) {
        if (!Set.of("smooth", "hard_to_find", "long_wait").contains(b.dropOffEase())) {
            throw ApiException.badRequest("INVALID_FEEDBACK", "Choose a valid option");
        }
        Map<String, Object> row = db.one("UPDATE orders SET drop_off_ease = ? WHERE id = ? AND partner_id = ? AND status = 'delivered' RETURNING id",
                b.dropOffEase(), uuid(id), current.partnerId());
        if (row == null) throw ApiException.notFound("Delivered order");
        return Json.map("ok", true);
    }
}
