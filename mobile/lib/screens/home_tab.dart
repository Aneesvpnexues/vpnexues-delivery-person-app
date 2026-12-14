import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/labels.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'notifications_screen.dart';
import 'order_detail_screen.dart';
import 'sos_screen.dart';
import 'zone_screen.dart';
import 'bank_payout_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  Timer? _unreadPoll;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onAppStateChanged);
    _load();
    // Keep the bell badge, active orders, and today's earnings fresh.
    _unreadPoll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
        widget.state.refreshUnread();
        _load();
      }
    });
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onAppStateChanged);
      widget.state.addListener(_onAppStateChanged);
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    _unreadPoll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
      try {
        final results = await Future.wait<dynamic>([
          widget.state.refreshEarnings(range: 'today'),
          widget.state.api.get(
            '/v1/orders',
            query: {'tab': 'active', 'limit': '20'},
          ),
        ]);
        final ordersRes = results[1];
        if (ordersRes is List) {
          _orders
            ..clear()
            ..addAll(
              ordersRes.whereType<Map>().map(
                (e) => Map<String, dynamic>.from(e),
              ),
            );
        }
      } catch (_) {
        // Keep last known orders/earnings if offline.
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _openBankPayout() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BankPayoutScreen(
          state: widget.state,
          availableBalancePaise: widget.state.availableBalancePaise,
        ),
      ),
    );
    await _load();
  }

  Future<void> _toggleOnline(bool value) async {
    try {
      await widget.state.toggleOnline(value);
      if (!mounted) return;
      if (value == false) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ZoneScreen(state: widget.state)),
        );
      } else {
        // Coming online must immediately pull any orders already waiting.
        await _load();
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errStatus,
        );
      }
    }
  }

  String _greeting(AppLocalizations l) {
    final h = DateTime.now().hour;
    if (h < 12) return l.greetingMorning;
    if (h < 17) return l.greetingAfternoon;
    return l.greetingEvening;
  }

  String _today(AppLocalizations l) {
    // Registers CLDR date symbols for every locale up front (the work is
    // synchronous; the returned future is already completed).
    initializeDateFormatting(l.localeName);
    final d = DateTime.now();
    return DateFormat.EEEE(l.localeName).add_d().add_MMMM().format(d);
  }

  /// Status label localized for the Home screen (other screens still use
  /// the English `statusLabel` from core/format.dart).
  String _status(AppLocalizations l, String status) {
    switch (status) {
      case 'assigned':
        return l.statusAssigned;
      case 'accepted':
        return l.statusAccepted;
      case 'at_pickup':
        return l.statusAtPickup;
      case 'picked_up':
        return l.statusPickedUp;
      case 'arrived':
        return l.statusArrived;
      case 'delivered':
        return l.statusDelivered;
      case 'cancelled':
        return l.statusCancelled;
      default:
        return statusText(l, status);
    }
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          state: widget.state,
          orderId: asString(order['id']),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final partner = state.partner ?? {};
    final hub = partner['hub'] is Map
        ? Map<String, dynamic>.from(partner['hub'] as Map)
        : const <String, dynamic>{};
    final online = state.online;
    final next = _orders.isNotEmpty ? _orders.first : null;
    final queued = _orders.length - 1;
    final net = state.todayEarningsPaise;
    final available = state.availableBalancePaise;
    final deliveries = state.todayDeliveries;

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          Positioned(
            left: 20,
            top: 36,
            width: 372,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Logo(s: 44),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _today(l),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: C.muted,
                        ),
                      ),
                      Text(
                        l.greetingName(_greeting(l), firstName(state.name)),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: C.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => SosScreen(state: state)),
                    ),
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 78, minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: C.danger,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: sh(10, 20, .2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            LucideIcons.alertTriangle,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            l.sosLabel,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => NotificationsScreen(state: state),
                        ),
                      );
                      state.refreshUnread();
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: sh(4, 12, .05),
                      ),
                      child: Stack(
                        children: [
                          const Positioned(
                            left: 14,
                            top: 14,
                            child: Icon(
                              LucideIcons.bell,
                              size: 20,
                              color: C.green,
                            ),
                          ),
                          if (state.unread > 0)
                            const Positioned(
                              left: 29,
                              top: 21,
                              child: SizedBox(
                                width: 5,
                                height: 5,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color(0xFFE5484D),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // online bar
          Positioned(
            left: 20,
            top: 126,
            width: 372,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 23,
                    height: 23,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: online
                          ? const Color(0xFFD9F0DF)
                          : const Color(0xFFE6E9E4),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: online
                            ? const Color(0xFF2FB463)
                            : const Color(0xFF9AA69E),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    online ? l.online : l.offline,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 19.6 / 14,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ZoneScreen(state: state),
                        ),
                      ),
                      child: Text(
                        '${l.hubRadiusKm(asString(hub['name'], l.noHub).replaceAll(RegExp(r' Hub$'), ''), asInt(partner['deliveryRadiusKm'], 5))} • ${l.change}',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                          color: C.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ToggleSwitch(on: online, onChanged: _toggleOnline),
                ],
              ),
            ),
          ),

          // hero card
          DBox(
            x: 20,
            y: 188,
            w: 372,
            h: 352,
            r: 32,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF063A2A), Color(0xFF1F7945)],
            ),
            shadow: sh(18, 28, .2),
          ),
          if (next != null) ...[
            Pill(
              x: 117,
              y: 210,
              w: 168,
              label: next['status'] == 'assigned'
                  ? l.newOrderPill
                  : l.nextPill(_status(l, asString(next['status']))),
              bg: const Color(0xFF356D35),
              fg: const Color(0xFFDFEE91),
            ),
            DTxt(
              (next['status'] == 'picked_up' || next['status'] == 'arrived')
                  ? l.orderOnWay(asString(next['orderCode']))
                  : l.orderAtHub(asString(next['orderCode'])),
              x: 33,
              y: 244,
              w: 346,
              s: 20,
              wt: FontWeight.w700,
              lh: 26,
              c: Colors.white,
              align: TextAlign.center,
              maxLines: 2,
            ),
            const DBox(x: 110, y: 302, w: 184, h: 184, r: 92, border: null),
            Positioned(
              left: 110,
              top: 302,
              width: 184,
              height: 184,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFB9C74A),
                    style: BorderStyle.solid,
                  ),
                ),
              ),
            ),
DBox(
              x: 119,
              y: 311,
              w: 166,
              h: 166,
              r: 83,
              bg: const Color(0xE6286034),
            ),
DBox(
              x: 128,
              y: 320,
              w: 148,
              h: 148,
              r: 74,
              bg: const Color(0xFF41652F),
            ),
DBox(
              x: 136,
              y: 328,
              w: 132,
              h: 132,
              r: 66,
              gradient: const RadialGradient(
                center: Alignment(0, -.24),
                radius: .9,
                colors: [
                  Color(0xFFFFF27A),
                  Color(0xFFF8DC36),
                  Color(0xFFEFC81F),
                ],
              ),
              onTap: () => _openOrder(next),
              child: Stack(
                children: [
                  const Positioned(
                    left: 45,
                    top: 23,
                    child: Icon(LucideIcons.scan, size: 42, color: C.ink),
                  ),
                  Positioned(
                    left: 0,
                    top: 66,
                    width: 132,
                    child: Text(
                      next['status'] == 'assigned'
                          ? l.viewOrder
                          : l.continueBtn,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: C.green,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 94,
                    width: 132,
                    child: Text(
                      _status(l, asString(next['status'])),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF49622D),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Pill(
              x: 44,
              y: 504,
              w: 175,
              label: asString(next['hubName']),
              bg: const Color(0xFF34825A),
              fg: Colors.white,
            ),
            Pill(
              x: 235.75,
              y: 504,
              w: 132,
              label: l.crates(asInt(next['crateCount'])),
              bg: const Color(0xFF34825A),
              fg: Colors.white,
            ),
          ] else ...[
            Pill(
              x: 131,
              y: 210,
              w: 150,
              label: _loading ? l.checkingOrders : l.allCaughtUp,
              bg: const Color(0xFF356D35),
              fg: const Color(0xFFDFEE91),
            ),
            DTxt(
              _loading ? l.loadingOrders : l.noOrders,
              x: 43,
              y: 238,
              w: 326,
              s: 22,
              wt: FontWeight.w700,
              lh: 26,
              c: Colors.white,
              align: TextAlign.center,
              maxLines: 2,
            ),
            DTxt(
              online ? l.stayOnline : l.goOnline,
              x: 53,
              y: 294,
              w: 306,
              s: 13,
              wt: FontWeight.w500,
              lh: 19,
              c: const Color(0xFFCFE3D0),
              align: TextAlign.center,
              maxLines: 3,
            ),
            Positioned(
              left: 146,
              top: 372,
              width: 120,
              height: 120,
              child: const Center(
                child: Icon(
                  LucideIcons.packagePlus,
                  size: 50,
                  color: Color(0xFFDFEE91),
                ),
              ),
            ),
          ],

          // secondary card
          Positioned(
            left: 20,
            top: 556,
            width: 372,
            child: Container(
              constraints: const BoxConstraints(minHeight: 157),
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: sh(8, 22, .05),
              ),
              child: next != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                l.thenDeliverTo,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 22.4 / 16,
                                  color: C.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                              decoration: BoxDecoration(
                                color: C.green,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _status(l, asString(next['status'])),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFD6EE75),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3BF),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(LucideIcons.mapPin, size: 21, color: C.green),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    asString(next['customerName']),
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 21 / 15,
                                      color: C.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    asString(next['dropAddress']),
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      height: 16.8 / 12,
                                      color: C.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              money(asInt(next['earningPaise'])),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                height: 23.8 / 17,
                                color: C.accent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1, thickness: 1, color: C.tint5),
                        const SizedBox(height: 8),
                        Text(
                          '${asInt(next['etaMinutes']) > 0 ? l.orderMeta(asDouble(next['distanceKm']).toStringAsFixed(1), asInt(next['etaMinutes']), l.crates(asInt(next['crateCount']))) : l.orderMetaNoEta(asDouble(next['distanceKm']).toStringAsFixed(1), l.crates(asInt(next['crateCount'])))}${queued > 0 ? ' • ${l.moreQueued(queued)}' : ''}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 18.2 / 13,
                            color: C.muted,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                l.yourDaySoFar,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 22.4 / 16,
                                  color: C.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                              decoration: BoxDecoration(
                                color: online ? pillOk.bg : pillWarn.bg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                online ? l.online : l.offline,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: online ? pillOk.fg : pillWarn.fg,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              width: 36,
                              height: 36,
                              child: Center(child: Icon(LucideIcons.wallet, size: 21, color: C.green)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.deliveriesToday(deliveries),
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 21 / 15,
                                      color: C.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l.earningsCreditNote,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      height: 16.8 / 12,
                                      color: C.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              money(net),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                height: 23.8 / 17,
                                color: C.accent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1, thickness: 1, color: C.tint5),
                        const SizedBox(height: 8),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onOpenTab(2),
                          child: Text(
                            l.viewEarnings,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              height: 18.2 / 13,
                              color: C.green,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),

          // Entire Today Earned / Available to withdraw card opens Bank payout.
          Positioned(
            left: 20,
            top: 724,
            width: 372,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _openBankPayout,
              child: Container(
                constraints: const BoxConstraints(minHeight: 82),
                padding: const EdgeInsets.fromLTRB(17, 12, 44, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF5DB),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l.todayEarned(money(net)),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 22.4 / 14,
                              color: C.ink,
                            ),
                          ),
                          Text(
                            l.availableToWithdraw(money(available)),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              height: 18.2 / 11,
                              color: C.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(LucideIcons.chevronRight, size: 20, color: C.green),
                  ],
                ),
              ),
            ),
          ),

          BottomNav(
            active: 'home',
            onTap: (k) => widget.onOpenTab(
              {'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 0,
            ),
          ),
        ],
      ),
    );
  }
}
