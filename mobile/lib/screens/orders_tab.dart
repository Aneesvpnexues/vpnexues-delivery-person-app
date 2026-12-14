import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'order_detail_screen.dart';
import 'notifications_screen.dart';
import 'zone_screen.dart';

String _statusText(AppLocalizations l, String status) => switch (status) {
  'assigned' => l.statusAssigned,
  'accepted' => l.statusAccepted,
  'at_pickup' => l.statusAtPickup,
  'picked_up' => l.statusPickedUp,
  'arrived' => l.statusArrived,
  'delivered' => l.statusDelivered,
  'cancelled' => l.statusCancelled,
  _ => status.replaceAll('_', ' '),
};

String _rangeLabel(AppLocalizations l, String key) => switch (key) {
  'week' => l.rangeWeek,
  'month' => l.rangeMonth,
  'all' => l.rangeAll,
  _ => l.rangeToday,
};

String _tabLabel(AppLocalizations l, String key) => switch (key) {
  'upcoming' => l.tabUpcoming,
  'completed' => l.tabCompleted,
  _ => l.tabActive,
};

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
  bool _searchOpen = false;
  final _search = TextEditingController();

  static const _ranges = ['today', 'week', 'month', 'all'];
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
    _load();
    // Keep the list live: the seller can create an order at any moment, and
    // the browser app must show it without a manual refresh.
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _pollOrders());
  }

  Timer? _poll;
  bool _fetching = false;
  bool _firstLoad = true;
  Set<String> _knownOrderIds = <String>{};

  Future<void> _pollOrders() async {
    if (!mounted || _fetching) return;
    await _load();
    if (mounted && widget.state.loggedIn && !widget.state.api.isLocalSession) {
      await widget.state.refreshUnread();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _fetching) return;
    _fetching = true;

    final List<Map<String, dynamic>> fetched = <Map<String, dynamic>>[];
    try {
      if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
        final res = await widget.state.api.get(
          '/v1/orders',
          query: {'tab': _tab, 'range': _range, 'limit': '50'},
        );
        if (res is List) {
          for (final item in res) {
            if (item is Map) {
              fetched.add(Map<String, dynamic>.from(item));
            }
          }
        }
      }
    } catch (_) {
      // Keep the local demo list when the API is unreachable.
    }

    if (!mounted) {
      _fetching = false;
      return;
    }

    final items = List<Map<String, dynamic>>.from(fetched)
        .where(
          (o) => !widget.state.declinedOrderIds.contains(asString(o['id'])),
        )
        .toList();
    final newIds = <String>{};
    if (_tab == 'active') {
      for (final order in items) {
        final id = asString(order['id']);
        if (id.isNotEmpty &&
            !_knownOrderIds.contains(id) &&
            asString(order['status']) == 'assigned') {
          newIds.add(id);
        }
      }
    }
    _knownOrderIds = <String>{for (final order in items) asString(order['id'])}
      ..remove('');

    if (!mounted) {
      _fetching = false;
      return;
    }
    setState(() {
      _items
        ..clear()
        ..addAll(items);
      _loading = false;
    });
    if (!_firstLoad && newIds.isNotEmpty && mounted) {
      final first = items.firstWhere(
        (order) => asString(order['id']) == newIds.first,
        orElse: () => const <String, dynamic>{},
      );
      showToast(
        context,
        AppLocalizations.of(context)
            .newOrderNearby(asString(first['orderCode'])),
      );
    }
    _firstLoad = false;
    _fetching = false;
  }

  Future<void> _setOnline() async {
    try {
      await widget.state.toggleOnline(true);
      await _load();
    } catch (e) {
      if (mounted)
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errGoOnline,
        );
    }
  }

  Future<void> _open(Map<String, dynamic> o) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            OrderDetailScreen(state: widget.state, orderId: asString(o['id'])),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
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
      child: Stack(
        children: [
          const Backdrop(),
          DTxt(
            l.navOrders,
            x: 20,
            y: 49,
            s: 24,
            wt: FontWeight.w700,
            lh: 33.6,
          ),
          RoundBtn(
            icon: _tab == 'completed' ? LucideIcons.search : LucideIcons.bell,
            dot: _tab != 'completed' && widget.state.unread > 0,
            onTap: () {
              if (_tab == 'completed') {
                setState(() {
                  _searchOpen = !_searchOpen;
                  if (!_searchOpen) _search.clear();
                });
                return;
              }
              // On Active/Upcoming the bell opens notifications; the search
              // field only exists on the Completed tab.
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => NotificationsScreen(state: widget.state),
                    ),
                  )
                  .then((_) => widget.state.refreshUnread());
            },
          ),
          _segmented(y: _tab == 'completed' ? 102 : 104, l: l),

          if (_tab == 'active' && !offline) ...[
            Positioned(
              left: 20,
              top: 176,
              width: 374,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l.keepItFreshPre,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 29,
                        fontWeight: FontWeight.w700,
                        height: 40.6 / 29,
                        color: C.ink,
                      ),
                    ),
                    GradientText(
                      l.keepItFreshAccent,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 29,
                        fontWeight: FontWeight.w700,
                        height: 40.6 / 29,
                      ),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF5D8A22), Color(0xFF8C7E0C)],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            DTxt(
              _loading
                  ? l.loadingYourOrders
                  : l.activeOrderCount(_items.length),
              x: 20,
              y: 215,
              s: 13,
              wt: FontWeight.w500,
              lh: 18.2,
              c: C.muted,
            ),
            if (_loading && _items.isEmpty)
              const Positioned(
                left: 20,
                top: 320,
                width: 372,
                child: Center(child: CircularProgressIndicator(color: C.green)),
              )
            else if (!_loading && _items.isEmpty)
              _empty(y: 250, title: l.noActiveOrders, text: l.stayOnlineZone)
            else
              Positioned(
                left: 20,
                top: 250,
                width: 372,
                height: 556,
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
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

          if (offline) ...[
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
                TextSpan(
                  children: [
                    TextSpan(
                      text: l.youreOffline,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: l.goOnlineReceive),
                  ],
                ),
                maxLines: 2,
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
                  ? l.ordersStillOpen(_items.length)
                  : l.noActiveOrders,
              text: _items.isNotEmpty
                  ? l.goOnlineKeepWorking
                  : l.stayOnlineZone,
            ),
            Positioned(
              left: 20,
              top: 735,
              child: Btn(w: 198, label: l.goOnlineBtn, onTap: _setOnline),
            ),
            Positioned(
              left: 229,
              top: 735,
              child: Btn(
                w: 163,
                kind: BtnKind.outline,
                label: l.myZoneBtn,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ZoneScreen(state: widget.state),
                    ),
                  );
                },
              ),
            ),
          ],

          if (_tab == 'upcoming') ...[
            DTxt(
              l.nextInQueue,
              x: 20,
              y: 176,
              w: 372,
              s: 28,
              wt: FontWeight.w700,
              lh: 38,
            ),
            DTxt(
              l.scheduledNote,
              x: 20,
              y: 216,
              w: 372,
              s: 13,
              wt: FontWeight.w500,
              lh: 18.2,
              c: C.muted,
              maxLines: 3,
            ),
            if (_loading && _items.isEmpty)
              const Positioned(
                left: 20,
                top: 320,
                width: 372,
                child: Center(child: CircularProgressIndicator(color: C.green)),
              )
            else if (!_loading && _items.isEmpty)
              _empty(y: 260, title: l.nothingScheduled, text: l.bookedForLater)
            else
              Positioned(
                left: 20,
                top: 260,
                width: 372,
                height: 556,
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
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
                        (_items.where((o) => o['status'] == 'delivered').length)
                            .toString(),
                        (_items.where((o) => o['status'] == 'cancelled').length)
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
                      [l.statusDelivered, l.statusCancelled, l.statRating][i],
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
              child: Row(
                children: [
                  for (final r in _ranges)
                    Padding(
                      padding: const EdgeInsets.only(right: 9),
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _range = r);
                          _load();
                        },
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _range == r ? C.green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: _range == r
                                ? null
                                : Border.all(color: C.line),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _rangeLabel(l, r),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _range == r ? Colors.white : C.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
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
                    hintText: l.searchOrderHint,
                    hintStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: C.muted,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: C.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: const BorderSide(color: C.green),
                    ),
                  ),
                ),
              ),
            DTxt(
              _rangeLabel(l, _range).toUpperCase(),
              x: 20,
              y: 321,
              s: 11,
              wt: FontWeight.w700,
              lh: 15.4,
              c: C.accent,
              ls: .3,
            ),
            if (_loading)
              DTxt(
                l.loadingShort,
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
                    ? l.noSearchMatch
                    : l.noCompletedPeriod,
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: C.line),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 96,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: C.tint5),
                    itemBuilder: (_, i) {
                      final d = filtered[i];
                      final ok = d['status'] == 'delivered';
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
                                    l.orderCodeCustomer(
                                      asString(d['orderCode']),
                                      asString(d['customerName']),
                                    ),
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
                                        ? l.deliveredAtLine(
                                            dateTime(d['deliveredAt']),
                                            asDouble(d['distanceKm'])
                                                .toStringAsFixed(1),
                                          )
                                        : l.statusCancelled,
                                    maxLines: 2,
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
                                  ok ? money(asInt(d['earningPaise'])) : l.dash,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: C.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Pill(
                                  label: ok
                                      ? l.statusDelivered
                                      : l.statusCancelled,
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

          BottomNav(
            active: 'orders',
            onTap: (k) => widget.onOpenTab(
              {'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _segmented({required double y, required AppLocalizations l}) {
    const tabs = ['active', 'upcoming', 'completed'];
    final i = tabs.indexOf(_tab);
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
                setState(() => _tab = tabs[j]);
                _load();
              },
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _tabLabel(l, tabs[j]),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tabs[j] == _tab ? Colors.white : C.muted,
                      ),
                    ),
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
  }) {
    return Stack(
      children: [
        DBox(
          x: 20,
          y: y,
          w: 372,
          h: 352,
          r: 24,
          bg: Colors.white,
          border: Border.all(color: C.line),
          shadow: sh(8, 20, .04),
        ),
        DImg('assets/art/basket.png', x: 120, y: y + 20, w: 180, h: 130),
        Pill(
          x: 129,
          y: y + 156,
          w: 154,
          label: AppLocalizations.of(context).allCaughtUp,
          bg: pillOk.bg,
          fg: pillOk.fg,
          dot: pillOk.fg,
        ),
        DTxt(
          title,
          x: 36,
          y: y + 194,
          w: 340,
          s: 20,
          wt: FontWeight.w700,
          lh: 28,
          align: TextAlign.center,
          maxLines: 2,
        ),
        DTxt(
          text,
          x: 36,
          y: y + 254,
          w: 340,
          s: 13.5,
          wt: FontWeight.w500,
          lh: 20,
          c: C.muted,
          align: TextAlign.center,
          maxLines: 4,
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
    final l = AppLocalizations.of(context);
    final status = asString(order['status']);
    final ready = status != 'assigned';
    final steps = _OrdersTabState._progress[status] ?? 0;
    final scheduled = order['scheduledFor'];
    final sub = scheduled != null
        ? l.scheduledLine(dateTime(scheduled))
        : l.assignedLine(
            dateTime(order['createdAt']),
            l.crates(asInt(order['crateCount'])),
          );

    return Container(
      width: 372,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: C.line),
        boxShadow: sh(8, 20, .04),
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
                  label: ready ? _statusText(l, status) : l.newAcceptIt,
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
            l.pickupPoint,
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
              Flexible(
                child: Text(
                  asInt(order['etaMinutes']) > 0
                      ? l.distanceEta(
                          asDouble(order['distanceKm']).toStringAsFixed(1),
                          asInt(order['etaMinutes']),
                        )
                      : l.distanceOnly(
                          asDouble(order['distanceKm']).toStringAsFixed(1),
                        ),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: C.muted,
                  ),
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
                ? l.viewAccept
                : (primary ? l.continueOrder : l.viewOrderBtn),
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
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: C.ink,
                ),
              ),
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
      ],
    );
  }
}
