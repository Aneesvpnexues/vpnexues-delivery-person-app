import 'package:flutter/material.dart' hide Text;

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'home_shell.dart';
import '../i18n/tr_text.dart';

class DeliveredScreen extends StatefulWidget {
  const DeliveredScreen({
    super.key,
    required this.state,
    required this.orderId,
    this.demoOrder,
  });

  final AppState state;
  final String orderId;
  final Map<String, dynamic>? demoOrder;

  bool get isDemo => demoOrder != null;

  @override
  State<DeliveredScreen> createState() => _DeliveredScreenState();
}

class _DeliveredScreenState extends State<DeliveredScreen> {
  Map<String, dynamic>? _order;
  Map<String, dynamic>? _today;
  bool _loading = true;
  String? _fb;
  bool _fbBusy = false;

  @override
  void initState() {
    super.initState();
    if (widget.demoOrder != null) {
      _order = Map<String, dynamic>.from(widget.demoOrder!);
      _loading = false;
    }
    _load();
  }

  Future<void> _load() async {
    if (widget.isDemo) {
      final order = Map<String, dynamic>.from(widget.demoOrder!);
      final cached = widget.state.earningsFor('today');
      if (mounted) {
        setState(() {
          _order = order;
          _today = cached == null ? _today : Map<String, dynamic>.from(cached);
          _loading = false;
        });
      }
      // Demo deliveries are local, so refresh shared earnings to merge them
      // into the totals, hourly graph and breakdown.
      await widget.state.refreshAllEarnings(force: true);
      final summary = widget.state.earningsFor('today');
      if (mounted && summary != null) {
        setState(() => _today = Map<String, dynamic>.from(summary));
      }
      return;
    }

    // Refresh earnings in shared state alongside the order detail so Home and
    // Earnings reflect this delivery as soon as the partner returns to them.
    // `force` bypasses any pre-delivery poll that is still in flight.
    final earningsRefresh = widget.state.refreshAllEarnings(force: true);
    try {
      // The order detail remains usable when the summary is unavailable.
      final order = await widget.state.api.get('/v1/orders/${widget.orderId}');
      if (!mounted) return;
      setState(() {
        _order = order is Map ? Map<String, dynamic>.from(order) : null;
        _loading = false;
      });
      try {
        await earningsRefresh;
        final summary = widget.state.earningsFor('today');
        if (mounted && summary != null) {
          setState(() => _today = Map<String, dynamic>.from(summary));
        }
      } catch (_) {
        // Summary is supplementary to the order detail.
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : 'Could not wrap up this order');
    }
  }

  Future<void> _feedback(String key) async {
    if (_fbBusy) return;
    setState(() {
      _fb = key;
      _fbBusy = true;
    });
    try {
      if (widget.isDemo) {
        showToast(context, 'Thanks for the demo feedback');
        return;
      }
      await widget.state.api.post('/v1/orders/${widget.orderId}/feedback', body: {'dropOffEase': key});
      if (mounted) showToast(context, 'Thanks for the feedback');
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : 'Could not save feedback');
    } finally {
      if (mounted) setState(() => _fbBusy = false);
    }
  }

  void _backToOrders() {
    // Return to the Orders tab after completing a delivery.
    widget.state.setHomeTabIndex(1);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeShell(state: widget.state),
      ),
      (route) => false,
    );
  }

  void _done() {
    // Return to the Home tab.
    widget.state.setHomeTabIndex(0);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeShell(state: widget.state),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    if (_loading && o == null) {
      return const DesignCanvas(child: Center(child: CircularProgressIndicator(color: C.green)));
    }

    final deliveredAt = mapList(o?['timeline']).where((e) => asString(e['status']) == 'delivered').toList();
    final pickedAt = mapList(o?['timeline']).where((e) => asString(e['status']) == 'picked_up').toList();
    final rawDeliveredAt = deliveredAt.isNotEmpty
        ? deliveredAt.first['at']
        : (o?['deliveredAt'] ??
            (widget.isDemo ? DateTime.now().toIso8601String() : null));
    final deliveredTime = _time(rawDeliveredAt);
    final dAt = deliveredAt.isEmpty
        ? parseDate(o?['deliveredAt'])
        : parseDate(deliveredAt.first['at']);
    final pAt = pickedAt.isEmpty ? null : parseDate(pickedAt.first['at']);
    final tripMin = (dAt != null && pAt != null)
        ? dAt.difference(pAt).inMinutes.clamp(1, 100000)
        : (widget.isDemo ? 2 : null);
    final basePay = asInt(o?['payBasePaise']);
    final distancePay = asInt(o?['payDistancePaise']);
    final tip = asInt(o?['tipPaise']);
    final earning = basePay + distancePay + tip;
    final today = _today;
    final tipExtra = tip > 0 ? 32.0 : 0.0;

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          DImg('assets/art/delivered.png', x: 96, y: 46, w: 228, h: 190),
          Pill(
            x: 114,
            y: 250,
            w: 184,
            label: deliveredTime.isEmpty
                ? 'Delivered'
                : 'Delivered · $deliveredTime',
            bg: pillOk.bg,
            fg: pillOk.fg,
            dot: pillOk.fg,
          ),
          Positioned(
            left: 10,
            top: 280,
            width: 392,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
              TextSpan(children: [
                TextSpan(text: tr(context, 'Fresh, and ')),
                TextSpan(
                  text: tr(context, 'right on time'),
                  style: TextStyle(
                    foreground: Paint()
                      ..shader = const LinearGradient(
                        colors: [Color(0xFF4F8A25), Color(0xFF8C7E0C)],
                      ).createShader(const Rect.fromLTWH(0, 0, 200, 40)),
                  ),
                ),
                const TextSpan(text: '.'),
              ]),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 29,
                fontWeight: FontWeight.w700,
                height: 40.6 / 29,
                color: C.ink,
              ),
            ),
            ),
          ),
          Positioned(
            left: 20,
            top: 331,
            width: 372,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '#${asString(o?['orderCode'])} handed to ${asString(o?['customerName'])}${tripMin != null ? ' · $tripMin min trip' : ''}',
                maxLines: 1,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w500, height: 20 / 13.5, color: C.muted),
              ),
            ),
          ),
          DBox(x: 20, y: 372, w: 372, h: 187 + tipExtra, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          DBox(
            x: 39,
            y: 371,
            w: 334,
            h: 4,
            r: 2,
            gradient: const LinearGradient(colors: [Color(0xFF247947), Color(0xFF9CC42C), Color(0xFFF8D92F)]),
          ),
          const DTxt('You earned', x: 37, y: 405, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
          DTxt('+${money(earning)}', x: 175, y: 393, w: 200, s: 26, wt: FontWeight.w700, lh: 36, c: C.accent, align: TextAlign.right),
          const DTxt('Base pay', x: 37, y: 448, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
          DTxt(money(basePay), x: 175, y: 447, w: 200, s: 14, wt: FontWeight.w700, lh: 20, c: const Color(0xFF222222), align: TextAlign.right),
          DTxt(
            'Distance pay · ${asDouble(o?['distanceKm'])} km',
            x: 37,
            y: 481,
            w: 260,
            s: 13,
            wt: FontWeight.w500,
            lh: 18.2,
            c: C.muted,
          ),
          DTxt(money(distancePay), x: 175, y: 480, w: 200, s: 14, wt: FontWeight.w700, lh: 20, c: const Color(0xFF222222), align: TextAlign.right),
          if (tip > 0) ...[
            const DTxt('Tip', x: 37, y: 513, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
            DTxt(money(tip), x: 175, y: 512, w: 200, s: 14, wt: FontWeight.w700, lh: 20, c: const Color(0xFF222222), align: TextAlign.right),
          ],
          DBox(x: 37, y: 511 + tipExtra, w: 338, h: 1, bg: C.tint5),
          DTxt('Today so far', x: 37, y: 525 + tipExtra, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted),
          DTxt(
            today == null
                ? '…'
                : '${asInt(today['deliveries'])} ${asInt(today['deliveries']) == 1 ? 'delivery' : 'deliveries'} · ${money(asInt(today['netPaise']))}',
            x: 175,
            y: 524 + tipExtra,
            w: 200,
            s: 14,
            wt: FontWeight.w700,
            lh: 20,
            c: const Color(0xFF222222),
            align: TextAlign.right,
          ),
          DBox(x: 20, y: 578 + tipExtra, w: 372, h: 69, r: 22, bg: const Color(0xFFEEF5DB), border: Border.all(color: const Color(0xFFDFEBC3))),
          DTxt('Available to withdraw', x: 37, y: 594 + tipExtra, s: 14, wt: FontWeight.w700, lh: 20),
          DTxt(money(asInt(today?['availableBalancePaise'])), x: 235, y: 593 + tipExtra, w: 140, s: 14, wt: FontWeight.w700, lh: 20, c: C.accent, align: TextAlign.right),
          DTxt('Weekly payout every Monday, or withdraw instantly.', x: 37, y: 617 + tipExtra, w: 338, s: 12, lh: 17, c: C.muted),
          DTxt('How was the drop-off?', x: 20, y: 663 + tipExtra, s: 13, wt: FontWeight.w700, lh: 18.2),
          Positioned(
            left: 20,
            top: 689 + tipExtra,
            width: 372,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: EdgeInsets.only(right: i < 2 ? 12 : 0),
                      child: GestureDetector(
                        onTap: () => _feedback(['smooth', 'hard_to_find', 'long_wait'][i]),
                        child: IntrinsicWidth(
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _fb == ['smooth', 'hard_to_find', 'long_wait'][i] ? C.green : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: _fb == ['smooth', 'hard_to_find', 'long_wait'][i] ? null : Border.all(color: C.line),
                            ),
                            child: Text(
                              ['Smooth', 'Hard to find', 'Long wait'][i],
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _fb == ['smooth', 'hard_to_find', 'long_wait'][i] ? Colors.white : C.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Btn(y: 781 + tipExtra, label: 'BACK TO ORDERS', onTap: _backToOrders),
          DTxt('Back to home', x: 20, y: 842 + tipExtra, w: 372, s: 14, wt: FontWeight.w600, c: C.green, align: TextAlign.center, onTap: _done),
        ],
      ),
    );
  }

  static String _time(dynamic v) {
    final d = parseDate(v);
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
  }
}

