import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/delivery_order_listener.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'home_dashboard_view.dart';
import 'new_order_alert_screen.dart';
import 'notifications_screen.dart';
import 'order_detail_screen.dart';
import 'sos_screen.dart';
import 'zone_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  bool _loadingInFlight = false;
  bool _creating = false;
  Timer? _unreadPoll;
  StreamSubscription<DeliveryOrderRequest>? _orderSub;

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
    widget.state.removeListener(_onAppStateChanged);
    _unreadPoll?.cancel();
    _orderSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    try {
      if (widget.state.loggedIn && !widget.state.api.isLocalSession) {
        try {
          final results = await Future.wait<dynamic>([
            widget.state.refreshEarnings(range: 'today'),
            widget.state.api.get(
              '/v1/orders',
              query: {'tab': 'active', 'limit': '4'},
            ),
          ]);
          final ordersRes = results[1];
          if (ordersRes is List && mounted) {
            setState(() {
              _orders = ordersRes
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            });
          }
        } catch (_) {
          // Keep last known orders/earnings if offline.
        }
      }
    } finally {
      _loadingInFlight = false;
      if (mounted) setState(() => _loading = false);
    }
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
              : l10nOf(context).errStatus,
        );
      }
    }
  }

  Future<bool> _ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return false;
      final goSettings = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Enable location'),
          content: const Text(
            'Location is turned off. Turn on location to go online.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Not now'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Open settings'),
            ),
          ],
        ),
      );
      if (goSettings == true) {
        await Geolocator.openLocationSettings();
      }
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      if (mounted) {
        showToast(context, 'Location permission is required to go online.');
      }
      return false;
    }
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return false;
      final openApp = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Location permission needed'),
          content: const Text(
            'Location permission is permanently denied. Allow it in app settings to go online.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Open app settings'),
            ),
          ],
        ),
      );
      if (openApp == true) {
        await Geolocator.openAppSettings();
      }
      return false;
    }
    return true;
  }

  Future<void> _createDemo() async {
    setState(() => _creating = true);
    try {
      final res = await widget.state.api.post('/v1/demo-order');
      final map = res is Map ? Map<String, dynamic>.from(res) : null;
      if (!mounted || map == null) return;
      showToast(
        context,
        'Demo order ${asString(map['orderCode'])} created · delivery code ${asString(map['demoCode'], '7391')}',
      );
      await _load();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderDetailScreen(
            state: widget.state,
            orderId: asString(map['orderId']),
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not create a demo order',
        );
      }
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
    final l = l10nOf(context);
    final state = widget.state;
    final partner = state.partner ?? <String, dynamic>{};
    final hub = partner['hub'] is Map
        ? Map<String, dynamic>.from(partner['hub'] as Map)
        : <String, dynamic>{};
    final next = _orders.isNotEmpty ? _orders.first : null;

    return HomeDashboardView(
      state: state,
      greeting: _greeting(l),
      today: _today(l),
      hub: hub,
      order: next,
      queued: _orders.length > 1 ? _orders.length - 1 : 0,
      netPaise: state.todayEarningsPaise,
      availablePaise: state.availableBalancePaise,
      deliveries: state.todayDeliveries,
      loading: _loading,
      creating: _creating,
      onToggleOnline: _toggleOnline,
      onChangeArea: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ZoneScreen(state: state)),
      ),
      onOpenSos: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SosScreen(state: state)),
      ),
      onOpenNotifications: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => NotificationsScreen(state: state)),
        );
        await state.refreshUnread();
      },
      onOpenOrder: next == null ? null : () => _openOrder(next),
      onCreateDemo: _loading || _creating ? null : _createDemo,
      onOpenTab: widget.onOpenTab,
    );
  }
}
