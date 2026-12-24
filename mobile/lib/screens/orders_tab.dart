import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'order_detail_screen.dart';
import 'notifications_screen.dart';
import 'zone_screen.dart';
import '../i18n/tr_text.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String _tab = 'active';
  String _range = 'today';
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _creatingDemo = false;
  bool _searchOpen = false;
  bool _loadingInFlight = false;
  late int _session;
  final _search = TextEditingController();

  static const _ranges = [
    ('Today', 'today'),
    ('This week', 'week'),
    ('This month', 'month'),
    ('All time', 'all'),
  ];
  static const _progress = {
    'assigned': 1,
    'accepted': 2,
    'at_pickup': 2,
    'picked_up': 3,
    'arrived': 4,
  };

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    widget.state.addListener(_onAppStateChanged);
    _load();
  }

  void _onAppStateChanged() {
    // Refresh when app state changes (e.g. demo order stored), but avoid
    // overlapping requests.
    if (!mounted) return;
    if (_session != widget.state.sessionRevision) {
      _session = widget.state.sessionRevision;
      setState(() { _items.clear(); _loading = false; });
      if (widget.state.loggedIn) _load();
      return;
    }
    if (!_loading) _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    _search.dispose();
    super.dispose();
  }

  String? _rangeQueryFor(String range) {
    switch (range) {
      case 'today':
      case 'week':
      case 'month':
      case 'all':
        return range;
    }
    return null;
  }

  Future<void> _load() async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    final requestedTab = _tab;
    final requestedRange = _range;
    final requestedSession = widget.state.sessionRevision;
    if (mounted) setState(() => _loading = true);
    try {
      final query = <String, String>{'tab': requestedTab};
      final range = _rangeQueryFor(requestedRange);
      if (requestedTab == 'completed' && range != null) query['range'] = range;
      final res = await widget.state.api.get('/v1/orders', query: query);
      final list = res is List
          ? res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      if (requestedTab == 'completed') await _fillMissingEarnings(list);
      if (!mounted) return;
      // Ignore stale responses after tab/range changes.
      if (requestedTab != _tab || requestedRange != _range || requestedSession != widget.state.sessionRevision) return;
      setState(() {
        _items
          ..clear()
          ..addAll(_withDemoOrders(list, requestedTab, requestedRange));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (requestedTab != _tab || requestedRange != _range || requestedSession != widget.state.sessionRevision) return;
      final local = _withDemoOrders(const [], requestedTab, requestedRange);
      setState(() {
        _items
          ..clear()
          ..addAll(local);
        _loading = false;
      });
      if (local.isEmpty) {
        showToast(context, e is ApiException ? e.message : 'Could not load orders');
      }
    } finally {
      _loadingInFlight = false;
      // If filters changed while a request was in flight, reload latest.
      if (mounted && widget.state.loggedIn && (requestedTab != _tab || requestedRange != _range || requestedSession != widget.state.sessionRevision)) {
        Future.microtask(_load);
      }
    }
  }

  /// The order list can report 0 for a delivered order that was paid. In that
  /// case take the amount from the order detail: base + distance + tip.
  Future<void> _fillMissingEarnings(List<Map<String, dynamic>> orders) async {
    final zero = orders.where((o) =>
        asString(o['status']).toLowerCase() != 'cancelled' &&
        asString(o['id']).isNotEmpty &&
        asInt(o['earningPaise']) == 0);
    await Future.wait(zero.map((o) async {
      try {
        final res = await widget.state.api.get('/v1/orders/${asString(o['id'])}');
        if (res is! Map) return;
        final total = asInt(res['payBasePaise']) +
            asInt(res['payDistancePaise']) +
            asInt(res['tipPaise']);
        if (total > 0) o['earningPaise'] = total;
      } catch (_) {
        // Keep the list value if the detail cannot be loaded.
      }
    }));
  }

  Future<void> _setOnline() async {
    try {
      await widget.state.toggleOnline(true);
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not go online',
        );
      }
    }
  }

  List<Map<String, dynamic>> _withDemoOrders(
    List<Map<String, dynamic>> server,
    String tab,
    String range,
  ) {
    final List<Map<String, dynamic>> local;
    if (tab == 'completed') {
      local = widget.state.demoDeliveredOrdersFor(range);
    } else if (tab == 'active') {
      local = widget.state.demoOrders.where((o) {
        final status = asString(o['status']).toLowerCase();
        return status != 'delivered' && status != 'cancelled';
      }).toList();
    } else if (tab == 'upcoming') {
      // Upcoming shows only orders that are still pending delivery.
      local = widget.state.demoOrders.where((o) {
        final status = asString(o['status']).toLowerCase();
        return status != 'delivered' && status != 'cancelled';
      }).toList();
    } else {
      local = const [];
    }
    final out = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final order in [
      ...local.map((e) => Map<String, dynamic>.from(e)),
      ...server,
    ]) {
      final id = asString(order['id']);
      if (id.isNotEmpty && !seen.add(id)) continue;
      if (!_statusMatchesTab(order, tab)) continue;
      out.add(order);
    }
    return out;
  }

  bool _statusMatchesTab(Map<String, dynamic> order, String tab) {
    final status = asString(order['status']).toLowerCase().trim();
    final isDelivered = status == 'delivered';
    final isCancelled = status == 'cancelled';
    switch (tab) {
      case 'completed':
        // Delivered orders must appear only in Completed.
        return isDelivered || isCancelled;
      case 'upcoming':
        // Upcoming must never show delivered (or cancelled) orders.
        return !isDelivered && !isCancelled;
      case 'active':
        return !isDelivered && !isCancelled;
      default:
        return true;
    }
  }

  Future<void> _openLocalDemo() async {
    final demo = widget.state.createLocalDemoOrder();
    final id = asString(demo['id']);
    if (!mounted) return;
    showToast(
      context,
      'Demo order created. Use delivery code 7391 to complete it.',
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          state: widget.state,
          orderId: id,
          demoOrder: demo,
        ),
      ),
    );
    await _load();
  }

  Future<void> _demo() async {
    if (_creatingDemo) return;
    setState(() => _creatingDemo = true);
    try {
      var orderId = '';
      try {
        final res = await widget.state.api.post('/v1/demo-order');
        final map = res is Map
            ? Map<String, dynamic>.from(res)
            : <String, dynamic>{};
        orderId = asString(map['orderId'], asString(map['id'])).trim();
      } catch (e) {
        if (e is ApiException && e.status == 401) rethrow;
        // Older/stub deployments return no order, 404, 501 or are unreachable.
        // Fall through to the device-local trial order.
      }
      if (orderId.isEmpty) {
        await _openLocalDemo();
        return;
      }

      // Refresh from backend so we show the real server order (not a local mock).
      // Server trial orders stay on the backend only: keeping a local copy in
      // `state.demoOrders` would make later screens treat it as an on-device
      // demo order and shadow the server's delivered state.
      await _load();

      if (!mounted) return;

      // Play the new-order tune and vibrate in a loop until the user accepts.
      await DeliveryOrderListener.instance.playAlertSoundAndVibration();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          state: widget.state,
          orderId: orderId,
        ),
      ));
      await DeliveryOrderListener.instance.stopAlert();
      await _load();
    } catch (e) {
      await DeliveryOrderListener.instance.stopAlert();
      if (mounted) {
        if (e is ApiException && e.status == 404) {
          final code = e.code.isEmpty ? '' : ', ${e.code}';
          showToast(
            context,
            'Demo order is unavailable (HTTP 404$code): ${e.message}. '
            'Trial mode may be disabled for this environment.',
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
    Map<String, dynamic>? demo;
    for (final item in widget.state.demoOrders) {
      if (asString(item['id']) == id) {
        demo = Map<String, dynamic>.from(item);
        break;
      }
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderDetailScreen(
        state: widget.state,
        orderId: id,
        demoOrder: demo,
      ),
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final online = widget.state.online;
    final offline = _tab == 'active' && !online;
    final filtered = _tab == 'completed' && _search.text.trim().isNotEmpty
        ? _items.where((o) {
            final s =
                '${asString(o['orderCode'])} ${asString(o['customerName'])}'
                    .toLowerCase();
            return s.contains(_search.text.trim().toLowerCase());
          }).toList()
        : _items;

    return DesignCanvas(
      bottomNav: BottomNav(
        active: 'orders',
        onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 1),
      ),
      child: Stack(
        children: [
          const Backdrop(),
          const DTxt(
            'Orders',
            x: 20,
            y: 49,
            s: 24,
            wt: FontWeight.w700,
            lh: 33.6,
          ),
          RoundBtn(
            icon: _tab == 'completed' ? LucideIcons.search : LucideIcons.bell,
            dot: false,
            onTap: _tab == 'completed'
                ? () => setState(() {
                      _searchOpen = !_searchOpen;
                      if (!_searchOpen) _search.clear();
                    })
                : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NotificationsScreen(state: widget.state),
                      ),
                    ),
          ),
          _segmented(y: _tab == 'completed' ? 102 : 104),

          if (_tab == 'active' && (!offline || _items.isNotEmpty)) ...[
            Positioned(
              left: 20,
              top: 176,
              width: 374,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Let’s keep it ',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 29,
                      fontWeight: FontWeight.w700,
                      height: 40.6 / 29,
                      color: C.ink,
                    ),
                  ),
                  const GradientText(
                    'fresh.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 29,
                      fontWeight: FontWeight.w700,
                      height: 40.6 / 29,
                    ),
                    gradient: LinearGradient(
                      colors: [Color(0xFF5D8A22), Color(0xFF8C7E0C)],
                    ),
                  ),
                ],
              ),
            ),
            DTxt(
              _loading
                  ? 'Loading your orders…'
                  : '${_items.length} active order${_items.length == 1 ? '' : 's'}${offline ? ' · Offline' : ''}',
              x: 20,
              y: 215,
              s: 13,
              wt: FontWeight.w500,
              lh: 18.2,
              c: C.muted,
            ),
            if (_loading && _items.isEmpty)
              const DTxt('Loading your orders…', x: 20, y: 270, w: 372, s: 14, c: C.muted, align: TextAlign.center)
            else if (_items.isEmpty)
              _empty(y: 250, title: 'No active orders right now', text: 'Stay online inside your zone. New orders appear here the moment the hub assigns them.', onDemo: _demo)
            else
              Positioned(
                left: 20,
                top: 250,
                width: 372,
                height: 556,
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => _OrderCard(
                    order: _items[i],
                    primary: i == 0,
                    onTap: () => _open(_items[i]),
                  ),
                ),
              ),
          ],

          if (offline && _items.isEmpty) ...[
            DBox(
              x: 20,
              y: 178,
              w: 372,
              h: 67,
              r: 22,
              bg: const Color(0xFFFFF5D9),
              border: Border.all(color: const Color(0xFFF0DC8C)),
            ),
            const Positioned(
              left: 36,
              top: 203,
              child: Icon(
                LucideIcons.wifiOff,
                size: 16,
                color: Color(0xFF795109),
              ),
            ),
            Positioned(
              left: 65,
              top: 194,
              width: 255,
              child: Text.rich(
                const TextSpan(
                  children: [
                    TextSpan(
                      text: "You're offline.",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: ' Go online to receive new orders.'),
                  ],
                ),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF795109),
                  height: 20 / 13.5,
                ),
              ),
            ),
            ToggleSwitch(
              x: 328,
              y: 197,
              on: false,
              onChanged: (_) => _setOnline(),
            ),
            _empty(
              y: 264,
              title: _items.isNotEmpty
                  ? '${_items.length} order${_items.length == 1 ? '' : 's'} still open'
                  : 'No active orders right now',
              text: _items.isNotEmpty
                  ? 'Go online to keep working on your open orders.'
                  : 'Go online inside your zone. New orders appear here the moment the hub assigns them.',
            ),
            Positioned(
              left: 20,
              top: 735,
              child: Btn(w: 198, label: 'GO ONLINE', onTap: _setOnline),
            ),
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
            const DTxt('Next in your queue', x: 20, y: 176, w: 374, s: 29, wt: FontWeight.w700, lh: 40.6),
            const DTxt('Scheduled orders show up here before they start.', x: 20, y: 215, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
            if (_loading && _items.isEmpty)
              const DTxt('Loading your orders…', x: 20, y: 270, w: 372, s: 14, c: C.muted, align: TextAlign.center)
            else if (_items.isEmpty)
              _empty(y: 250, title: 'Nothing scheduled yet', text: 'Orders booked for later in the day will appear here.')
            else
              Positioned(
                left: 20,
                top: 250,
                width: 372,
                height: 556,
                child: ListView.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => _OrderCard(
                    order: _items[i],
                    primary: false,
                    onTap: () => _open(_items[i]),
                  ),
                ),
              ),
          ],

          if (_tab == 'completed') ...[
            for (var i = 0; i < 3; i++)
              DBox(
                x: 20 + i * 128.0,
                y: 175,
                w: 116,
                h: 74,
                r: 18,
                bg: Colors.white,
                border: Border.all(color: C.line),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      [
                        (_items
                                .where((o) =>
                                    asString(o['status']).toLowerCase() ==
                                    'delivered')
                                .length)
                            .toString(),
                        (_items
                                .where((o) =>
                                    asString(o['status']).toLowerCase() ==
                                    'cancelled')
                                .length)
                            .toString(),
                        asDouble(widget.state.partner?['rating'])
                            .toStringAsFixed(1),
                      ][i],
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: C.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ['Delivered', 'Cancelled', 'Rating'][i],
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: C.muted,
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              left: 20,
              top: 263,
              width: 374,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in _ranges)
                    Padding(
                      padding: const EdgeInsets.only(right: 9),
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _range = r.$2);
                          _load();
                        },
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          decoration: BoxDecoration(
                            color: _range == r.$2 ? C.green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: _range == r.$2
                                ? null
                                : Border.all(color: C.line),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            r.$1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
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
            if (_searchOpen)
              Positioned(
                left: 110,
                top: 44,
                width: 224,
                height: 40,
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: C.ink,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr(context, 'Search order or customer'),
                    hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.surface
                        : Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Theme.of(context).colorScheme.outline
                            : C.line,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: C.green),
                    ),
                  ),
                ),
              ),
            DTxt(
              _ranges.firstWhere((r) => r.$2 == _range).$1.toUpperCase(),
              x: 20,
              y: 321,
              s: 11,
              wt: FontWeight.w700,
              lh: 15.4,
              c: C.accent,
              ls: .3,
            ),
            if (_loading)
              const DTxt(
                'Loading…',
                x: 20,
                y: 360,
                w: 372,
                s: 13,
                c: C.muted,
                align: TextAlign.center,
              )
            else if (filtered.isEmpty)
              DTxt(
                _search.text.trim().isNotEmpty
                    ? 'No orders match your search.'
                    : 'No completed orders in this period yet.',
                x: 20,
                y: 370,
                w: 372,
                s: 13.5,
                wt: FontWeight.w500,
                lh: 20,
                c: C.muted,
                align: TextAlign.center,
              )
            else
              Positioned(
                left: 20,
                top: 349,
                width: 372,
                height: 460,
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.surface
                        : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.outline
                          : C.line,
                    ),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.outline
                          : C.tint5,
                    ),
                    itemBuilder: (_, i) {
                      final d = filtered[i];
                      final ok = asString(d['status']).toLowerCase() == 'delivered';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tile(
                              s: 44,
                              bg: ok
                                  ? const Color(0xFFEEF5DB)
                                  : const Color(0xFFFDE0DD),
                              icon: ok ? LucideIcons.check : LucideIcons.x,
                              c: ok ? C.green : const Color(0xFFB3261E),
                              isize: 18,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '#${asString(d['orderCode'])} · ${asString(d['customerName'])}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: C.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    ok
                                        ? 'Delivered ${dateTime(d['deliveredAt'])} · ${asDouble(d['distanceKm'])} km'
                                        : 'Cancelled',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      color: C.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  ok ? money(asInt(d['earningPaise'])) : '–',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: C.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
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
                      );
                    },
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _segmented({required double y}) {
    const tabs = [
      ('active', 'Active'),
      ('upcoming', 'Upcoming'),
      ('completed', 'Completed'),
    ];
    final i = tabs.indexWhere((t) => t.$1 == _tab);
    return Stack(
      children: [
        DBox(
          x: 20,
          y: y,
          w: 372,
          h: 56,
          r: 28,
          bg: Colors.white,
          border: Border.all(color: C.line),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 200),
          left: 24 + i * 121.33,
          top: y + 4,
          width: 121.33,
          height: 48,
          child: Container(
            decoration: BoxDecoration(
              color: C.green,
              borderRadius: BorderRadius.circular(24),
              boxShadow: sh(6, 10, .12),
            ),
          ),
        ),
        for (var j = 0; j < 3; j++)
          Positioned(
            left: 24 + j * 121.33,
            top: y + 4,
            width: 121.33,
            height: 48,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_tab == tabs[j].$1) return;
                setState(() { _tab = tabs[j].$1; _items.clear(); });
                _load();
              },
              child: Center(
                child: Text(
                  tabs[j].$2,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: tabs[j].$1 == _tab ? Colors.white : C.muted,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _empty({
    required double y,
    required String title,
    required String text,
    VoidCallback? onDemo,
  }) {
    return Stack(
      children: [
        DBox(
          x: 20,
          y: y,
          w: 372,
          h: 293,
          r: 24,
          bg: Colors.white,
          border: Border.all(color: C.line),
          shadow: sh(8, 20, .04),
        ),
        DImg('assets/art/basket.png', x: 120, y: y + 31, w: 180, h: 130),
        Pill(
          x: 149,
          y: y + 163,
          w: 114,
          label: 'All caught up',
          bg: pillOk.bg,
          fg: pillOk.fg,
          dot: pillOk.fg,
        ),
        DTxt(
          title,
          x: 20,
          y: y + 197,
          w: 372,
          s: 20,
          wt: FontWeight.w700,
          lh: 28,
          align: TextAlign.center,
        ),
        DTxt(
          text,
          x: 40,
          y: y + 228,
          w: 332,
          s: 13.5,
          wt: FontWeight.w500,
          lh: 20,
          c: C.muted,
          align: TextAlign.center,
        ),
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

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.primary,
    required this.onTap,
  });

  final Map<String, dynamic> order;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = asString(order['status']);
    final ready = status != 'assigned';
    final steps = _OrdersTabState._progress[status] ?? 0;
    final scheduled = order['scheduledFor'];
    final sub = scheduled != null
        ? 'Scheduled · ${dateTime(scheduled)}'
        : 'Assigned ${dateTime(order['createdAt'])} · ${asInt(order['crateCount'])} crates';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 372,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? scheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? scheme.outline : C.line),
        boxShadow: isDark ? const [] : sh(8, 20, .04),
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
                    Text(
                      '#${asString(order['orderCode'])}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: C.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: C.muted,
                      ),
                    ),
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
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(right: i == 3 ? 0 : 3.7),
                    decoration: BoxDecoration(
                      color: i < steps
                          ? (ready ? C.accent : const Color(0xFFE9B32C))
                          : const Color(0xFFE2EADC),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 11),
          _placeRow(
            const Color(0xFFEEF5DB),
            LucideIcons.package,
            asString(order['hubName']),
            'Pickup point',
          ),
          const SizedBox(height: 6),
          _placeRow(
            const Color(0xFFFFF3BF),
            LucideIcons.mapPin,
            asString(order['customerName']),
            asString(order['dropAddress']),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Text(
                '${asDouble(order['distanceKm'])} km${asInt(order['etaMinutes']) > 0 ? ' · ${asInt(order['etaMinutes'])} min' : ''}',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: C.muted,
                ),
              ),
              const Spacer(),
              Text(
                money(asInt(order['earningPaise'])),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: C.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Btn(
            w: 340,
            h: primary ? 48 : 40,
            fs: primary ? 14 : 12,
            kind: primary ? BtnKind.primary : BtnKind.muted,
            label: status == 'assigned'
                ? 'VIEW & ACCEPT'
                : (primary ? 'CONTINUE ORDER' : 'VIEW ORDER'),
            onTap: onTap,
          ),
        ],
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
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: C.ink,
                ),
              ),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: C.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}