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
                where = "o.status IN ('assigned','accepted') AND o.scheduled_for > now() + interval '30 minutes' AND o.status != 'picked_up'";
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
        Map<String, Object> o = db.one(
                "SELECT o.id, o.order_code, o.status, o.customer_name, o.drop_address, o.drop_lat, o.drop_lng, o.drop_instructions, " +
                        "o.leave_at_door, o.distance_km, o.eta_minutes, o.scheduled_for, o.pay_base_paise, o.pay_distance_paise, o.tip_paise, " +
                        "o.seller_confirmed_at, o.assigned_at, o.accepted_at, o.hub_id, o.partner_id, " +
                        "CASE WHEN NULLIF(trim(o.customer_phone), '') IS NOT NULL THEN '+91 ••••• ' || right(o.customer_phone, 5) ELSE 'Masked line' END AS customer_phone_masked, " +
                        "(SELECT count(*)::int FROM order_crates c WHERE c.order_id = o.id) AS crate_count, " +
                        "json_build_object('id', h.id, 'name', h.name, 'address', h.address, 'lat', h.lat, 'lng', h.lng) AS pickup, " +
                        "COALESCE((SELECT json_agg(json_build_object('id', c.id, 'position', c.position, 'label', c.label, 'weightGrams', c.weight_grams, " +
                        "'scanned', c.scanned_at IS NOT NULL, 'trialQr', CASE WHEN ? THEN c.qr_code END) ORDER BY c.position) " +
                        "FROM order_crates c WHERE c.order_id = o.id), '[]') AS crates, " +
                        "COALESCE((SELECT json_agg(json_build_object('status', e.status, 'at', e.created_at) ORDER BY e.created_at, e.id) " +
                        "FROM order_events e WHERE e.order_id = o.id), '[]') AS timeline " +
                        "FROM orders o JOIN hubs h ON h.id = o.hub_id WHERE o.id = ? AND (" +
                        "o.partner_id = ? OR (o.partner_id IS NULL AND o.status = 'created' " +
                        "AND o.seller_confirmed_at IS NOT NULL AND h.is_active " +
                        "AND (o.scheduled_for IS NULL OR o.scheduled_for <= now() + interval '30 minutes'))) ",
                props.trialMode(), uuid(id), pid);
        if (o == null) throw ApiException.notFound("Order");
        if (o.get("partnerId") == null && !eligibleAvailable(o, pid)) {
            throw ApiException.notFound("Order");
        }
        return o;
    }

    private Map<String, Object> myOrder(String id, String pid) {
        Map<String, Object> partner = db.one("SELECT status::text AS status " +
                "FROM partners WHERE id = ?", pid);
        if (partner == null) throw ApiException.unauthorized("Partner account is unavailable");
        if (!"active".equals(String.valueOf(partner.get("status")))) {
            throw ApiException.forbidden("PARTNER_NOT_ELIGIBLE", "Your partner account is not active");
        }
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

    public Map<String, Object> accept(String id) {
        String pid = current.partnerId();
        String oid = uuid(id);
        return db.inTx(() -> {
            Map<String, Object> before = db.one("SELECT * FROM orders WHERE id = ?", oid);
            if (before == null) throw ApiException.notFound("Order");
            String initialStatus = String.valueOf(before.get("status"));
            Object initialPartnerId = before.get("partnerId");
            if (initialPartnerId != null && !pid.equals(String.valueOf(initialPartnerId))) {
                throw ApiException.notFound("Order");
            }

            boolean initiallyAssignedToMe = pid.equals(String.valueOf(initialPartnerId))
                    && "assigned".equals(initialStatus);
            boolean initiallyAvailable = initialPartnerId == null
                    && "created".equals(initialStatus)
                    && before.get("sellerConfirmedAt") != null
                    && eligibleAvailable(before, pid);
            if (!initiallyAssignedToMe && !initiallyAvailable) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be accepted");
            }

            Map<String, Object> locked = db.one("SELECT * FROM orders WHERE id = ? FOR UPDATE", oid);
            if (locked == null) throw ApiException.notFound("Order");
            String status = String.valueOf(locked.get("status"));
            Object partnerId = locked.get("partnerId");
            if (partnerId != null && !pid.equals(String.valueOf(partnerId))) {
                if (initiallyAssignedToMe || initiallyAvailable) {
                    throw ApiException.conflict("ALREADY_ASSIGNED", "Another partner has already accepted this order");
                }
                throw ApiException.notFound("Order");
            }

            if (initiallyAssignedToMe && pid.equals(String.valueOf(partnerId)) && "assigned".equals(status)) {
                requireEligibleAssignedPartner(pid);
                transition(locked, "accepted", Set.of("assigned"), pid, "accepted_at", null, null, null);
                notifyOrder(oid, pid, "Order accepted", "You accepted order #" + locked.get("orderCode"), "/orders/" + oid);
                return Json.map("status", "accepted");
            }

            if (initiallyAvailable && partnerId == null && "created".equals(status)
                    && locked.get("sellerConfirmedAt") != null && eligibleAvailable(locked, pid)) {
                Map<String, Object> claimed = db.one(
                        "UPDATE orders SET partner_id = ?, status = 'accepted'::order_status, " +
                                "assigned_at = now(), accepted_at = now() " +
                                "WHERE id = ? AND partner_id IS NULL AND status = 'created'::order_status " +
                                "AND seller_confirmed_at IS NOT NULL " +
                                "AND EXISTS (SELECT 1 FROM partners p WHERE p.id = ?::uuid " +
                                "AND p.status = 'active' AND p.kyc_status = 'verified' AND p.is_online) " +
                                "AND EXISTS (SELECT 1 FROM hubs h WHERE h.id = orders.hub_id AND h.is_active) " +
                                "RETURNING *",
                        pid, oid, pid);
                if (claimed == null) {
                    throw ApiException.conflict("ALREADY_ASSIGNED", "Another partner has already accepted this order");
                }

                db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, 'assigned'::order_status, ?, ?)",
                        oid, "partner:" + pid, "Claimed available order");
                db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, 'accepted'::order_status, ?, ?)",
                        oid, "partner:" + pid, null);
                notifyOrder(oid, pid, "Order accepted", "You accepted order #" + claimed.get("orderCode"), "/orders/" + oid);
                return Json.map("status", "accepted");
            }

            throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be accepted");
        });
    }

    private void requireEligibleAssignedPartner(String partnerId) {
        Map<String, Object> partner = db.one(
                "SELECT status::text AS status, kyc_status::text AS kyc_status FROM partners WHERE id = ?",
                partnerId);
        if (partner == null) throw ApiException.unauthorized("Partner account is unavailable");
        if (!"active".equals(String.valueOf(partner.get("status")))
                || !"verified".equals(String.valueOf(partner.get("kycStatus")))) {
            throw ApiException.forbidden("PARTNER_NOT_ELIGIBLE", "Complete account and identity verification before handling deliveries");
        }
    }

    private static boolean isTerminalOrAssigned(String status) {
        return Set.of("cancelled", "delivered", "accepted", "at_pickup", "picked_up", "arrived", "assigned")
                .contains(status);
    }

    /** Seller-confirmed, ready, unassigned orders for the current eligible partner. */
    public Map<String, Object> available(int limit, int offset) {
        String pid = current.partnerId();
        if (limit < 1 || limit > 100) throw ApiException.badRequest("INVALID_LIMIT", "Limit must be between 1 and 100");
        if (offset < 0) throw ApiException.badRequest("INVALID_OFFSET", "Offset must be >= 0");

        String eligible = "p.status = 'active' AND p.kyc_status = 'verified' AND p.is_online";
        String from = "FROM orders o JOIN hubs h ON h.id = o.hub_id JOIN partners p ON p.id = ? ";
        String where = "o.partner_id IS NULL AND o.seller_confirmed_at IS NOT NULL " +
                "AND o.status = 'created'::order_status AND h.is_active = true " +
                "AND (o.scheduled_for IS NULL OR o.scheduled_for <= now() + interval '30 minutes') " +
                "AND " + eligible;
        String columns = "o.id, o.order_code, o.status, o.customer_name, o.drop_address, o.distance_km, o.eta_minutes, " +
                "o.scheduled_for, o.pay_base_paise, o.pay_distance_paise, o.tip_paise, " +
                "(o.pay_base_paise + o.pay_distance_paise + o.tip_paise) AS earning_paise, " +
                "o.created_at, o.seller_confirmed_at, o.hub_id, h.name AS hub_name, " +
                "o.drop_lat, o.drop_lng, o.drop_instructions, o.leave_at_door, " +
                "'+91 â€¢â€¢â€¢â€¢â€¢ ' || right(o.customer_phone, 5) AS customer_phone_masked, " +
                "json_build_object('id', h.id, 'name', h.name, 'address', h.address, 'lat', h.lat, 'lng', h.lng) AS pickup, " +
                "(SELECT count(*) FROM order_crates c WHERE c.order_id = o.id) AS crate_count";
        List<Map<String, Object>> orders = db.query(
                "SELECT " + columns + " " + from + "WHERE " + where + " " +
                        "ORDER BY COALESCE(o.scheduled_for, o.created_at), o.created_at LIMIT ? OFFSET ?",
                pid, limit, offset);
        Object totalValue = db.scalar("SELECT count(*) " + from + "WHERE " + where, pid);
        long total = totalValue instanceof Number n ? n.longValue() : 0L;
        return Json.map("orders", orders, "total", total, "limit", limit, "offset", offset);
    }

    private boolean eligibleAvailable(Map<String, Object> order, String pid) {
        Map<String, Object> partner = db.one(
                "SELECT id FROM partners WHERE id = ? AND status = 'active' " +
                        "AND kyc_status = 'verified' AND is_online",
                pid);
        if (partner == null || order.get("hubId") == null) return false;
        Map<String, Object> hub = db.one("SELECT id FROM hubs WHERE id = ? AND is_active", order.get("hubId"));
        if (hub == null) return false;
        String status = String.valueOf(order.get("status"));
        if (order.get("partnerId") != null || !"created".equals(status)
                || order.get("sellerConfirmedAt") == null || isTerminalOrAssigned(status)) return false;
        Object scheduled = order.get("scheduledFor");
        if (scheduled != null) {
            try {
                if (java.time.Instant.parse(scheduled.toString()).isAfter(java.time.Instant.now().plusSeconds(1800))) {
                    return false;
                }
            } catch (RuntimeException ignored) {
                // SQL applies the authoritative schedule predicate for list/detail.
            }
        }
        return true;
    }

    /** Internal integration point for a trusted seller confirmation event; no partner-facing endpoint is exposed. */
    public Map<String, Object> confirmOrder(String id, String actor) {
        String oid = uuid(id);
        return db.inTx(() -> {
            Map<String, Object> order = db.one("SELECT * FROM orders WHERE id = ? FOR UPDATE", oid);
            if (order == null) throw ApiException.notFound("Order");
            String status = String.valueOf(order.get("status"));
            if (order.get("partnerId") != null || !"created".equals(status) || isTerminalOrAssigned(status)) {
                throw ApiException.conflict("BAD_ORDER_STATE", "Order cannot be seller-confirmed in status " + status);
            }
            if (order.get("sellerConfirmedAt") != null) {
                return Json.map("status", status, "sellerConfirmedAt", order.get("sellerConfirmedAt"), "orderId", oid);
            }
            db.update("UPDATE orders SET seller_confirmed_at = now() WHERE id = ? AND partner_id IS NULL AND status = 'created'::order_status", oid);
            db.update("INSERT INTO order_events (order_id, status, actor, note) VALUES (?, ?::order_status, ?, ?)",
                    oid, status, actor == null || actor.isBlank() ? "seller" : actor, "Seller confirmed");
            return Json.map("status", status, "orderId", oid);
        });
    }

    private void notifyOrder(String orderId, String partnerId, String title, String body, String actionUrl) {
        db.update("INSERT INTO notifications (partner_id, category, title, body, action_url) VALUES (?, 'order', ?, ?, ?)",
                partnerId, title, body, actionUrl);
    }

    public Map<String, Object> atPickup(String id, Dtos.LocBody loc) {
        String pid = current.partnerId();
        String orderId = uuid(id);
        db.inTx(() -> {
            Map<String, Object> o = myOrder(orderId, pid);
            transition(o, "at_pickup", Set.of("accepted"), pid, null, loc.lat(), loc.lng(), null);
            notifyOrder(orderId, pid, "Arrived at pickup", "You arrived at pickup for order #" + o.get("orderCode"), "/orders/" + orderId);
            return null;
        });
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
            String qr = b.qrCode() == null ? "" : b.qrCode().trim();
            if (qr.isEmpty()) throw ApiException.badRequest("INVALID_QR", "qrCode required");
            Map<String, Object> crate = db.one(
                    "SELECT id, position, label FROM order_crates WHERE order_id = ? AND BTRIM(qr_code) = ?",
                    orderId, qr);
            if (crate == null) {
                crate = db.one(
                        "SELECT id, position, label FROM order_crates WHERE order_id = ? AND lower(BTRIM(qr_code)) = lower(?)",
                        orderId, qr);
            }
            if (crate == null && qr.length() >= 6) {
                crate = db.one(
                        "SELECT id, position, label FROM order_crates " +
                                "WHERE order_id = ? AND lower(?) LIKE '%' || lower(BTRIM(qr_code)) || '%' " +
                                "ORDER BY length(BTRIM(qr_code)) DESC LIMIT 1",
                        orderId, qr);
            }
            if (crate == null) throw ApiException.badRequest("QR_MISMATCH", "This crate does not belong to this order");
            db.update("UPDATE order_crates SET scanned_at = COALESCE(scanned_at, now()), damaged = ? WHERE id = ?",
                    damaged, crate.get("id"));
            Map<String, Object> p = db.one("SELECT count(*) FILTER (WHERE scanned_at IS NOT NULL) AS scanned, count(*) AS total " +
                    "FROM order_crates WHERE order_id = ?", orderId);
            long scanned = ((Number) p.get("scanned")).longValue();
            long total = ((Number) p.get("total")).longValue();
            return Json.map("crate", Json.map("position", crate.get("position"), "label", crate.get("label")),
                    "scanned", scanned, "total", total, "complete", scanned == total);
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
            notifyOrder(orderId, pid, "Order picked up", "You picked up order #" + o.get("orderCode"), "/orders/" + orderId);
            return null;
        });
        return Json.map("status", "picked_up");
    }

    public Map<String, Object> arrive(String id, Dtos.LocBody loc) {
        String pid = current.partnerId();
        String orderId = uuid(id);
        db.inTx(() -> {
            Map<String, Object> o = myOrder(orderId, pid);
            transition(o, "arrived", Set.of("picked_up"), pid, "arrived_at", loc.lat(), loc.lng(), null);
            notifyOrder(orderId, pid, "Arrived at drop location", "You arrived at the customer for order #" + o.get("orderCode"), "/orders/" + orderId);
            return null;
        });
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
            long credited = 0;
            for (Object[] c : credits) {
                long amt = ((Number) c[1]).longValue();
                if (amt <= 0) continue;
                int inserted = db.update("INSERT INTO wallet_ledger (partner_id, type, amount_paise, order_id, description) " +
                        "VALUES (?, ?::ledger_entry_type, ?, ?, ?) ON CONFLICT (order_id, type) WHERE order_id IS NOT NULL DO NOTHING",
                        pid, c[0], amt, orderId, c[2]);
                if (inserted > 0) credited += amt;
            }
            long totalEarned = base + dist + tip;
            notifyOrder(orderId, pid, "Delivery completed · #" + o.get("orderCode"),
                    "₹" + String.format("%.2f", totalEarned / 100.0) + " earned", "/orders/" + orderId);
            if (credited > 0) {
                db.update("INSERT INTO notifications (partner_id, category, title, body, action_url) VALUES (?, 'payout', ?, ?, ?)",
                        pid, "Earnings credited",
                        "₹" + String.format("%.2f", credited / 100.0) + " credited for order #" + o.get("orderCode"),
                        "/payouts");
            }
            return Json.map("ok", true, "earnedPaise", totalEarned, "creditedPaise", credited);
        });
        if (!Boolean.TRUE.equals(result.get("ok"))) {
            throw ApiException.badRequest("CODE_INVALID", "That code is not correct. Ask the customer to check their app");
        }
        return Json.map("status", "delivered", "earnedPaise", result.get("earnedPaise"),
                "creditedPaise", result.get("creditedPaise"));
    }

    public Map<String, Object> initiateCall(String id) {
        Map<String, Object> o = db.one("SELECT id, status, customer_phone FROM orders WHERE id = ? AND partner_id = ?",
                uuid(id), current.partnerId());
        if (o == null) throw ApiException.notFound("Order");
        String status = String.valueOf(o.get("status"));
        if (Set.of("delivered", "cancelled").contains(status)) {
            throw ApiException.conflict("BAD_ORDER_STATE", "Customer calls are only available for active orders");
        }
        Object rawPhone = o.get("customerPhone");
        String phone = rawPhone == null ? "" : String.valueOf(rawPhone).trim();
        String maskedNumber = phone.isEmpty() ? "Masked line"
                : "+91 ••••• " + (phone.length() > 5 ? phone.substring(phone.length() - 5) : phone);
        String proxy = System.getenv("CALL_MASKED_NUMBER");
        String dialNumber = (proxy == null || proxy.isBlank()) ? null : proxy.trim();
        return Json.map("maskedNumber", maskedNumber, "dialNumber", dialNumber);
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
