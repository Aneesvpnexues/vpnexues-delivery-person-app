import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'notifications_screen.dart';
import 'order_detail_screen.dart';
import 'sos_screen.dart';
import 'zone_screen.dart';
import 'home_dashboard_view.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  Map<String, dynamic>? _earnings;
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        widget.state.api.get('/v1/earnings/summary', query: {'range': 'today'}),
        widget.state.api.get(
          '/v1/orders',
          query: {'tab': 'active', 'limit': '4'},
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _earnings = res[0] is Map
            ? Map<String, dynamic>.from(res[0] as Map)
            : null;
        _orders = mapList(res[1]);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _toggleOnline(bool value) async {
    try {
      await widget.state.toggleOnline(value);
      if (value == false && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ZoneScreen(state: widget.state)),
        );
      }
    } catch (e) {
      if (mounted)
        showToast(
          context,
          e is ApiException ? e.message : 'Could not change your status',
        );
    }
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
      if (mounted)
        showToast(
          context,
          e is ApiException ? e.message : 'Could not create a demo order',
        );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _today {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final d = DateTime.now();
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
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
    final state = widget.state;
    final partner = state.partner ?? <String, dynamic>{};
    final hub = partner['hub'] is Map
        ? Map<String, dynamic>.from(partner['hub'] as Map)
        : <String, dynamic>{};
    final next = _orders.isNotEmpty ? _orders.first : null;

    return HomeDashboardView(
      state: state,
      greeting: _greeting,
      today: _today,
      hub: hub,
      order: next,
      queued: _orders.length > 1 ? _orders.length - 1 : 0,
      netPaise: asInt(_earnings?['netPaise']),
      availablePaise: asInt(_earnings?['availableBalancePaise']),
      deliveries: asInt(_earnings?['deliveries']),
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
