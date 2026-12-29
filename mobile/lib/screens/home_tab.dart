import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:geolocator/geolocator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../core/delivery_order_listener.dart';
import 'new_order_alert_screen.dart';
import '../ui/design.dart';
import 'notifications_screen.dart';
import 'order_detail_screen.dart';
import 'sos_screen.dart';
import 'zone_screen.dart';
import 'bank_payout_screen.dart';
import '../i18n/tr_text.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with TickerProviderStateMixin {
  final List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  bool _creating = false;
  Timer? _unreadPoll;
  StreamSubscription<DeliveryOrderRequest>? _orderSub;

  late final AnimationController _enterCtrl;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    )..forward();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    widget.state.addListener(_onAppStateChanged);
    _load();
    // Keep the bell badge, active orders, and today's earnings fresh.
    _unreadPoll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
        widget.state.refreshUnread();
        _load();
      }
    });
    _orderSub = DeliveryOrderListener.instance.stream.listen((req) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => NewOrderAlertScreen(request: req)),
      );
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
    _enterCtrl.dispose();
    _pulseCtrl.dispose();
    widget.state.removeListener(_onAppStateChanged);
    _unreadPoll?.cancel();
    _orderSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
      try {
        final results = await Future.wait<dynamic>([
          widget.state.refreshEarnings(range: 'today'),
          widget.state.api.get('/v1/orders', query: {'tab': 'active', 'limit': '20'}),
        ]);
        final ordersRes = results[1];
        if (ordersRes is List) {
          final parsed = ordersRes
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (parsed.isNotEmpty && _orderCrateCount(parsed.first) == 0 && parsed.first['crates'] == null) {
            try {
              final detail = await widget.state.api.get('/v1/orders/${asString(parsed.first['id'])}');
              if (detail is Map) {
                parsed[0] = {
                  ...parsed.first,
                  'crates': detail['crates'],
                  'crateCount': detail['crateCount'] ?? mapList(detail['crates']).length,
                };
              }
            } catch (_) {}
          }
          _orders
            ..clear()
            ..addAll(parsed);
        }
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } finally {
      _loadingInFlight = false;
    }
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
      if (value) {
        final ok = await _ensureLocationReady();
        if (!ok) return;
      }
      await widget.state.toggleOnline(value);
      if (!mounted) return;
      if (value == false) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZoneScreen(state: widget.state)));
      } else {
        // Coming online must immediately pull any orders already waiting.
        await _load();
      }
    } catch (e) {
      if (mounted) {
        showToast(context,
            e is ApiException ? e.message : AppLocalizations.of(context).errStatus);
      }
    }
  }

  Future<void> _createDemo() async {
    if (_creating) return;
    setState(() => _creating = true);
    final demoOrder = <String, dynamic>{
      'id': 'DEMO-VPN-2025',
      'orderCode': 'VPN-2025',
      'status': 'assigned',
      'distanceKm': 3.2,
      'etaMinutes': 18,
      'payBasePaise': 8500,
      'payDistancePaise': 0,
      'tipPaise': 0,
      'customerName': 'Priya Sharma',
      'customerPhoneMasked': '+91 ••••• 43210',
      'dropAddress': '24, 2nd Avenue, Anna Nagar East, Chennai 600102',
      'dropInstructions': 'Ring the bell twice. Leave with security if not home.',
      'dropLat': 13.0905,
      'dropLng': 80.2152,
      'pickup': <String, dynamic>{
        'name': 'Anna Nagar Hub',
        'address': 'Anna Nagar East, Chennai 600102',
        'lat': 13.0850,
        'lng': 80.2101,
      },
      'crateCount': 2,
      'crates': <Map<String, dynamic>>[
        <String, dynamic>{
          'position': 1,
          'label': 'Crate 1 · Groceries',
          'weightGrams': 1200,
          'scanned': false,
          'trialQr': 'DEMO-CRATE-1',
        },
        <String, dynamic>{
          'position': 2,
          'label': 'Crate 2 · Dairy',
          'weightGrams': 800,
          'scanned': false,
          'trialQr': 'DEMO-CRATE-2',
        },
      ],
      'timeline': <Map<String, dynamic>>[
        <String, dynamic>{
          'status': 'assigned',
          'at': DateTime.now().toIso8601String(),
        },
      ],
    };
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderDetailScreen(
            state: widget.state,
            orderId: 'DEMO-VPN-2025',
            demoOrder: demoOrder,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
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
        return statusLabel(status);
    }
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderDetailScreen(state: widget.state, orderId: asString(order['id'])),
    ));
    await _load();
  }

  Widget _stagger(int tier, Widget child) =>
      StaggerFadeSlide(animation: _enterCtrl, tier: tier, step: 0.14, child: child);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final partner = state.partner ?? {};
    final hub = partner['hub'] is Map ? Map<String, dynamic>.from(partner['hub'] as Map) : const <String, dynamic>{};
    final online = state.online;
    final next = _orders.isNotEmpty ? _orders.first : null;
    final queued = _orders.length - 1;
    // Include locally completed demo deliveries in the Home summary.
    // Real backend earnings can be connected here when API loading is enabled.
    final net = state.todayEarningsPaise + state.demoEarningsToday;
    final available = state.availableBalancePaise + state.demoAvailableEarnings;
    final deliveries = state.todayDeliveries + state.demoDeliveriesToday;
    final hubName = asString(hub['name'], l.noHub).replaceAll(RegExp(r' Hub$'), '');
    final radiusKm = asInt(partner['deliveryRadiusKm'], 5);

    return DesignCanvas(
      bottomNav: BottomNav(
        active: 'home',
        onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 0),
      ),
      child: Stack(
        children: [
          const Backdrop(),

          // Top partner header
          Positioned(
            left: 20,
            top: 38,
            width: 372,
            height: 66,
            child: _stagger(
              0,
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: C.green.withValues(alpha: 0.14), width: 1.5),
                      boxShadow: sh(6, 14, .08),
                    ),
                    child: const Logo(s: 42),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _today(l),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 16.8 / 12,
                            color: C.muted,
                          ),
                        ),
                        Text(
                          '${_greeting(l)},\n${firstName(state.name)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 22.5 / 18,
                            color: C.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  BouncyTap(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosScreen(state: state))),
                    child: Container(
                      width: 81,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFD82E2F), C.danger],
                        ),
                        borderRadius: BorderRadius.circular(23),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                        boxShadow: [
                          BoxShadow(
                            color: C.danger.withValues(alpha: 0.28),
                            offset: const Offset(0, 8),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.alertTriangle, size: 15, color: Colors.white),
                          SizedBox(width: 6),
                          Text(
                            'SOS',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BouncyTap(
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotificationsScreen(state: state)));
                      state.refreshUnread();
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.line.withValues(alpha: 0.85)),
                        boxShadow: sh(6, 14, .06),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(LucideIcons.bell, size: 20, color: C.green),
                          if (state.unread > 0)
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

          // Enhanced animated Online / Offline duty bar
          Positioned(
            left: 20,
            top: 118,
            width: 372,
            height: 56,
            child: _stagger(
              1,
              _DutyControlBar(
                online: online,
                statusText: online ? l.online : l.offline,
                zoneText: '$hubName · $radiusKm km',
                changeLabel: l.change,
                pulse: _pulseCtrl,
                onZoneTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZoneScreen(state: state))),
                onToggle: _toggleOnline,
              ),
            ),
          ),

          // Premium Hero Card
          Positioned(
            left: 20,
            top: 186,
            width: 372,
            height: 354,
            child: _stagger(
              2,
              _HeroCard(
                online: online,
                loading: _loading,
                creating: _creating,
                next: next,
                pulse: _pulseCtrl,
                l: l,
                statusBuilder: (s) => _status(l, s),
                onCreateDemo: _createDemo,
                onOpenOrder: next == null ? null : () => _openOrder(next),
              ),
            ),
          ),

          // Secondary Summary Card
          Positioned(
            left: 20,
            top: 552,
            width: 372,
            height: 158,
            child: _stagger(
              3,
              _SummaryCard(
                online: online,
                next: next,
                queued: queued,
                net: net,
                deliveries: deliveries,
                l: l,
                statusText: next != null ? _status(l, asString(next['status'])) : (online ? l.online : l.offline),
                onViewEarnings: () => widget.onOpenTab(2),
              ),
            ),
          ),

          // Today Earned / Available to Withdraw Card
          Positioned(
            left: 20,
            top: 722,
            width: 372,
            height: 72,
            child: _stagger(
              3,
              BouncyTap(
                onTap: _openBankPayout,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFEEF5DB), Color(0xFFE3EFC6)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFD4E5B2)),
                    boxShadow: sh(8, 18, .07),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFD4E5B2)),
                        ),
                        child: const Icon(LucideIcons.banknote, size: 20, color: C.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              l.todayEarned(money(net)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                height: 19 / 14,
                                color: C.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l.availableToWithdraw(money(available)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                height: 15 / 11.5,
                                color: C.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.chevronRight, size: 17, color: C.green),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DutyControlBar extends StatelessWidget {
  const _DutyControlBar({
    required this.online,
    required this.statusText,
    required this.zoneText,
    required this.changeLabel,
    required this.pulse,
    required this.onZoneTap,
    required this.onToggle,
  });

  final bool online;
  final String statusText;
  final String zoneText;
  final String changeLabel;
  final Animation<double> pulse;
  final VoidCallback onZoneTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: online
              ? const [Colors.white, Color(0xFFF0F8F2)]
              : const [Colors.white, Color(0xFFFAFBF8)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: online ? C.accent.withValues(alpha: 0.36) : C.line,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (online ? C.accent : C.green).withValues(alpha: online ? 0.14 : 0.06),
            offset: const Offset(0, 8),
            blurRadius: 18,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Animated duty beacon
          SizedBox(
            width: 26,
            height: 26,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (online)
                  AnimatedBuilder(
                    animation: pulse,
                    builder: (_, _) {
                      final t = pulse.value;
                      return Transform.scale(
                        scale: 0.85 + t * 0.75,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: C.accent.withValues(alpha: (1 - t) * 0.28),
                          ),
                        ),
                      );
                    },
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: online ? const Color(0xFFD9F0DF) : C.tint5,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: online ? const Color(0xFF2FB463) : const Color(0xFF9AA69E),
                      shape: BoxShape.circle,
                      boxShadow: online
                          ? [
                              BoxShadow(
                                color: const Color(0xFF2FB463).withValues(alpha: 0.45),
                                blurRadius: 6,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
            child: Text(
              statusText,
              key: ValueKey(online),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 18 / 13.5,
                color: online ? C.green : C.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onZoneTap,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6F0),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: C.line.withValues(alpha: 0.7)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.mapPin, size: 12, color: C.accent),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        zoneText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: C.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      changeLabel,
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: C.green,
                      ),
                    ),
                    const SizedBox(width: 1),
                    const Icon(LucideIcons.chevronRight, size: 12, color: C.green),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _DutyToggle(on: online, onChanged: onToggle),
        ],
      ),
    );
  }
}

class _DutyToggle extends StatefulWidget {
  const _DutyToggle({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  State<_DutyToggle> createState() => _DutyToggleState();
}

class _DutyToggleState extends State<_DutyToggle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.on;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () => widget.onChanged(!on),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: 62,
          height: 34,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: on
                ? const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [C.green, C.accent],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFD7DFD9), Color(0xFFC7D1CA)],
                  ),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: on ? C.lime.withValues(alpha: 0.45) : const Color(0xFFB8C4BB),
              width: 1,
            ),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: C.accent.withValues(alpha: 0.34),
                      offset: const Offset(0, 4),
                      blurRadius: 10,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      offset: const Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Subtle ON/OFF micro indicator dot on opposite side of track
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 7),
                    child: AnimatedOpacity(
                      opacity: on ? 0.9 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      child: Container(
                        width: 4,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDFEE91),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: AnimatedOpacity(
                      opacity: on ? 0.0 : 0.65,
                      duration: const Duration(milliseconds: 180),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: C.muted, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              AnimatedAlign(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        offset: const Offset(0, 2),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, anim) => RotationTransition(
                      turns: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Icon(
                      LucideIcons.power,
                      key: ValueKey(on),
                      size: 13.5,
                      color: on ? C.accent : C.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.online,
    required this.loading,
    required this.creating,
    required this.next,
    required this.pulse,
    required this.l,
    required this.statusBuilder,
    required this.onCreateDemo,
    required this.onOpenOrder,
  });

  final bool online;
  final bool loading;
  final bool creating;
  final Map<String, dynamic>? next;
  final Animation<double> pulse;
  final AppLocalizations l;
  final String Function(String) statusBuilder;
  final VoidCallback onCreateDemo;
  final VoidCallback? onOpenOrder;

  @override
  Widget build(BuildContext context) {
    final activeNext = next;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF063A2A), Color(0xFF135837), Color(0xFF1F7945)],
          stops: [0.0, 0.52, 1.0],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1),
        boxShadow: sh(18, 30, .22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            // Ambient radial highlights
            Positioned(
              right: -46,
              top: -46,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      C.lime.withValues(alpha: 0.18),
                      C.lime.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -60,
              bottom: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF2FA160).withValues(alpha: 0.24),
                      const Color(0xFF2FA160).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            // Subtle decorative arcs
            Positioned(
              left: 46,
              top: 76,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.045), width: 1),
                  ),
                ),
              ),
            ),

            if (activeNext != null)
              _buildActiveOrder(activeNext)
            else
              _buildStandby(),
          ],
        ),
      ),
    );
  }

  Widget _buildStandby() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        children: [
          _GlassPill(
            label: loading ? l.checkingOrders : l.allCaughtUp,
            dotColor: const Color(0xFFDFEE91),
          ),
          const SizedBox(height: 12),
          Text(
            loading ? l.loadingOrders : l.noOrders,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 28.2 / 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              online ? l.stayOnline : l.goOnline,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 18.5 / 13,
                color: Color(0xFFCFE3D0),
              ),
            ),
          ),
          const Spacer(),
          // Animated radar-medallion emblem
          SizedBox(
            width: 146,
            height: 146,
            child: AnimatedBuilder(
              animation: pulse,
              builder: (_, child) {
                final wave = (math.sin(pulse.value * math.pi * 2) + 1) / 2;
                final ringScale = 0.88 + pulse.value * 0.28;
                final ringAlpha = (1 - pulse.value) * 0.22;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: ringScale,
                      child: Container(
                        width: 128,
                        height: 128,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFDFEE91).withValues(alpha: ringAlpha),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 110 + wave * 6,
                      height: 110 + wave * 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.09),
                          width: 1,
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, -2.5 * wave),
                      child: child,
                    ),
                  ],
                );
              },
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.16),
                      Colors.white.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(
                    color: const Color(0xFFDFEE91).withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      offset: const Offset(0, 10),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Icon(LucideIcons.packagePlus, size: 36, color: Color(0xFFDFEE91)),
              ),
            ),
          ),
          const Spacer(),
          if (!loading)
            BouncyTap(
              onTap: creating ? null : onCreateDemo,
              child: Container(
                width: 300,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFEA57), C.yellow],
                  ),
                  borderRadius: BorderRadius.circular(21),
                  boxShadow: [
                    BoxShadow(
                      color: C.yellow.withValues(alpha: 0.30),
                      offset: const Offset(0, 8),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      creating ? LucideIcons.loader : LucideIcons.sparkles,
                      size: 15,
                      color: C.green,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        creating ? l.creating : l.createDemo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: C.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveOrder(Map<String, dynamic> activeNext) {
    final st = asString(activeNext['status']);
    final isAssigned = st == 'assigned';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        children: [
          _GlassPill(
            label: isAssigned ? l.newOrderPill : 'Next · ${statusBuilder(st).toLowerCase()}',
            dotColor: const Color(0xFFDFEE91),
          ),
          const SizedBox(height: 10),
          Text(
            (st == 'picked_up' || st == 'arrived')
                ? l.orderOnWay(asString(activeNext['orderCode']))
                : l.orderAtHub(asString(activeNext['orderCode'])),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 26 / 20,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          BouncyTap(
            onTap: onOpenOrder,
            child: SizedBox(
              width: 188,
              height: 188,
              child: AnimatedBuilder(
                animation: pulse,
                builder: (_, child) {
                  final wave = (math.sin(pulse.value * math.pi * 2) + 1) / 2;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.scale(
                        scale: 0.96 + wave * 0.04,
                        child: Container(
                          width: 184,
                          height: 184,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFB9C74A).withValues(alpha: 0.55 + wave * 0.35),
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: 166,
                        height: 166,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xE6286034),
                        ),
                      ),
                      Container(
                        width: 148,
                        height: 148,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF41652F),
                        ),
                      ),
                      child!,
                    ],
                  );
                },
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(0, -.24),
                      radius: .9,
                      colors: [Color(0xFFFFF27A), Color(0xFFF8DC36), Color(0xFFEFC81F)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: C.yellow.withValues(alpha: 0.32),
                        offset: const Offset(0, 8),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(LucideIcons.scan, size: 38, color: C.ink),
                      const SizedBox(height: 6),
                      Text(
                        isAssigned ? l.viewOrder : l.continueBtn,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: C.green,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusBuilder(st),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF49622D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: _GlassChip(
                  icon: LucideIcons.mapPin,
                  label: asString(activeNext['hubName']),
                ),
              ),
              const SizedBox(width: 10),
              _GlassChip(
                icon: LucideIcons.package,
                label: l.crates(_orderCrateCount(activeNext)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

int _orderCrateCount(Map<String, dynamic> order) {
  final direct = asInt(order['crateCount'] ?? order['cratesCount']);
  final nested = mapList(order['crates']).length;
  return direct > 0 ? direct : nested;
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.label, required this.dotColor});

  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: dotColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: dotColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: const Color(0xFFDFEE91)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.online,
    required this.next,
    required this.queued,
    required this.net,
    required this.deliveries,
    required this.l,
    required this.statusText,
    required this.onViewEarnings,
  });

  final bool online;
  final Map<String, dynamic>? next;
  final int queued;
  final int net;
  final int deliveries;
  final AppLocalizations l;
  final String statusText;
  final VoidCallback onViewEarnings;

  @override
  Widget build(BuildContext context) {
    final activeNext = next;
    return Container(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: C.line.withValues(alpha: 0.85)),
        boxShadow: sh(10, 24, .06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  activeNext != null ? l.thenDeliverTo : l.yourDaySoFar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 21 / 16,
                    color: C.ink,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Pill(
                  key: ValueKey(statusText),
                  label: statusText,
                  bg: activeNext != null ? C.green : (online ? pillOk.bg : pillWarn.bg),
                  fg: activeNext != null ? const Color(0xFFD6EE75) : (online ? pillOk.fg : pillWarn.fg),
                  dot: activeNext != null ? const Color(0xFFD6EE75) : (online ? pillOk.fg : pillWarn.fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: activeNext != null ? const Color(0xFFFFF3BF) : const Color(0xFFEEF5DB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  activeNext != null ? LucideIcons.mapPin : LucideIcons.wallet,
                  size: 20,
                  color: C.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeNext != null ? asString(activeNext['customerName']) : l.deliveriesToday(deliveries),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 20 / 15,
                        color: C.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activeNext != null ? asString(activeNext['dropAddress']) : l.earningsCreditNote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        height: 16.5 / 12,
                        color: C.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  activeNext != null ? money(asInt(activeNext['earningPaise'])) : money(net),
                  key: ValueKey(activeNext != null ? activeNext['earningPaise'] : net),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 23 / 18,
                    color: C.accent,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(height: 1, color: C.tint5),
          const SizedBox(height: 10),
          if (activeNext != null)
            Text(
              '${asDouble(activeNext['distanceKm'])} km${asInt(activeNext['etaMinutes']) > 0 ? ' · ${asInt(activeNext['etaMinutes'])} min' : ''} · ${l.crates(_orderCrateCount(activeNext))}${queued > 0 ? ' · ${l.moreQueued(queued)}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 17 / 12.5,
                color: C.muted,
              ),
            )
          else
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onViewEarnings,
              child: Row(
                children: [
                  Text(
                    l.viewEarnings,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 18 / 13,
                      color: C.green,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(LucideIcons.arrowRight, size: 14, color: C.green),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
