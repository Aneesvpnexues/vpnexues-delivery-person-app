# Debugging Notifications - Root Cause

## Critical Issue: partner_id = NULL matches zero rows in PostgreSQL

In PostgreSQL, `WHERE column = NULL` always evaluates to FALSE (it never matches). 
You must use `WHERE column IS NULL` to check for null values.

If the backend `partnerId(req)` returns null, the SQL query:
```sql
WHERE partner_id = ?  -- with null parameter
```
...matches **zero rows**, which explains why "No notifications yet" appears even if notifications exist in the DB.

## Trace the partner_id flow

### 1. Frontend: API call
`mobile/lib/screens/notifications_screen.dart:53`:
```dart
final res = await widget.state.api.get('/v1/notifications?limit=50');
```

### 2. Frontend: API client
`mobile/lib/core/api_client.dart:538-547` sends GET request to `/v1/notifications?limit=50`

### 3. Backend: EngagementController
`backend/src/main/java/com/vpnexues/partner/web/EngagementController.java:21-23`:
```java
@GetMapping("/notifications")
public Map<String, Object> notifications(@RequestParam(defaultValue = "50") int limit) {
    return service.notifications(limit);
}
```
**No `@RequestParam` for `partner_id`** - it's extracted from the JWT auth context inside `EngagementService`.

### 4. Backend: EngagementService.notifications()
`backend/src/main/java/com/vpnexues/partner/service/EngagementService.java:38-45`:
```java
public Map<String, Object> notifications(int limit) {
    if (limit < 1 || limit > 100) limit = 50;
    String pid = current.partnerId();  // ← THIS COULD BE NULL!
    List<Map<String, Object>> items = db.query(
            "SELECT id, category, title, body, action_url, read_at, created_at FROM notifications " +
                    "WHERE partner_id = ? ORDER BY created_at DESC LIMIT ?", pid, limit);
    Map<String, Object> unread = db.one("SELECT count(*) AS n FROM notifications WHERE partner_id = ? AND read_at IS NULL", pid);
    return Json.map("items", items, "unreadCount", unread == null ? 0 : unread.get("n"));
}
```

**If `current.partnerId()` returns null:**
- SQL becomes `WHERE partner_id = NULL` → PostgreSQL matches **zero rows**
- `unread` query also returns null (because `WHERE partner_id = NULL` matches zero rows)
- Result: `items` is empty list, `unreadCount` is 0
- UI shows: "No All updates yet" / "No Payouts updates yet" / "No Account updates yet"

### 5. How partnerId() gets its value

#### A. Spring Boot Java API path:
- `CurrentUser.partnerId()` (line 21-24):
  ```java
  public String partnerId() {
      AuthPrincipal p = principal();  // gets from SecurityContextHolder
      if (!"access".equals(p.type())) throw ApiException.unauthorized("Wrong token type");
      return p.id();
  }
  ```
- `principal()` gets `SecurityContextHolder.getContext().getAuthentication()`
- This is set by `JwtAuthFilter.doFilterInternal()`

#### B. JwtAuthFilter.doFilterInternal() access token flow:
- Line 34: Checks for `Authorization: Bearer <token>` header
- Line 38: `claims = jwt.parse(token)` - parses the JWT
- Line 46: `String type = claims.get("typ", String.class)` - extracts JWT `typ` claim
- Line 63: `} else if ("access".equals(type)) {` - only handles "access" type
- Lines 65-76: For "access" type, looks up partner in DB by `subject` (JWT `sub` claim)
  - If partner found and active → adds `ROLE_PARTNER` authority
  - If partner NOT found or suspended/deactivated → **no authorities added**
- Line 78: `if (!authorities.isEmpty()) {` - only sets auth if authorities have entries
- Line 82: `SecurityContextHolder.getContext().setAuthentication(auth)` - sets auth in context

**CRITICAL: If the partner is not found in DB OR is suspended/deactivated:**
- No `ROLE_PARTNER` authority is added
- `authorities.isEmpty()` is true
- **No authentication is set in SecurityContextHolder**
- The request continues without authentication
- `CurrentUser.principal()` finds `auth == null` → throws `ApiException.unauthorized("Sign in again to continue")`

#### BUT: What if the app doesn't show an auth error?
The app might have error handling that catches this, or the user might be using the local demo client.

### 6. Possible scenarios where partnerId is null or wrong

#### Scenario 1: Partner not found in DB
- User logged in, but their partner row was deleted or never existed after a migration
- `JwtAuthFilter` looks up partner by `subject` (JWT `sub` claim) → not found
- No authorities added → no auth in SecurityContextHolder
- `CurrentUser.partnerId()` would throw, but maybe the app catches it

#### Scenario 2: JWT `sub` claim doesn't match `partners.id`
- User signed up, JWT `sub` = some value
- But `partners.id` has a different value (maybe UUID format changed, or migration reset IDs)
- Partner lookup returns null → no auth → `partnerId()` effectively returns null

#### Scenario 3: Using local demo client
- `ApiClient.localDemo()` → mock data, only 1 'account' notification
- Backend API never called, or called with different partner handling

#### Scenario 4: Token type is not "access"
- JWT has `typ: "refresh"` or some other value
- `JwtAuthFilter` doesn't handle it → no authorities → no auth
- `CurrentUser.partnerId()` throws "Wrong token type"

#### Scenario 5: sessions table not joined correctly
- `JwtAuthFilter` line 69-72: Complex join query between `sessions` and `partners`
- If the DB schema changed or tables are empty, partner not found
- No authorities → no auth

## How to diagnose the actual issue

### Step 1: Check if notifications exist in DB
```sql
SELECT count(*), category FROM notifications GROUP BY category;
SELECT * FROM notifications WHERE partner_id = '<PARTNER-ID>' LIMIT 10;
```

### Step 2: Check the authentication
Make a request to `/v1/me` to see the authenticated partner:
```bash
curl -H "Authorization: Bearer YOUR-JWT-TOKEN" https://your-api/v1/me
```
Expected response includes `partner_id`, `partner_code`, etc.

### Step 3: Check if partnerId is null
If possible, add logging to `CurrentUser.partnerId()` or check what the API returns.

### Step 4: Verify the JWT token
Decode the JWT and check:
- `typ` claim: should be "access"
- `sub` claim: should match `partners.id`

## Immediate Fixes to Try

### Fix A: Ensure partner_id is never null in the query
In `EngagementService.java`, add a null check:
```java
public Map<String, Object> notifications(int limit) {
    if (limit < 1 || limit > 100) limit = 50;
    String pid = current.partnerId();
    if (pid == null || pid.isEmpty()) {
        return Json.map("items", new ArrayList<>(), "unreadCount", 0);
    }
    // ... rest of the method
}
```
This would at least return empty items instead of causing a DB query with null partner_id, and the UI would show "No notifications yet" intentionally rather than silently returning zero rows due to `WHERE partner_id = NULL`.

### Fix B: Verify and fix the partner authentication
1. Log out and log back in to get a fresh JWT token
2. Ensure the partner row exists in the `partners` table
3. Ensure the JWT `sub` claim matches `partners.id`

### Fix C: If using local demo client
The app is using `ApiClient.localDemo()` which only has 1 hardcoded 'account' notification. Switch to the real backend API.

## Recommendation

**Run these checks:**

1. `curl -H "Authorization: Bearer <TOKEN>" <API>/v1/me` - See authenticated partner
2. `SELECT count(*) FROM notifications WHERE partner_id = '<PARTNER-ID>'` - Check if any notifications exist
3. Decode the JWT and verify `typ` = "access" and `sub` matches `partners.id`

The most likely issue is **Scenario 2**: The partner authentication is not properly setting the partner ID in the SecurityContextHolder, causing `partnerId()` to return null or an incorrect value, which makes `WHERE partner_id = NULL` match zero rows in PostgreSQL.