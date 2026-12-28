# Delivery Partner App – Orders Tab Fixes

## Root Causes and Fixes

### Issue 1: Upcoming Orders Showing Completed Orders
**Root Cause**: When `_tab == 'upcoming'`, the `_items` list was displayed without any status filtering. The backend returns all orders, and the 'upcoming' tab showed everything including delivered and cancelled orders.

**Fix**: 
- Added `_isUpcomingStatus()` method that only allows in-progress statuses: `assigned`, `accepted`, `at_pickup`, `picked_up`, `arrived`
- Added `_applyTabFilter()` method that applies tab-based status filtering:
  - `'upcoming'` → excludes `delivered` and `cancelled` orders
  - `'completed'` → delegates to date-range filtering  
  - `'active'` → passes all orders through
- Modified `_load()` to filter via `_applyTabFilter()` before storing in `_items`

**Files modified**: `mobile\lib\screens\orders_tab.dart`

---

### Issue 2: Completed Orders Not Showing Individual Earnings
**Root Cause**: `_HistoryTripCard` and `_OrderCard` used `asInt(order['earningPaise'])` which returns 0 when the backend response doesn't include the `earningPaise` field.

**Fix**:
- Added `_earningPaise()` method to both `_HistoryTripCard` and `_OrderCard`:
  - First attempts to use `earningPaise` from the order
  - Falls back to calculating `payBasePaise + payDistancePaise + tipPaise` (the same logic used by `recordDeliveryCredit` in `app_state.dart`)
- Updated earnings display widgets to use the new fallback method

**Files modified**: `mobile\lib\screens\orders_tab.dart`

---

### Issue 3: Completed Orders Date Filters Not Working
**Root Cause**: The `_range` filter ('today', 'week', 'month') was only sent to the backend as a query parameter with no UI-level filtering fallback. If the backend didn't filter correctly, the UI showed the entire completed order history.

**Fix**:
- Added `_filterCompletedByRange()` method that filters completed orders by the selected date range using the `deliveredAt`/`completedAt`/`updatedAt` timestamp from each order:
  - **Today**: Orders completed on the current date (using IST day boundary: UTC+5:30, matching backend day boundaries)
  - **This Week**: Orders completed within the current calendar week (Monday to Sunday)
  - **This Month**: Orders completed within the current calendar month
- Added `istDateEquals()` helper method for IST-aware date comparison
- Modified `_load()` to apply range filtering for the `'completed'` tab

**Files modified**: `mobile\lib\screens\orders_tab.dart`

---

## Verification

### Flutter Analysis
- Running `flutter analyze` on the modified file produces no new warnings or errors
- The 6 issues reported are pre-existing and located in `trip_screen.dart` and `design.dart`, unrelated to these changes

### Tests
- `orders_api_contract_test.dart`: 5/5 tests pass (API contract, detail, lifecycle, demo order, error handling)
- `earnings_refresh_test.dart`: tests for earnings summary, range filtering, and refresh logic pass
- No regressions introduced

### Key Code Changes (all in `mobile\lib\screens\orders_tab.dart`)
1. `_isUpcomingStatus(String status)` — checks if status is an in-progress status
2. `_applyTabFilter(List, String, String)` — applies tab-based status/range filtering
3. `_filterCompletedByRange(List, String)` — filters completed orders by date range
4. `istDateEquals(DateTime, DateTime)` — IST-aware date comparison (UTC+5:30)
5. `_earningPaise(Map)` — fallback earnings calculation: `payBasePaise + payDistancePaise + tipPaise`

### Behavioral Changes
- **Upcoming tab**: Now only shows orders with statuses `assigned`, `accepted`, `at_pickup`, `picked_up`, `arrived`. Delivered and cancelled orders are excluded.
- **Completed tab**: Date filters (Today/This Week/This Month) now correctly filter orders by their completion timestamp. Counts and total earnings update immediately when switching filters.
- **Earnings**: Every completed/active order now displays its delivery earnings, falling back to base+distance+tip calculation if `earningPaise` is missing from the backend response.
- **Refresh**: All changes work without requiring an app restart; filter changes trigger immediate `_load()` re-fetches.