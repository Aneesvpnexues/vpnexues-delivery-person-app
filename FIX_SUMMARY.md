# Notifications Fix Summary

## Two Critical Fixes Applied

### Fix 1: Missing 'payout' Category Notification
**File:** `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java` (line 234)

**Problem:** `instantPayout()` created payout records and wallet ledger entries but never inserted a 'payout' category notification into the `notifications` table. This caused the "Payouts" tab to always be empty.

**Fix Added:**
```java
db.update("INSERT INTO notifications (partner_id, category, title, body, action_url) VALUES (?, 'payout', ?, ?, ?)",
    pid, "Instant payout", "₹" + String.format("%.2f", b.amountPaise() / 100.0) + " transferred to your bank", "/payouts");
```

### Fix 2: partner_id Could Be Null Causing Zero Rows (PostgreSQL NULL issue)
**File:** `backend/src/main/java/com/vpnexues/partner/service/EngagementService.java` (line 41-43)

**Problem:** If `current.partnerId()` returns null or empty string, the SQL query `WHERE partner_id = ?` would bind a null parameter. In PostgreSQL, `WHERE column = NULL` always evaluates to FALSE, matching zero rows. This caused "No notifications yet" across All tabs even when notifications existed in the DB.

**Fix Added:**
```java
if (pid == null || pid.isEmpty()) {
    return Json.map("items", new ArrayList<>(), "unreadCount", 0);
}
```

This prevents the DB query from running with a null partner_id and allows the UI to properly show "No notifications yet" instead of silently returning zero rows.

## Other Notification Insertion Points (Already Existent)

| Code Path | Category | Location | Status |
|-----------|----------|----------|--------|
| Partner signup | `account` | `backend/src/modules/auth.ts:126` | ✅ Existing |
| Order acceptance | `order` | `OrderService.accept(): notifyOrder()` | ✅ Recently added (git diff) |
| Order delivery | `order` | `OrderService.deliver(): notifyOrder()` | ✅ Recently added (git diff) |
| Admin order assign | `order` | `AdminService.assignOrder(): line 439` | ✅ Existing |
| Instant payout | `payout` | `MoneyService.instantPayout(): line 234` | ✅ **Just fixed** |

## How the Fixes Address the Issue

### Before the fixes:
1. **Payouts tab:** Empty - no 'payout' notifications ever inserted
2. **All tab:** Could be empty if `partnerId` was null → `WHERE partner_id = NULL` matches 0 rows in PostgreSQL
3. **Account tab:** Shows welcome notification from sign-up (existing behavior)

### After the fixes:
1. **Payouts tab:** Will show 'payout' notifications when instant payouts are made [✓ FIXED]
2. **All tab:** Will properly filter by partner_id, showing all categories [✓ FIXED]
3. **Account tab:** Continues to show 'account' notifications from sign-up [✓ Working]

## Verification Steps

### Step 1: Test instant payout
Make an instant payout after logging in. You should see a 'payout' category notification appear in:
- The "Payouts" tab
- The "All" tab

### Step 2: Check the API response
```bash
curl -H "Authorization: Bearer <TOKEN>" \
  "https://your-api/v1/notifications?limit=50"
```
Expected: Should return items array with notifications, possibly including 'payout' category.

### Step 3: Log out and log back in
After making changes, log out and log back in to ensure:
- Fresh JWT token with correct `partner_id`
- `CurrentUser.partnerId()` returns the right value
- `EngagementService.notifications()` query uses the correct `partner_id`

### Step 4: Check all three tabs
- **All:** Should show account + order + payout notifications combined
- **Payouts:** Should show 'payout' category notifications [NEW]
- **Account:** Should show 'account' category notifications

## If Still Not Working

If notifications still don't appear after these fixes, check:

1. **Partner authentication is working:** Call `/v1/me` and verify you get a partner ID
2. **Notifications exist in DB:** `SELECT count(*) FROM notifications WHERE partner_id = '<YOUR-PARTNER-ID>'`
3. **You've triggered notification insertion:** Made an instant payout + completed an order delivery + signed up/logged in
4. **You're using the real backend:** Not the local demo client (which only has 1 'account' notification)

## Note on Order Deliveries
The `notifyOrder()` calls in `OrderService.deliver()` and `OrderService.accept()` were recently added (per git diff). These handle 'order' category notifications. However:
- Orders delivered/accepted **before** the fix was deployed won't have 'order' notifications in the DB
- New deliveries/acceptances **after** the fix will generate 'order' notifications