# Why You're Still Not Seeing Notifications

Despite the fix to `MoneyService.instantPayout()`, you're still seeing "No notifications yet" across all tabs. Here are the **remaining possible causes** and how to fix each one.

## 1. You Might Be Using the Local Demo Client
**Symptom:** Only the "Account" tab might show 1 notification; "All" and "Payouts" are empty.

**Root cause:** The mobile app is using `ApiClient.localDemo()` instead of the real backend. The local demo client (`mobile/lib/core/local_demo_client.dart`) only has **one hardcoded notification**:
```dart
final List<Map<String, dynamic>> notifications = [
  {
    'id': 'local-notice',
    'category': 'account',
    'title': 'Welcome to the app',
    'body': 'Your local test profile is ready.',
    'createdAt': DateTime.now().toIso8601String(),
  },
];
```
All other categories (order, payout) are never inserted.

**How to check:** Look at the API URL. If it's `https://vpnexues-api-3gsk.onrender.com` or similar, you're hitting the real backend. If you're running in debug mode with `ApiClient.localDemo()`, switch to a real backend connection.

**Fix:** Use a real backend connection. The app default is `https://vpnexues-api-3gsk.onrender.com`.

---

## 2. No Notifications Have Been Inserted for Your Partner
**Symptom:** All three tabs (All, Payouts, Account) show "No notifications yet".

**Root cause:** The `notifications` table in your PostgreSQL database has **zero rows** for your partner's ID. No `INSERT INTO notifications` has ever been executed for your account.

**Possible scenarios:**
- You completed orders **before** the `notifyOrder()` fix was deployed (added in recent git diff)
- You made instant payouts **before** the payout notification fix
- You signed up before the notifications feature was implemented

**How to verify:**
```sql
SELECT * FROM notifications WHERE partner_id = '<YOUR-PARTNER-ID>' ORDER BY created_at DESC;
```
- If this returns **zero rows**, no notifications have been inserted for your partner.

**Fix:**
Complete these actions to trigger notification insertion:
1. **Complete an order delivery** → triggers `OrderService.deliver()` → inserts 'order' notification [✓ Fixed in git diff]
2. **Make an instant payout** → triggers `MoneyService.instantPayout()` → inserts 'payout' notification [✓ Just fixed]
3. **Sign up a new partner** → inserts 'account' notification (existing behavior)

---

## 3. Partner ID Mismatch Between Auth and DB
**Symptom:** API returns zero items even though notifications exist in the DB.

**Root cause:** The `partner_id` in the `notifications` table doesn't match the `sub` claim (partner ID) from your JWT authentication token.

**Why this happens:**
- DB migration reset your partner ID
- You logged in on a different device/session
- Token was regenerated without preserving old notifications

**How to verify:**
1. Check your partner ID from the token payload (use the API `/v1/me` endpoint)
2. Compare with your partner_id in the `partners` table:
   ```sql
   SELECT id, partner_code, status FROM partners WHERE id = '<PARTNER-ID>';
   ```
3. Ensure they match.

**Fix:** Log out and log back in to get a fresh JWT token with the correct `sub` claim matching your partner DB row.

---

## 4. Orders Completed Before the `notifyOrder` Fix
**Symptom:** "All" tab is empty, or fewer notifications than expected.

**Root cause:** The `notifyOrder()` call was **recently added** to `OrderService.deliver()` (per the git diff you saw). Any order deliveries completed **before this fix** was deployed will NOT have 'order' category notifications in the DB.

**Fix:** This is a one-time gap. After the fix:
- New order deliveries → 'order' notification inserted ✓
- Old order deliveries → no notification (expected, one-time gap)

To retroactively add notifications for old deliveries, you'd need a database migration or script that iterates over completed orders and inserts notifications.

---

## 5. The Spring Boot Java API Is the Active One (Not Node.js Fastify)
**Important:** The project README states: **"The Spring Boot Java API is now authoritative."**

The `backend/src/main/java/.../EngagementService.java` (Spring Boot) and `backend/src/modules/engagement.ts` (Node.js Fastify) both have the same `WHERE partner_id = ?` filter. If your deployment is using the **Java Spring Boot** image (likely, per the README), then:
- My fix to `MoneyService.java` ✓ Will work (Java service reads the same DB)
- My earlier analysis of `engagement.ts` is for reference only
- The Java `EngagementService.notifications()` at line 38-45 does the exact same query

**Both implementations** query:
```sql
SELECT id, category, title, body, action_url, read_at, created_at FROM notifications WHERE partner_id = ? ORDER BY created_at DESC LIMIT ?
```

So the fix applies to whichever API is actually running.

---

## Summary Checklist - What to Do Next

### Step 1: Check Which Backend You're Using
- Is the app connecting to `https://vpnexues-api-3gsk.onrender.com` (real backend)?
- Or is it using the local demo client (`ApiClient.localDemo()`)?

### Step 2: Verify Notifications Exist in DB
Run this PostgreSQL command (replace with your actual partner ID):
```sql
SELECT id, category, title, body, created_at FROM notifications 
WHERE partner_id = 'YOUR-PARTNER-ID-HERE' 
ORDER BY created_at DESC;
```
- **If zero rows:** No notifications have been inserted → Complete steps below
- **If rows exist but app shows empty:** Partner ID mismatch (Step 3)

### Step 3: Trigger Notification Insertion
If the DB query in Step 2 returns zero rows, do these in order:

1. **Make an instant payout** (this now inserts 'payout' notification - my fix)
2. **Complete an order delivery** (this inserts 'order' notification - already in git diff)
3. **Sign up/log in a new partner** (this inserts 'account' notification - existing)

### Step 4: Log Out and Log Back In
After triggering notifications, log out and log back in to ensure:
- Your JWT token has the correct `partner_id` (`sub` claim)
- The `CurrentUser.partnerId()` returns the right value
- The `EngagementService.notifications()` query uses the right `partner_id`

### Step 5: Check the Three Tabs
- **All:** Should show account + order + payout notifications combined
- **Payouts:** Should show 'payout' category notifications [NEW]
- **Account:** Should show 'account' category notifications (from sign-up)

---

## Quick Debug: Test the API Directly

You can test the API endpoint directly to see the raw response:

```bash
curl -H "Authorization: Bearer YOUR-JWT-TOKEN" \
  "https://vpnexues-api-3gsk.onrender.com/v1/notifications?limit=50"
```

Expected response:
```json
{
  "items": [...],        // array of notification objects
  "unreadCount": N       // number of unread notifications
}
```

- **If `items` is `[]` (empty array):** No notifications for this partner → See steps above
- **If `items` has objects:** The UI has a bug → Check the `_match` filter in `notifications_screen.dart`
- **If you get 401:** Authentication issue → Log out and log back in