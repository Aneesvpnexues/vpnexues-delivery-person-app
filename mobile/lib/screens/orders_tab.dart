import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'notifications_screen.dart';
import 'order_detail_screen.dart';
import 'zone_screen.dart';
import '../i18n/tr_text.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> with SingleTickerProviderStateMixin {
  String _tab = 'active';
  String _range = 'all';
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _creatingDemo = false;
  bool _searchOpen = false;
  bool _loadingInFlight = false;
  bool _hasLoadedOnce = false;
  final _cache = <String, List<Map<String, dynamic>>>{};
  final _search = TextEditingController();
  late final AnimationController _enterCtrl;

  static const _ranges = [('Today', 'today'), ('This week', 'week'), ('This month', 'month'), ('All time', 'all')];
  static const _progress = {'assigned': 1, 'accepted': 2, 'at_pickup': 2, 'picked_up': 3, 'arrived': 4};
  static const _tabs = ['active', 'upcoming', 'completed'];
  int _tabDir = 1;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _tab = widget.state.ordersTab;
    widget.state.addListener(_onAppStateChanged);
    _load();
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final desired = widget.state.ordersTab;
    if (desired != _tab && (desired == 'active' || desired == 'upcoming' || desired == 'completed')) {
      setState(() {
        _tab = desired;
        _searchOpen = false;
        _search.clear();
        _items.clear();
      });
      _enterCtrl.forward(from: 0);
      _load();
      return;
    }
    // Merge latest known statuses (from detail actions / other screens).
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final id = asString(_items[i]['id']);
      final cached = id.isEmpty ? null : widget.state.cachedOrder(id);
      if (cached != null && asString(cached['status']) != asString(_items[i]['status'])) {
        _items[i] = {..._items[i], ...cached};
        changed = true;
      }
    }
    if (changed) {
      final filtered = _applyTabFilter(_items, _tab, _range);
      setState(() {
        _items
          ..clear()
          ..addAll(filtered);
      });
    }
  }

  void _switchTab(String next) {
    if (next == _tab) return;
    final from = _tabs.indexOf(_tab);
    final to = _tabs.indexOf(next);
    _tabDir = to >= from ? 1 : -1;
    setState(() {
      _tab = next;
      _searchOpen = false;
      _search.clear();
      _items.clear();
    });
    widget.state.setOrdersTab(next);
    _load();
  }

  void _swipeTab(int dir) {
    final i = _tabs.indexOf(_tab);
    final j = (i + dir).clamp(0, _tabs.length - 1);
    if (j != i) _switchTab(_tabs[j]);
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    widget.state.removeListener(_onAppStateChanged);
    _search.dispose();
    super.dispose();
  }

  String? _rangeQueryFor(String range) {
    switch (range) {
      case 'today':
        return 'today';
      case 'week':
        return 'week';
      case 'month':
        return 'month';
      case 'all':
        return 'all';
    }
    return null;
  }

  /// Returns true if [status] belongs in the Upcoming tab.
  bool _isUpcomingStatus(String status) {
    // 'picked_up' is excluded: picked-up orders belong in the Active tab only.
    return const {
      'assigned',
      'accepted',
      'at_pickup',
      'arrived',
    }.contains(status.toLowerCase());
  }

  /// Applies the client-side status and range filters for the active tab so
  /// stale/demo backend rows can never leak into the wrong tab.
  List<Map<String, dynamic>> _applyTabFilter(
    List<Map<String, dynamic>> list,
    String tab,
    String range,
  ) {
    if (tab == 'upcoming') {
      return list
          .where((o) => _isUpcomingStatus(asString(o['status'])))
          .toList();
    }
    if (tab == 'completed') {
      return _filterCompletedByRange(list, range);
    }
    return list;
  }

  List<Map<String, dynamic>> _filterCompletedByRange(
    List<Map<String, dynamic>> list,
    String range,
  ) {
    bool isCompletedStatus(Map<String, dynamic> o) {
      final status = asString(o['status']).toLowerCase();
      return status == 'delivered' || status == 'cancelled';
    }
    if (range == 'all' || range.isEmpty) {
      return list.where(isCompletedStatus).toList();
    }

    final today = _istDate(DateTime.now());
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    return list.where((o) {
      if (!isCompletedStatus(o)) return false;
      final completedAt = _completedAt(o);
      if (completedAt == null) return false;
      final date = _istDate(completedAt);
      switch (range) {
        case 'today':
          return date == today;
        case 'week':
          return !date.isBefore(weekStart) && !date.isAfter(today);
        case 'month':
          return date.year == today.year && date.month == today.month;
        default:
          return true;
      }
    }).toList();
  }

  /// Completion timestamp matching the backend's
  /// `COALESCE(delivered_at, cancelled_at)` ordering.
  DateTime? _completedAt(Map<String, dynamic> order) {
    for (final key in const [
      'deliveredAt',
      'cancelledAt',
      'completedAt',
      'updatedAt',
    ]) {
      final raw = order[key];
      if (raw is DateTime) return raw;
      final parsed = DateTime.tryParse(asString(raw));
      if (parsed != null) return parsed;
    }
    final timeline = mapList(order['timeline']);
    for (final event in timeline.reversed) {
      final status = asString(event['status']).toLowerCase();
      if (status == 'delivered' || status == 'cancelled') {
        final raw = event['at'];
        if (raw is DateTime) return raw;
        final parsed = DateTime.tryParse(asString(raw));
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  /// Current calendar date in IST, matching the backend's Asia/Kolkata day
  /// boundaries.
  DateTime _istDate(DateTime at) {
    final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(ist.year, ist.month, ist.day);
  }

  Future<void> _load({bool userRefresh = false}) async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    final requestedTab = _tab;
    final requestedRange = _range;
    final cacheKey = '$requestedTab|$requestedRange';
    // Show cached data immediately to avoid a loading flash, then always
    // refresh from the backend for authoritative data.
    final cachedList = _cache[cacheKey];
    if (cachedList != null) {
      final cachedItems = _applyTabFilter(cachedList, requestedTab, requestedRange);
      if (!mounted) {
        _loadingInFlight = false;
        return;
      }
      setState(() {
        _items
          ..clear()
          ..addAll(cachedItems);
        _loading = false;
      });
    }
    final showFullLoading = !_hasLoadedOnce && _items.isEmpty;
    if (mounted && showFullLoading) setState(() => _loading = true);
    try {
      final query = <String, String>{'tab': requestedTab};
      final range = _rangeQueryFor(requestedRange);
      if (requestedTab == 'completed' && range != null) query['range'] = range;
      final res = await widget.state.api.get('/v1/orders', query: query);
      final list = res is List
          ? res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      // Include local demo/trial orders (they may not exist in backend list).
      final demo = widget.state.demoOrders.where((o) {
        final status = asString(o['status']).toLowerCase();
        if (requestedTab == 'active') {
          return status != 'delivered' && status != 'cancelled';
        }
        if (requestedTab == 'completed') {
          return status == 'delivered' || status == 'cancelled';
        }
        return false; // upcoming not used for local demo orders
      }).map((e) => Map<String, dynamic>.from(e));
      for (final d in demo) {
        final id = asString(d['id']);
        if (id.isEmpty || list.any((x) => asString(x['id']) == id)) continue;
        list.insert(0, d);
      }
      if (!mounted) return;
      // Ignore stale responses after tab/range changes.
      if (requestedTab != _tab || requestedRange != _range) return;
      // Apply tab-based status filtering and update cache.
      final filteredList = _applyTabFilter(list, requestedTab, requestedRange);
      _cache[cacheKey] = list;
      setState(() {
        _items
          ..clear()
          ..addAll(filteredList);
        _loading = false;
        _hasLoadedOnce = true;
      });
      // Fill missing crate counts in background without blocking the list.
      unawaited(_hydrateMissingCrateCounts(
        tab: requestedTab,
        range: requestedRange,
      ));
    } catch (e) {
      if (!mounted) return;
      if (requestedTab != _tab || requestedRange != _range) return;
      setState(() => _loading = false);
      if (!_hasLoadedOnce || userRefresh) {
        showToast(context, e is ApiException ? e.message : 'Could not load orders');
      }
    } finally {
      _loadingInFlight = false;
      // If filters changed while a request was in flight, reload latest.
      if (mounted && (requestedTab != _tab || requestedRange != _range)) {
        Future.microtask(_load);
      }
    }
  }

  Future<void> _hydrateMissingCrateCounts({
    required String tab,
    required String range,
  }) async {
    for (var i = 0; i < _items.length; i++) {
      if (!mounted || tab != _tab || range != _range) return;
      final order = _items[i];
      final hasCount = order['crateCount'] != null;
      final hasCrates = mapList(order['crates']).isNotEmpty;
      if (hasCount || hasCrates) continue;
      final id = asString(order['id']);
      if (id.isEmpty) continue;
      try {
        final detail = await widget.state.api.get('/v1/orders/$id');
        if (!mounted || tab != _tab || range != _range) return;
        if (detail is! Map) continue;
        final d = Map<String, dynamic>.from(detail);
        final crates = mapList(d['crates']);
        final count = d['crateCount'] ?? (crates.isNotEmpty ? crates.length : null);
        if (count == null && crates.isEmpty) continue;
        setState(() {
          final idx = _items.indexWhere((o) => asString(o['id']) == id);
          if (idx < 0) return;
          _items[idx] = {
            ..._items[idx],
            if (crates.isNotEmpty) 'crates': crates,
            'crateCount': count ?? crates.length,
          };
        });
      } catch (_) {}
    }
  }

  Future<void> _setOnline() async {
    try {
      await widget.state.toggleOnline(true);
      await _load();
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : 'Could not go online');
    }
  }

  Future<void> _demo() async {
    if (_creatingDemo) return;
    setState(() => _creatingDemo = true);
    try {
      final res = await widget.state.api.post('/v1/demo-order');
      final map = res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
      final orderId = asString(map['orderId'], asString(map['id'])).trim();
      if (orderId.isEmpty) {
        if (mounted) {
          showToast(context, 'Demo order was created but no order ID was returned. Pull to refresh orders.');
          await _load();
        }
        return;
      }

      // Refresh from backend so we show the real server order (not a local mock).
      // Server trial orders stay on the backend only: keeping a local copy in
      // `state.demoOrders` would make later screens treat it as an on-device
      // demo order and shadow the server's delivered state.
      await _load();
    } catch (e) {
      if (mounted) {
        if (e is ApiException && e.status == 403) {
          showToast(
            context,
            'Demo order is not available (HTTP 403). Your account/server is not configured for trial demo orders. Ask backend to allow demo orders for this environment/account.',
          );
        } else {
          final msg = e is ApiException ? e.message : 'Could not create a demo order';
          showToast(context, msg);
        }
      }
    } finally {
      if (mounted) setState(() => _creatingDemo = false);
    }
  }

  Future<void> _open(Map<String, dynamic> o) async {
    final id = asString(o['id']).trim();
    if (id.isEmpty) {
      showToast(context, 'This order is missing an ID and cannot be opened.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderDetailScreen(
        state: widget.state,
        orderId: asString(o['id']),
        demoOrder: widget.state.isLocalDemoOrder(o) ? o : null,
      ),
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final online = widget.state.online;
    final offline = _tab == 'active' && !online;
    final query = _search.text.trim().toLowerCase();
    final searching = _tab == 'completed' && _searchOpen && query.isNotEmpty;
    final filtered = searching
        ? _items.where((o) {
            final s = '${asString(o['orderCode'])} ${asString(o['customerName'])} ${asString(o['hubName'])}'.toLowerCase();
            return s.contains(query);
          }).toList()
        : _items;

    final deliveredCount = _items.where((o) => o['status'] == 'delivered').length;
    final cancelledCount = _items.where((o) => o['status'] == 'cancelled').length;
    final ratingText = asDouble(widget.state.partner?['rating']).toStringAsFixed(1);

    return DesignCanvas(
      bottomNav: BottomNav(
        active: 'orders',
        onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 1),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -250) _swipeTab(1);
          if (v > 250) _swipeTab(-1);
        },
        child: Stack(
        children: [
          const Backdrop(),

          // Top bar
          Positioned(
            left: 20,
            top: 52,
            width: 372,
            height: 48,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 0,
              child: Row(
                children: [
                  if (!_searchOpen || _tab != 'completed')
                    const Expanded(
                      child: Text(
                        'Orders',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 30 / 24,
                          color: C.ink,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: C.green.withValues(alpha: 0.4)),
                          boxShadow: sh(6, 14, .06),
                        ),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.search, size: 16, color: C.green),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _search,
                                autofocus: true,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: C.ink,
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  hintText: 'Search order # or customer',
                                  hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            if (_search.text.isNotEmpty)
                              GestureDetector(
                                onTap: () => setState(() => _search.clear()),
                                child: const Icon(LucideIcons.x, size: 15, color: C.muted),
                              ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  BouncyTap(
                    onTap: () async {
                      if (_tab == 'completed') {
                        setState(() {
                          _searchOpen = !_searchOpen;
                          if (!_searchOpen) _search.clear();
                        });
                      } else {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => NotificationsScreen(state: widget.state),
                        ));
                        widget.state.refreshUnread();
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _searchOpen && _tab == 'completed' ? C.green : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.line.withValues(alpha: 0.9)),
                        boxShadow: sh(6, 14, .06),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            _tab == 'completed'
                                ? (_searchOpen ? LucideIcons.x : LucideIcons.search)
                                : LucideIcons.bell,
                            size: 18,
                            color: _searchOpen && _tab == 'completed' ? Colors.white : C.green,
                          ),
                          if (_tab != 'completed' && widget.state.unread > 0)
                            Positioned(
                              right: 11,
                              top: 11,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5484D),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          _segmented(y: 112),

          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              transitionBuilder: (child, anim) {
                final inAnim = Tween<Offset>(
                  begin: Offset(_tabDir * 0.10, 0),
                  end: Offset.zero,
                ).animate(anim);
                return ClipRect(
                  child: SlideTransition(
                    position: inAnim,
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                );
              },
              child: KeyedSubtree(
              key: ValueKey(_tab),
              child: Stack(clipBehavior: Clip.none, children: [
          if (_tab == 'active' && !offline) ...[
            Positioned(
              left: 20,
              top: 178,
              width: 374,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Let’s keep it ',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 29, fontWeight: FontWeight.w700, height: 40.6 / 29, color: C.ink)),
                  const GradientText(
                    'fresh.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 29, fontWeight: FontWeight.w700, height: 40.6 / 29),
                    gradient: LinearGradient(colors: [Color(0xFF5D8A22), Color(0xFF8C7E0C)]),
                  ),
                ],
              ),
            ),
            DTxt(
              _loading && _items.isEmpty ? 'Loading your orders...' : '${_items.length} active order${_items.length == 1 ? '' : 's'}',
              x: 20,
              y: 219,
              s: 13,
              wt: FontWeight.w500,
              lh: 18.2,
              c: C.muted,
            ),
            if (!_loading && _items.isEmpty)
              _empty(y: 254, title: 'No active orders right now', text: 'Stay online inside your zone. New orders appear here the moment the hub assigns them.', onDemo: _demo)
            else
              Positioned(
                left: 20,
                top: 254,
                width: 372,
                height: 552,
                child: RefreshIndicator(
                  color: C.green,
                  onRefresh: () => _load(userRefresh: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (_, i) => _OrderCard(order: _items[i], primary: i == 0, onTap: () => _open(_items[i])),
                  ),
                ),
              ),
          ],

          if (offline) ...[
            DBox(x: 20, y: 178, w: 372, h: 67, r: 22, bg: const Color(0xFFFFF5D9), border: Border.all(color: const Color(0xFFF0DC8C))),
            const Positioned(left: 36, top: 203, child: Icon(LucideIcons.wifiOff, size: 16, color: Color(0xFF795109))),
            Positioned(
              left: 65,
              top: 194,
              width: 255,
              child: Text.rich(
                const TextSpan(children: [
                  TextSpan(text: "You're offline.", style: TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' Go online to receive new orders.'),
                ]),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w500, color: Color(0xFF795109), height: 20 / 13.5),
              ),
            ),
            ToggleSwitch(x: 328, y: 197, on: false, onChanged: (_) => _setOnline()),
            if (_items.isEmpty)
              _empty(
                y: 262,
                title: 'No active orders right now',
                text: 'Go online inside your zone. New orders appear here the moment the hub assigns them.',
              )
            else ...[
              DTxt(
                '${_items.length} order${_items.length == 1 ? '' : 's'} still open · Offline',
                x: 20,
                y: 256,
                s: 13,
                wt: FontWeight.w500,
                lh: 18.2,
                c: C.muted,
              ),
              Positioned(
                left: 20,
                top: 286,
                width: 372,
                height: 432,
                child: RefreshIndicator(
                  color: C.green,
                  onRefresh: () => _load(userRefresh: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (_, i) => _OrderCard(order: _items[i], primary: i == 0, onTap: () => _open(_items[i])),
                  ),
                ),
              ),
            ],
            Positioned(left: 20, top: 735, child: Btn(w: 198, label: 'GO ONLINE', onTap: _setOnline)),
            Positioned(
              left: 229,
              top: 735,
              child: Btn(
                w: 163,
                kind: BtnKind.outline,
                label: 'MY ZONE',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ZoneScreen(state: widget.state)),
                ),
              ),
            ),
          ],

          if (_tab == 'upcoming') ...[
            const DTxt('Next in your queue', x: 20, y: 178, w: 374, s: 29, wt: FontWeight.w700, lh: 40.6),
            const DTxt('Scheduled orders show up here before they start.', x: 20, y: 219, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
            if (!_loading && _items.isEmpty)
              _empty(y: 254, title: 'Nothing scheduled yet', text: 'Orders booked for later in the day will appear here.')
            else
              Positioned(
                left: 20,
                top: 254,
                width: 372,
                height: 552,
                child: RefreshIndicator(
                  color: C.green,
                  onRefresh: () => _load(userRefresh: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (_, i) => _OrderCard(order: _items[i], primary: false, onTap: () => _open(_items[i])),
                  ),
                ),
              ),
          ],

          // Improved Delivery History view
          if (_tab == 'completed') ...[
            Positioned(
              left: 20,
              top: 178,
              width: 372,
              height: 80,
              child: Row(
                children: [
                  Expanded(
                    child: _HistoryStatCard(
                      icon: LucideIcons.packageCheck,
                      iconBg: const Color(0xFFEEF5DB),
                      iconColor: C.green,
                      value: deliveredCount.toString(),
                      label: 'Delivered',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HistoryStatCard(
                      icon: LucideIcons.xCircle,
                      iconBg: const Color(0xFFFDE0DD),
                      iconColor: C.danger,
                      value: cancelledCount.toString(),
                      label: 'Cancelled',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HistoryStatCard(
                      icon: LucideIcons.star,
                      iconBg: const Color(0xFFFFF3BF),
                      iconColor: const Color(0xFF9E6B00),
                      value: ratingText,
                      label: 'Rating',
                    ),
                  ),
                ],
              ),
            ),

            // Animated time-range filter chips
            Positioned(
              left: 20,
              top: 270,
              width: 372,
              height: 40,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: Row(
                  children: [
                    for (final r in _ranges)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: BouncyTap(
                          onTap: () {
                            if (_range == r.$2) return;
                            setState(() => _range = r.$2);
                            _load();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            decoration: BoxDecoration(
                              gradient: _range == r.$2
                                  ? const LinearGradient(colors: [C.green, C.accent])
                                  : null,
                              color: _range == r.$2 ? null : Colors.white,
                              borderRadius: BorderRadius.circular(19),
                              border: _range == r.$2 ? null : Border.all(color: C.line),
                              boxShadow: _range == r.$2 ? sh(5, 10, .14) : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              r.$1,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _range == r.$2 ? Colors.white : C.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            Positioned(
              left: 20,
              top: 320,
              width: 372,
              child: Row(
                children: [
                  Text(
                    _ranges.firstWhere((r) => r.$2 == _range).$1.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: C.accent,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${filtered.length} ${filtered.length == 1 ? 'trip' : 'trips'}',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: C.muted,
                    ),
                  ),
                ],
              ),
            ),

            if (_loading && _items.isEmpty)
              const DTxt('Loading...', x: 20, y: 370, w: 372, s: 13, c: C.muted, align: TextAlign.center)
            else if (filtered.isEmpty)
              Positioned(
                left: 20,
                top: 344,
                width: 372,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: C.line),
                    boxShadow: sh(8, 20, .04),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF5DB),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFD4E5B2)),
                        ),
                        child: Icon(
                          _search.text.trim().isNotEmpty ? LucideIcons.searchX : LucideIcons.history,
                          size: 26,
                          color: C.green,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _search.text.trim().isNotEmpty ? 'No matching deliveries' : 'No completed deliveries yet',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _search.text.trim().isNotEmpty
                            ? 'Try another order code or customer name.'
                            : 'Completed and cancelled trips in this period will show up here.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: C.muted,
                          height: 18.5 / 13,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Positioned(
                left: 20,
                top: 344,
                width: 372,
                height: 464,
                child: ListView.separated(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 18),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final d = filtered[i];
                    return _HistoryTripCard(
                      order: d,
                      onTap: () => _open(d),
                    );
                  },
                ),
              ),
          ],
              ]),
            ),
          ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _segmented({required double y}) {
    const tabs = [('active', 'Active'), ('upcoming', 'Upcoming'), ('completed', 'Completed')];
    final i = tabs.indexWhere((t) => t.$1 == _tab);
    return Positioned(
      left: 20,
      top: y,
      width: 372,
      height: 52,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.line),
          boxShadow: sh(6, 14, .04),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pillW = constraints.maxWidth / tabs.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: i * pillW,
                  top: 0,
                  width: pillW,
                  height: constraints.maxHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [C.green, C.accent]),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: sh(6, 12, .16),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var j = 0; j < 3; j++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            final next = tabs[j].$1;
                            _switchTab(next);
                          },
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 180),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tabs[j].$1 == _tab ? Colors.white : C.muted,
                              ),
                              child: Text(tabs[j].$2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _empty({required double y, required String title, required String text, VoidCallback? onDemo}) {
    return Stack(
      children: [
        DBox(x: 20, y: y, w: 372, h: 293, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
        DImg('assets/art/basket.png', x: 120, y: y + 31, w: 180, h: 130),
        Pill(x: 149, y: y + 163, w: 114, label: 'All caught up', bg: pillOk.bg, fg: pillOk.fg, dot: pillOk.fg),
        DTxt(title, x: 20, y: y + 197, w: 372, s: 20, wt: FontWeight.w700, lh: 28, align: TextAlign.center),
        DTxt(text, x: 40, y: y + 228, w: 332, s: 13.5, wt: FontWeight.w500, lh: 20, c: C.muted, align: TextAlign.center),
        if (onDemo != null)
          Positioned(
            left: 56,
            top: y + 305,
            child: Btn(
              w: 300,
              h: 44,
              fs: 12,
              kind: BtnKind.yellow,
              icon: LucideIcons.packagePlus,
              label: _creatingDemo ? 'CREATING…' : 'CREATE A DEMO ORDER (TRIAL)',
              onTap: _creatingDemo ? null : onDemo,
            ),
          ),
      ],
    );
  }
}

class _HistoryStatCard extends StatelessWidget {
  const _HistoryStatCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: C.line),
        boxShadow: sh(8, 18, .04),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 13, color: iconColor),
              ),
              const SizedBox(width: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  value,
                  key: ValueKey(value),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: C.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: C.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTripCard extends StatelessWidget {
  const _HistoryTripCard({required this.order, required this.onTap});

  final Map<String, dynamic> order;
  final VoidCallback onTap;

  /// Prefer the backend's saved earning, falling back to base + distance + tip
  /// when the list payload omits `earningPaise`.
  int _earningPaise(Map<String, dynamic> o) {
    final saved = asInt(o['earningPaise']);
    if (saved > 0) return saved;
    return asInt(o['payBasePaise']) +
        asInt(o['payDistancePaise']) +
        asInt(o['tipPaise']);
  }

  @override
  Widget build(BuildContext context) {
    final ok = order['status'] == 'delivered';
    final crates = asInt(order['crateCount']);
    final dist = asDouble(order['distanceKm']);
    final earning = _earningPaise(order);
    final sub = ok
        ? '${dateTime(order['deliveredAt'])}${dist > 0 ? ' · $dist km' : ''}${crates > 0 ? ' · $crates crates' : ''}'
        : 'Cancelled${asString(order['hubName']).isNotEmpty ? ' · ${asString(order['hubName'])}' : ''}';

    return BouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.line),
          boxShadow: sh(6, 16, .04),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ok ? const Color(0xFFEEF5DB) : const Color(0xFFFDE0DD),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: ok ? const Color(0xFFD5E5B4) : const Color(0xFFF5C2BC),
                ),
              ),
              child: Icon(
                ok ? LucideIcons.packageCheck : LucideIcons.x,
                size: 19,
                color: ok ? C.green : C.danger,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${asString(order['orderCode'])} · ${asString(order['customerName'])}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: C.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  ok ? money(earning) : '–',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: ok ? C.accent : C.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Pill(
                  label: ok ? 'Delivered' : 'Cancelled',
                  bg: ok ? pillOk.bg : pillBad.bg,
                  fg: ok ? pillOk.fg : pillBad.fg,
                  dot: ok ? pillOk.fg : pillBad.fg,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.primary, required this.onTap});

  final Map<String, dynamic> order;
  final bool primary;
  final VoidCallback onTap;

  /// Prefer the backend's saved earning, falling back to base + distance + tip
  /// when the list payload omits `earningPaise`.
  int _earningPaise(Map<String, dynamic> o) {
    final saved = asInt(o['earningPaise']);
    if (saved > 0) return saved;
    return asInt(o['payBasePaise']) +
        asInt(o['payDistancePaise']) +
        asInt(o['tipPaise']);
  }

  @override
  Widget build(BuildContext context) {
    final status = asString(order['status']);
    final ready = status != 'assigned';
    final steps = _OrdersTabState._progress[status] ?? 0;
    final scheduled = order['scheduledFor'];
    final sub = scheduled != null
        ? 'Scheduled · ${dateTime(scheduled)}'
        : 'Assigned ${dateTime(order['createdAt'])} · ${asInt(order['crateCount'])} crates';

    return BouncyTap(
      onTap: onTap,
      child: Container(
        width: 372,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: C.line),
          boxShadow: sh(8, 20, .05),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('#${asString(order['orderCode'])}',
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
                      const SizedBox(height: 2),
                      Text(sub, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Pill(
                    label: ready ? statusLabel(status) : 'New · accept it',
                    bg: ready ? C.green : pillWarn.bg,
                    fg: ready ? const Color(0xFFD6EE75) : pillWarn.fg,
                    dot: ready ? const Color(0xFFD6EE75) : pillWarn.fg,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      height: 5,
                      margin: EdgeInsets.only(right: i == 3 ? 0 : 3.7),
                      decoration: BoxDecoration(
                        gradient: i < steps && ready
                            ? const LinearGradient(colors: [C.green, C.accent])
                            : null,
                        color: i < steps ? (ready ? null : const Color(0xFFE9B32C)) : const Color(0xFFE2EADC),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 11),
            _placeRow(const Color(0xFFEEF5DB), LucideIcons.package, asString(order['hubName']), 'Pickup point'),
            const SizedBox(height: 6),
            _placeRow(const Color(0xFFFFF3BF), LucideIcons.mapPin, asString(order['customerName']), asString(order['dropAddress'])),
            const SizedBox(height: 11),
            Row(
              children: [
                Text(
                  '${asDouble(order['distanceKm'])} km${asInt(order['etaMinutes']) > 0 ? ' · ${asInt(order['etaMinutes'])} min' : ''}',
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: C.muted),
                ),
                const Spacer(),
                Text(money(_earningPaise(order)),
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700, color: C.accent)),
              ],
            ),
            const SizedBox(height: 14),
            Btn(
              w: 340,
              h: primary ? 48 : 40,
              fs: primary ? 14 : 12,
              kind: primary ? BtnKind.primary : BtnKind.muted,
              label: status == 'assigned' ? 'VIEW & ACCEPT' : (primary ? 'CONTINUE ORDER' : 'VIEW ORDER'),
              onTap: onTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeRow(Color bg, IconData icon, String title, String sub) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tile(bg: bg, icon: icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted)),
            ],
          ),
        ),
      ],
    );
  }
}
