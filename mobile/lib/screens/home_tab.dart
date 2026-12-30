import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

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
  bool _loadingInFlight = false;
  bool _showMap = false;
  LatLng? _myLocation;
  double? _myAccuracy;
  LatLng? _hubLocation;
  int? _hubRadiusKm;
  final MapController _mapController = MapController();
  late final AnimationController _mapReveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 360),
  );
  late int _session;
  late int _orderRevision;
  bool _reloadRequested = false;
  Timer? _unreadPoll;
  StreamSubscription<DeliveryOrderRequest>? _orderSub;

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    _orderRevision = widget.state.orderRevision;
    widget.state.addListener(_onAppStateChanged);
    _load();
    // Keep the bell badge, active orders, and today's earnings fresh.
    _unreadPoll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (widget.state.loggedIn) {
        widget.state.refreshUnread();
        _load();
      }
    });
    _orderSub = DeliveryOrderListener.instance.stream.listen((req) async {
      if (!mounted) return;
      final view = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => NewOrderAlertScreen(request: req)),
      );
      if (!mounted || view != true) return;
      // Open the authenticated order detail only for an API order identifier.
      final id = req.orderId.trim();
      if (RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(id)) {
        await _openOrder({'id': id});
      } else {
        await _load();
        if (mounted) showToast(context, 'Check Orders for your assigned order.');
      }
    });
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    final session = widget.state.sessionRevision;
    if (_session != session) {
      _session = session;
      _orderRevision = widget.state.orderRevision;
      _reloadRequested = false;
      setState(() { _orders.clear(); _loading = false; });
      _requestReload();
      return;
    }
    if (_orderRevision != widget.state.orderRevision) {
      _orderRevision = widget.state.orderRevision;
      setState(() {});
      // Refresh the active order from the authoritative backend right away
      // instead of waiting for the periodic poll.
      _requestReload();
      return;
    }
    // Merge latest known statuses (from detail actions / other screens).
    var changed = false;
    for (var i = 0; i < _orders.length; i++) {
      final id = asString(_orders[i]['id']);
      final cached = id.isEmpty ? null : widget.state.cachedOrder(id);
      if (cached != null && asString(cached['status']) != asString(_orders[i]['status'])) {
        _orders[i] = {..._orders[i], ...cached};
        changed = true;
      }
    }
    if (changed || mounted) setState(() {});
  }

  void _requestReload() {
    if (!mounted || !widget.state.loggedIn) return;
    if (_loadingInFlight) {
      _reloadRequested = true;
      return;
    }
    _load();
  }

  @override
  void didUpdateWidget(covariant HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onAppStateChanged);
      widget.state.addListener(_onAppStateChanged);
      _session = widget.state.sessionRevision;
      _orderRevision = widget.state.orderRevision;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    _unreadPoll?.cancel();
    _orderSub?.cancel();
    _mapReveal.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    final session = widget.state.sessionRevision;
    try {
      if (widget.state.loggedIn) {
        try {
          final results = await Future.wait<dynamic>([
            widget.state.refreshEarnings(range: 'today'),
            widget.state.api.get('/v1/orders', query: {'tab': 'active', 'limit': '20'}),
          ]);
          final ordersRes = results[1];
          if (ordersRes is List && mounted && session == widget.state.sessionRevision) {
            final loaded = ordersRes
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
            // Some backends omit crate count in the list response. Fetch detail
            // (which includes crates) so the dashboard shows the real count.
            for (var i = 0; i < loaded.length; i++) {
              final order = loaded[i];
              final hasCount = order['crateCount'] != null || order['cratesCount'] != null;
              final hasCrates = mapList(order['crates']).isNotEmpty;
              if (hasCount || hasCrates) continue;
              final id = asString(order['id']);
              if (id.isEmpty) continue;
              try {
                final detail = await widget.state.api.get('/v1/orders/$id');
                if (detail is Map && mounted && session == widget.state.sessionRevision) {
                  final d = Map<String, dynamic>.from(detail);
                  final crates = mapList(d['crates']);
                  if (crates.isNotEmpty) {
                    loaded[i] = {
                      ...order,
                      'crates': crates,
                      'crateCount': d['crateCount'] ?? crates.length,
                    };
                  } else if (d['crateCount'] != null) {
                    loaded[i] = {...order, 'crateCount': d['crateCount']};
                  }
                }
              } catch (_) {
                // Keep list row as-is; count may remain 0 if backend omits it.
              }
            }
            _orders
              ..clear()
              ..addAll(loaded);
          }
        } catch (_) {
          // Keep last known orders/earnings if offline.
        }
        try {
          final zoneRes = await widget.state.api.get('/v1/me/zone');
          if (zoneRes is Map && mounted && session == widget.state.sessionRevision) {
            final z = Map<String, dynamic>.from(zoneRes);
            final lat = double.tryParse('${z['lat']}');
            final lng = double.tryParse('${z['lng']}');
            final hasHub = z['hubId'] != null || z['hub_id'] != null || asString(z['hubName'], asString(z['hub_name'])).trim().isNotEmpty;
            LatLng? hubPoint;
            if (hasHub && lat != null && lng != null && lat.isFinite && lng.isFinite && lat.abs() <= 90 && lng.abs() <= 180 && !(lat == 0 && lng == 0)) {
              hubPoint = LatLng(lat, lng);
            }
            final radiusKm = asInt(z['deliveryRadiusKm']);
            setState(() {
              _hubLocation = hubPoint ?? _hubLocation;
              if (radiusKm > 0) _hubRadiusKm = radiusKm;
            });
          }
        } catch (_) {
          // Keep last known orders/earnings if offline.
        }
      }
      if (!mounted || session != widget.state.sessionRevision) return;
      setState(() => _loading = false);
    } finally {
      _loadingInFlight = false;
      if (mounted && widget.state.loggedIn) {
        final sessionChanged = session != widget.state.sessionRevision;
        if (_reloadRequested || sessionChanged) {
          _reloadRequested = false;
          _load();
        }
      }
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
      if (!value) {
        final hasActiveAcceptedOrder = _bannerOrders().any((o) {
          final s = asString(o['status']).toLowerCase();
          return s == 'accepted' ||
              s == 'at_pickup' ||
              s == 'picked_up' ||
              s == 'arrived';
        });
        if (hasActiveAcceptedOrder) {
          if (mounted) {
            showToast(context, 'Complete your active order before going offline.');
          }
          return;
        }
      }
      if (value && !widget.state.api.isLocalSession) {
        final ok = await _ensureLocationReady();
        if (!ok) return;
      }
      await widget.state.toggleOnline(value);
      if (!mounted) return;
      if (value == false) {
        _closeRadarMap();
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

  Future<void> _openRadarMap() async {
    if (!widget.state.online || _loading) return;
    setState(() => _showMap = true);
    _mapReveal.forward();
    await _refreshMyLocation();
  }

  void _closeRadarMap() {
    if (!_showMap && _mapReveal.value == 0) return;
    setState(() => _showMap = false);
    _mapReveal.reverse();
  }

  Future<void> _refreshMyLocation() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && mounted) {
        final point = LatLng(last.latitude, last.longitude);
        setState(() {
          _myLocation = point;
          _myAccuracy = last.accuracy;
        });
        _moveMapTo(point);
      }
    } catch (_) {}
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      if (!mounted) return;
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _myLocation = point;
        _myAccuracy = pos.accuracy;
      });
      _moveMapTo(point);
    } catch (_) {
      // Keep last known location if available.
    }
  }

  double _zoomForRadiusKm(int km) {
    if (km <= 2) return 14.5;
    if (km <= 3) return 14.0;
    if (km <= 5) return 13.2;
    if (km <= 8) return 12.5;
    return 12.0;
  }

  LatLng? get _effectiveHubLocation {
    final hubMap = widget.state.partner?['hub'];
    final hubLat = hubMap is Map ? asDouble(hubMap['lat']) : 0.0;
    final hubLng = hubMap is Map ? asDouble(hubMap['lng']) : 0.0;
    if (hubLat != 0 && hubLng != 0) return LatLng(hubLat, hubLng);
    return _hubLocation;
  }

  int get _effectiveRadiusKm =>
      asInt(widget.state.partner?['deliveryRadiusKm'], _hubRadiusKm ?? 5);

  void _moveMapTo(LatLng point) {
    try {
      _mapController.move(point, _zoomForRadiusKm(_effectiveRadiusKm));
    } catch (_) {
      // Map may not be ready yet (first build uses initialCenter).
    }
  }

  Future<void> _openHubInMaps() async {
    final hub = _effectiveHubLocation;
    if (hub == null) {
      if (mounted) showToast(context, 'Hub location is unavailable.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${hub.latitude},${hub.longitude}',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Report launch failures without exposing location data.
    }
    if (mounted) showToast(context, 'Could not open the hub location.');
  }

  Future<bool> _ensureLocationReady() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return false;
      final goSettings = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Enable location'),
          content: const Text('Location is turned off. Turn on location to go online.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Open settings')),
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
      if (mounted) showToast(context, 'Location permission is required to go online.');
      return false;
    }
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return false;
      final openApp = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Location permission needed'),
          content: const Text('Location permission is permanently denied. Allow it in app settings to go online.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Open app settings')),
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
    final id = asString(order['id']);
    Map<String, dynamic>? demo;
    if (widget.state.isLocalDemoOrder(order)) {
      for (final item in widget.state.demoOrders) {
        if (widget.state.isLocalDemoOrder(item) &&
            asString(item['id']) == id) {
          demo = Map<String, dynamic>.from(item);
          break;
        }
      }
      demo ??= Map<String, dynamic>.from(order);
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderDetailScreen(
        state: widget.state,
        orderId: id,
        demoOrder: demo,
      ),
    ));
    _requestReload();
  }

  /// Active orders for the dashboard banner: genuine on-device demo orders
  /// first (they update locally on every action), then server orders. Server
  /// rows are authoritative for any id they own. Orders already on the road
  /// are shown before newly assigned ones.
  List<Map<String, dynamic>> _bannerOrders() {
    final merged = <Map<String, dynamic>>[];
    final seen = <String>{};
    final serverIds = _orders
        .map((o) => asString(o['id']))
        .where((id) => id.isNotEmpty)
        .toSet();
    for (final order in widget.state.demoOrders) {
      if (!widget.state.isLocalDemoOrder(order)) continue;
      final status = asString(order['status']).toLowerCase();
      if (status == 'delivered' || status == 'cancelled') continue;
      final id = asString(order['id']);
      if (id.isNotEmpty && (serverIds.contains(id) || !seen.add(id))) {
        continue;
      }
      merged.add(Map<String, dynamic>.from(order));
    }
    for (final order in _orders) {
      final status = asString(order['status']).toLowerCase();
      if (status == 'delivered' || status == 'cancelled') continue;
      final id = asString(order['id']);
      if (id.isNotEmpty && !seen.add(id)) continue;
      merged.add(Map<String, dynamic>.from(order));
    }
    int rank(Map<String, dynamic> order) {
      switch (asString(order['status']).toLowerCase()) {
        case 'arrived':
          return 5;
        case 'picked_up':
          return 4;
        case 'at_pickup':
          return 3;
        case 'accepted':
          return 2;
        case 'assigned':
          return 1;
        default:
          return 0;
      }
    }

    final indexed = merged.asMap().entries.toList()
      ..sort((a, b) {
        final byRank = rank(b.value).compareTo(rank(a.value));
        return byRank != 0 ? byRank : a.key.compareTo(b.key);
      });
    return indexed.map((entry) => entry.value).toList();
  }

  /// Hub name for the banner, with safe fallbacks for orders whose list row
  /// does not include the hub details.
  String _bannerHubName(Map<String, dynamic> order) {
    final hubName = asString(order['hubName']).trim();
    if (hubName.isNotEmpty) return hubName;
    final pickup = order['pickup'];
    if (pickup is Map) {
      final pickupName = asString(pickup['name']).trim();
      if (pickupName.isNotEmpty) return pickupName;
    }
    final partnerHub = nestedMap(widget.state.partner?['hub']);
    final partnerHubName = asString(partnerHub['name']).trim();
    if (partnerHubName.isNotEmpty) return partnerHubName;
    return 'Pickup hub';
  }

  /// Number of crates for the banner, using the crate list when the summary
  /// count is missing (for example on trial orders or order details).
  int _bannerCrateCount(Map<String, dynamic> order) {
    final crates = mapList(order['crates']).length;
    final raw = order['crateCount'] ?? order['cratesCount'];
    final count = raw == null ? 0 : asInt(raw);
    if (count > 0) return count;
    if (crates > 0) return crates;
    final snapshot = widget.state.serverOrderSnapshot(asString(order['id']));
    return mapList(snapshot?['crates']).length;
  }

  /// Shows scan/pickup progress once crates start getting verified, while
  /// keeping the familiar "N crates" label before scanning begins.
  String _bannerCrateLabel(AppLocalizations l, int total, int scanned) {
    if (total <= 0) return l.crates(0);
    final done = scanned.clamp(0, total);
    if (done <= 0) return l.crates(total);
    return '$done/${l.crates(total)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final partner = state.partner ?? {};
    final hub = nestedMap(partner['hub']);
    final online = state.online;
    final bannerOrders = _bannerOrders();
    final next = bannerOrders.isNotEmpty ? bannerOrders.first : null;
    final queued = bannerOrders.length - 1;
    final hubName = next == null ? '' : _bannerHubName(next);
    final crateCount = next == null ? 0 : _bannerCrateCount(next);
    final scannedCrates = next == null
        ? 0
        : (state.scannedCrateCountFor(next) ?? 0).clamp(0, crateCount);
    final crateLabel = _bannerCrateLabel(l, crateCount, scannedCrates);
    final nextStatus =
        next == null ? '' : asString(next['status']).toLowerCase();
    final net = state.todayEarningsPaise;
    final available = state.availableBalancePaise;
    final deliveries = state.todayDeliveries;
    final searching = online && next == null && !_loading;
    if (!searching && (_showMap || _mapReveal.value != 0.0)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_showMap || _mapReveal.value != 0.0) {
          _mapReveal.stop();
          _mapReveal.value = 0.0;
          setState(() => _showMap = false);
        }
      });
    }

    return DesignCanvas(
      bottomNav: BottomNav(
        active: 'home',
        onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 0),
      ),
      child: Stack(
        children: [
          const Backdrop(),
          Positioned(
            left: 20,
            top: 40,
            width: 372,
            height: 66,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Logo(s: 44),
                const SizedBox(width: 12),
                Expanded(
                  // Shrinks the text to fit when a translation is long or tall.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _today(l),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 16.8 / 12,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : C.muted),
                      ),
                      Text(
                        '${_greeting(l)},\n${firstName(state.name)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 22.5 / 18,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.onSurface
                                : C.ink),
                      ),
                    ],
                  ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosScreen(state: state))),
                  child: Container(
                    width: 81,
                    height: 48,
                    decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(24), boxShadow: sh(10, 20, .2)),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.alertTriangle, size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        Text('SOS',
                            style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotificationsScreen(state: state)));
                    state.refreshUnread();
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.surface
                          : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: sh(4, 12, .05),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 14,
                          top: 14,
                          child: Icon(
                            LucideIcons.bell,
                            size: 20,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Theme.of(context).colorScheme.primary
                                : C.green,
                          ),
                        ),
                        if (state.unread > 0)
                          const Positioned(
                            left: 29,
                            top: 21,
                            child: SizedBox(
                              width: 5,
                              height: 5,
                              child: DecoratedBox(decoration: BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // online bar
          const DBox(x: 20, y: 121, w: 372, h: 50, r: 25, bg: Colors.white),
          Positioned(
            left: 20,
            top: 121,
            width: 372,
            height: 50,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(width: 11),
                Container(
                  width: 23,
                  height: 23,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: online ? const Color(0xFFD9F0DF) : const Color(0xFFE6E9E4),
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: online ? const Color(0xFF2FB463) : const Color(0xFF9AA69E),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  online ? l.online : l.offline,
                  style: const TextStyle(
                      fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, height: 19.6 / 14, color: C.ink),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ZoneScreen(state: state))),
                    // Shrinks long translations instead of cutting them off.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                      children: [
                        Text(
                            '· ${asString(hub['name'], l.noHub).replaceAll(RegExp(r' Hub$'), '')} · ${asInt(partner['deliveryRadiusKm'], 5)} km',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w500, height: 19.6 / 12, color: C.muted),
                        ),
                        Text(
                          ' · ${l.change}',
                          maxLines: 1,
                          style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w500, height: 19.6 / 12, color: C.muted),
                        ),
                      ],
                    ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ToggleSwitch(on: online, onChanged: _toggleOnline),
                const SizedBox(width: 10),
              ],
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
              label: nextStatus == 'assigned'
                  ? l.newOrderPill
                  : 'Next · ${_status(l, nextStatus).toLowerCase()}',
              bg: const Color(0xFF356D35),
              fg: const Color(0xFFDFEE91),
            ),
            DTxt(
              (nextStatus == 'picked_up' || nextStatus == 'arrived')
                  ? l.orderOnWay(asString(next['orderCode']))
                  : l.orderAtHub(asString(next['orderCode'])),
              x: 33,
              y: 246,
              w: 346,
              s: 20,
              wt: FontWeight.w700,
              lh: 26,
              c: Colors.white,
              align: TextAlign.center,
              maxLines: 1,
            ),
            const DBox(x: 110, y: 292, w: 184, h: 184, r: 92, border: null),
            Positioned(
              left: 110,
              top: 292,
              width: 184,
              height: 184,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFB9C74A), style: BorderStyle.solid),
                ),
              ),
            ),
            DBox(x: 119, y: 301, w: 166, h: 166, r: 83, bg: const Color(0xE6286034)),
            DBox(x: 128, y: 310, w: 148, h: 148, r: 74, bg: const Color(0xFF41652F)),
            DBox(
              x: 136,
              y: 318,
              w: 132,
              h: 132,
              r: 66,
              gradient: const RadialGradient(
                center: Alignment(0, -.24),
                radius: .9,
                colors: [Color(0xFFFFF27A), Color(0xFFF8DC36), Color(0xFFEFC81F)],
              ),
              onTap: () => _openOrder(next),
              child: Stack(
                children: [
                  const Positioned(left: 45, top: 23, child: Icon(LucideIcons.scan, size: 42, color: C.ink)),
                  Positioned(
                    left: 0,
                    top: 66,
                    width: 132,
                    child: Text(
                      nextStatus == 'assigned' ? l.viewOrder : l.continueBtn,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: C.green),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 94,
                    width: 132,
                    child: Text(
                      _status(l, nextStatus),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF49622D)),
                    ),
                  ),
                ],
              ),
            ),
            Pill(x: 44, y: 500.5, w: 175, label: hubName, bg: const Color(0xFF34825A), fg: Colors.white),
            Pill(
              x: 235.75,
              y: 500.5,
              w: 132,
              label: crateLabel,
              bg: const Color(0xFF34825A),
              fg: Colors.white,
            ),
          ] else if (online && !_loading) ...[
            Positioned(
              left: 20,
              top: 188,
              width: 372,
              height: 352,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: AnimatedBuilder(
                  animation: _mapReveal,
                  builder: (context, _) {
                    final t = Curves.easeInOutCubic.transform(_mapReveal.value);
                    final showMapLayer = _mapReveal.value > 0.001;
                    // Radar animates from its big position to the top-left chip.
                    const big = Rect.fromLTWH(101, 142, 170, 170);
                    const small = Rect.fromLTWH(22, 22, 38, 38);
                    final radarRect = Rect.lerp(big, small, t)!;
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        // Map layer (fades in behind).
                        if (showMapLayer)
                          Positioned.fill(
                            child: Opacity(
                              opacity: t,
                              child: () {
                                final hubPoint = _effectiveHubLocation;
                                final hasHubCoords = hubPoint != null;
                                if (_myLocation == null && !hasHubCoords) {
                                  return Container(
                                    color: const Color(0xFF0D5A3A),
                                    alignment: Alignment.center,
                                    child: const Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircularProgressIndicator(color: Color(0xFFDFEE91)),
                                        SizedBox(height: 12),
                                        Text(
                                          'Getting your location...',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFFD8E8D9),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                final radiusKm = _effectiveRadiusKm;
                                return FlutterMap(
                                      mapController: _mapController,
                                      options: MapOptions(
                                        initialCenter: hubPoint ?? _myLocation!,
                                        initialZoom: _zoomForRadiusKm(radiusKm),
                                        interactionOptions: const InteractionOptions(
                                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                                        ),
                                      ),
                                      children: [
                                        TileLayer(
                                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                          userAgentPackageName: 'com.vpnexues.delivery',
                                        ),
                                        Builder(builder: (context) {
                                          final hub = _effectiveHubLocation;
                                          final accuracy = _myAccuracy;
                                          return CircleLayer(
                                            circles: [
                                              if (hub != null)
                                                CircleMarker(
                                                  point: hub,
                                                  radius: radiusKm * 1000,
                                                  useRadiusInMeter: true,
                                                  color: const Color(0xFF9CC42C).withValues(alpha: 0.18),
                                                  borderColor: C.green,
                                                  borderStrokeWidth: 2.2,
                                                ),
                                              if (_myLocation != null && accuracy != null && accuracy > 0 && accuracy < 500)
                                                CircleMarker(
                                                  point: _myLocation!,
                                                  radius: accuracy.clamp(20, 200),
                                                  useRadiusInMeter: true,
                                                  color: const Color(0xFF2F80ED).withValues(alpha: 0.10),
                                                  borderColor: const Color(0xFF2F80ED).withValues(alpha: 0.35),
                                                  borderStrokeWidth: 1,
                                                ),
                                            ],
                                          );
                                        }),
                                        MarkerLayer(
                                          markers: [
                                            if (hubPoint != null)
                                              Marker(
                                                point: hubPoint,
                                                width: 54,
                                                height: 64,
                                                alignment: Alignment.topCenter,
                                                child: const _HubMarker(),
                                              ),
                                            if (_myLocation != null)
                                              Marker(
                                                point: _myLocation!,
                                                width: 44,
                                                height: 44,
                                                alignment: Alignment.center,
                                                child: const _MyLocationMarker(),
                                              ),
                                          ].whereType<Marker>().toList(),
                                        ),
                                      ],
                                    );
                              }(),
                            ),
                          ),
                        // Scrim behind the small radar chip when map is visible.
                        if (showMapLayer)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            height: 120,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: t,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        const Color(0xFF063A2A).withValues(alpha: 0.88),
                                        const Color(0xFF063A2A).withValues(alpha: 0.0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // Status text (fades out as map opens).
                        Positioned(
                          left: 81,
                          top: 22,
                          width: 210,
                          child: IgnorePointer(
                            ignoring: t > 0.5,
                            child: Opacity(
                              opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF356D35),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Text(
                                  'Searching for orders',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Inter', fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFDFEE91)),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 23,
                          top: 56,
                          width: 326,
                          child: IgnorePointer(
                            ignoring: t > 0.5,
                            child: Opacity(
                              opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _loading ? l.loadingOrders : l.noOrders,
                                  maxLines: 1,
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, height: 28.2 / 22, color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 33,
                          top: 92,
                          width: 306,
                          child: IgnorePointer(
                            ignoring: t > 0.5,
                            child: Opacity(
                              opacity: (1 - t * 1.4).clamp(0.0, 1.0),
                              child: Text(
                                l.stayOnline,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, height: 19 / 13, color: Color(0xFFCFE3D0)),
                              ),
                            ),
                          ),
                        ),
                        // Tap/swipe area for opening map (only when mostly closed).
                        if (t < 0.5)
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: _openRadarMap,
                              onVerticalDragEnd: (d) {
                                if ((d.primaryVelocity ?? 0) < -120) _openRadarMap();
                              },
                              child: const SizedBox.expand(),
                            ),
                          ),
                        // Small radar chip label (fades in).
                        Positioned(
                          left: 14,
                          top: 14,
                          child: IgnorePointer(
                            ignoring: t < 0.5,
                            child: Opacity(
                              opacity: ((t - 0.35) / 0.65).clamp(0.0, 1.0),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _closeRadarMap,
                                onVerticalDragEnd: (d) {
                                  if ((d.primaryVelocity ?? 0) > 120) _closeRadarMap();
                                },
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xCC0A3F2D),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: const Color(0x66DFEE91)),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(width: 38, height: 38),
                                      SizedBox(width: 8),
                                      Text(
                                        'Searching for orders',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFDFEE91),
                                        ),
                                      ),
                                      SizedBox(width: 4),
                                      Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFFDFEE91), size: 20),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Map action buttons (fade in with map).
                        if (showMapLayer)
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: Opacity(
                              opacity: t,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _openHubInMaps,
                                    child: Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? Theme.of(context).colorScheme.surface
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: sh(4, 10, .12),
                                      ),
                                      child: const Icon(LucideIcons.externalLink, size: 20, color: C.green),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _refreshMyLocation,
                                    child: Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? Theme.of(context).colorScheme.surface
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: sh(4, 10, .12),
                                      ),
                                      child: const Icon(LucideIcons.locateFixed, size: 20, color: C.green),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        // The radar itself animates from center-big to chip-small.
                        Positioned(
                          left: radarRect.left,
                          top: radarRect.top,
                          width: radarRect.width,
                          height: radarRect.height,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: t < 0.5 ? _openRadarMap : _closeRadarMap,
                            onVerticalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (t < 0.5 && v < -120) _openRadarMap();
                              if (t >= 0.5 && v > 120) _closeRadarMap();
                            },
                            child: const _RadarSearching(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ] else ...[
            Pill(
              x: 86,
              y: 210,
              w: 240,
              label: _loading ? l.checkingOrders : l.allCaughtUp,
              bg: const Color(0xFF356D35),
              fg: const Color(0xFFDFEE91),
            ),
            // One column, so a two-line title pushes the subtitle down.
            Positioned(
              left: 43,
              top: 244,
              width: 326,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _loading ? l.loadingOrders : l.noOrders,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 28.2 / 22,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    online ? l.stayOnline : l.goOnline,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 19 / 13,
                      color: Color(0xFFCFE3D0),
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              left: 136,
              top: 340,
              width: 140,
              height: 140,
              child: Center(
                child: Icon(LucideIcons.packagePlus, size: 50, color: Color(0xFFDFEE91)),
              ),
            ),
          ],

          // secondary card
          DBox(
            x: 20,
            y: 556,
            w: 372,
            h: 157,
            r: 24,
            bg: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.surface
                : Colors.white,
            border: Theme.of(context).brightness == Brightness.dark
                ? Border.all(color: Theme.of(context).colorScheme.outline)
                : null,
            shadow: Theme.of(context).brightness == Brightness.dark
                ? const []
                : sh(8, 22, .05),
          ),
          if (next != null) ...[
            // Stops before the status pill at x 240.
            Positioned(
              left: 37,
              top: 574,
              width: 196,
              height: 23,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  l.thenDeliverTo,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
            Pill(x: 240, y: 572, w: 135, label: _status(l, nextStatus)),
            const Tile(x: 37, y: 609, bg: Color(0xFFFFF3BF), icon: LucideIcons.mapPin),
            DTxt(asString(next['customerName']), x: 85, y: 608, w: 210, s: 15, wt: FontWeight.w700, lh: 21),
            DTxt(asString(next['dropAddress']), x: 85, y: 629, w: 215, s: 12, lh: 16.8, c: C.muted, maxLines: 1),
            DTxt(
              money(
                asInt(next['earningPaise']) > 0
                    ? asInt(next['earningPaise'])
                    : (asInt(next['payBasePaise']) +
                        asInt(next['payDistancePaise']) +
                        asInt(next['tipPaise'])),
              ),
              x: 300,
              y: 609,
              w: 75,
              s: 17,
              wt: FontWeight.w700,
              lh: 23.8,
              c: C.accent,
              align: TextAlign.right,
            ),
            const DBox(x: 37, y: 658, w: 338, h: 1, bg: C.tint5),
            DTxt(
              '${asDouble(next['distanceKm'])} km${asInt(next['etaMinutes']) > 0 ? ' · ${asInt(next['etaMinutes'])} min' : ''} · $crateLabel${queued > 0 ? ' · ${l.moreQueued(queued)}' : ''}',
              x: 37,
              y: 668,
              w: 338,
              s: 13,
              wt: FontWeight.w500,
              lh: 18.2,
              c: C.muted,
            ),
            // Tap "Then deliver to" card -> Orders page (Active).
            Positioned(
              left: 20,
              top: 556,
              width: 372,
              height: 157,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.state.openOrders(tab: 'active'),
                child: const SizedBox.expand(),
              ),
            ),
          ] else ...[
            Positioned(
              left: 37,
              top: 574,
              width: 190,
              height: 23,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  l.yourDaySoFar,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
            Pill(
              x: 235,
              y: 572,
              w: 140,
              label: online ? l.online : l.offline,
              bg: online ? pillOk.bg : pillWarn.bg,
              fg: online ? pillOk.fg : pillWarn.fg,
              dot: online ? pillOk.fg : pillWarn.fg,
            ),
            const Tile(x: 37, y: 609, icon: LucideIcons.wallet),
            DTxt(l.deliveriesToday(deliveries), x: 85, y: 608, s: 15, wt: FontWeight.w700, lh: 21),
            DTxt(l.earningsCreditNote, x: 85, y: 629, w: 290, s: 11, lh: 13.5, c: C.muted, maxLines: 2),
            DTxt(money(net), x: 260, y: 609, w: 115, s: 17, wt: FontWeight.w700, lh: 23.8, c: C.accent, align: TextAlign.right),
            const DBox(x: 37, y: 658, w: 338, h: 1, bg: C.tint5),
            DTxt(l.viewEarnings, x: 37, y: 668, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.green, onTap: () => widget.onOpenTab(2)),
          ],

          // Entire Today Earned / Available to withdraw card opens Bank payout.
          DBox(
            x: 20,
            y: 724,
            w: 372,
            h: 70,
            r: 22,
            bg: const Color(0xFFEEF5DB),
            onTap: _openBankPayout,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 12, 48, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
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
          ),
          const Positioned(
            left: 350,
            top: 749,
            child: Icon(LucideIcons.chevronRight, size: 20, color: C.green),
          ),
        ],
      ),
    );
  }
}

class _RadarSearching extends StatefulWidget {
  const _RadarSearching();

  @override
  State<_RadarSearching> createState() => _RadarSearchingState();
}

class _RadarSearchingState extends State<_RadarSearching>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
      ..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      _c
        ..stop()
        ..value = 0.25;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return CustomPaint(
          painter: _RadarPainter(progress: _c.value),
          size: Size.infinite,
        );
      },
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final angle = progress * 2 * math.pi;

    // Concentric rings.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 1; i <= 3; i++) {
      final r = radius * (i / 3);
      ringPaint.color = const Color(0xFFB9D96A).withValues(alpha: i == 3 ? 0.34 : 0.16);
      canvas.drawCircle(center, r, ringPaint);
    }

    // Crosshair guides.
    final crossPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFB9D96A).withValues(alpha: 0.10);
    canvas.drawLine(Offset(center.dx - radius, center.dy),
        Offset(center.dx + radius, center.dy), crossPaint);
    canvas.drawLine(Offset(center.dx, center.dy - radius),
        Offset(center.dx, center.dy + radius), crossPaint);

    // Sweep wedge.
    const sweepSpan = math.pi / 2.2;
    final start = angle - sweepSpan;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweepPath = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(rect, start, sweepSpan, false)
      ..close();
    canvas.drawPath(
      sweepPath,
      Paint()
        ..shader = SweepGradient(
          startAngle: start,
          endAngle: angle,
          colors: [
            const Color(0xFFDFEE91).withValues(alpha: 0.0),
            const Color(0xFFDFEE91).withValues(alpha: 0.18),
          ],
        ).createShader(rect)
        ..style = PaintingStyle.fill,
    );

    // Leading edge.
    final end = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawLine(
      center,
      end,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFDFEE91).withValues(alpha: 0.85),
    );

    // Center dot.
    final dotRadius = (radius * 0.10).clamp(3.0, 7.0);
    canvas.drawCircle(
      center,
      dotRadius + 4,
      Paint()..color = const Color(0xFFDFEE91).withValues(alpha: 0.18),
    );
    canvas.drawCircle(center, dotRadius, Paint()..color = const Color(0xFFDFEE91));

    // Soft blips that light up after the sweep passes.
    const blips = <Offset>[
      Offset(0.70, 0.34),
      Offset(0.30, 0.66),
      Offset(0.74, 0.70),
    ];
    for (final b in blips) {
      final pos = Offset(size.width * b.dx, size.height * b.dy);
      final a = math.atan2(pos.dy - center.dy, pos.dx - center.dx);
      var diff = (angle - a) % (2 * math.pi);
      if (diff < 0) diff += 2 * math.pi;
      final intensity = (1.0 - (diff / (2 * math.pi))).clamp(0.0, 1.0);
      final pulse = math.pow(intensity, 4).toDouble();
      if (pulse > 0.04) {
        final blipR = (radius * 0.04).clamp(1.5, 3.0);
        canvas.drawCircle(
          pos,
          blipR + 3.5,
          Paint()..color = const Color(0xFFD9F27A).withValues(alpha: 0.08 * pulse),
        );
        canvas.drawCircle(
          pos,
          blipR,
          Paint()..color = const Color(0xFFDFEE91).withValues(alpha: 0.18 + 0.75 * pulse),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _HubMarker extends StatelessWidget {
  const _HubMarker();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: C.green,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: C.green.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(LucideIcons.store, color: Colors.white, size: 18),
        ),
        Container(
          width: 3,
          height: 10,
          decoration: BoxDecoration(
            color: C.green,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Container(
          width: 10,
          height: 4,
          decoration: BoxDecoration(
            color: C.green.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
  }
}

class _MyLocationMarker extends StatelessWidget {
  const _MyLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF2F80ED).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF2F80ED),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2F80ED).withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
