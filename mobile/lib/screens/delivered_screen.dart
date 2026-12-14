import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'home_shell.dart';

class DeliveredScreen extends StatefulWidget {
  const DeliveredScreen({
    super.key,
    required this.state,
    required this.orderId,
  });

  final AppState state;
  final String orderId;

  @override
  State<DeliveredScreen> createState() => _DeliveredScreenState();
}

class _DeliveredScreenState extends State<DeliveredScreen> {
  Map<String, dynamic>? _order;
  Map<String, dynamic>? _today;
  bool _loading = true;
  String? _fb;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([
        widget.state.api.get('/v1/orders/${widget.orderId}'),
        widget.state.api.get('/v1/earnings/summary', query: {'range': 'today'}),
      ]);
      if (!mounted) return;
      final todayMap = res[1] is Map ? Map<String, dynamic>.from(res[1] as Map) : null;
      if (todayMap != null) {
        widget.state.setEarningsSummary('today', todayMap);
      }
      unawaited(widget.state.refreshAllEarnings());
      setState(() {
        _order = res[0] is Map ? Map<String, dynamic>.from(res[0] as Map) : null;
        _today = todayMap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errWrapUpOrder);
    }
  }

  Future<void> _feedback(String key) async {
    setState(() => _fb = key);
    try {
      await widget.state.api.post('/v1/orders/${widget.orderId}/feedback', body: {'dropOffEase': key});
      if (mounted) showToast(context, AppLocalizations.of(context).thanksFeedback);
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errSaveFeedback);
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
    final l = AppLocalizations.of(context);
    final o = _order;
    if (_loading && o == null) {
      return const DesignCanvas(child: Center(child: CircularProgressIndicator(color: C.green)));
    }

    final deliveredAt = mapList(o?['timeline']).where((e) => asString(e['status']) == 'delivered').toList();
    final pickedAt = mapList(o?['timeline']).where((e) => asString(e['status']) == 'picked_up').toList();
    final dAt = deliveredAt.isEmpty ? null : parseDate(deliveredAt.first['at']);
    final pAt = pickedAt.isEmpty ? null : parseDate(pickedAt.first['at']);
    final tripMin = (dAt != null && pAt != null)
        ? dAt.difference(pAt).inMinutes.clamp(1, 100000)
        : null;
    final earning = asInt(o?['payBasePaise']) + asInt(o?['payDistancePaise']) + asInt(o?['tipPaise']);
    final today = _today;
    final tip = asInt(o?['tipPaise']);

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          DImg('assets/art/delivered.png', x: 96, y: 46, w: 228, h: 190),
          Pill(
            x: 121,
            y: 250,
            w: 170,
            label: l.deliveredAt(deliveredAt.isEmpty ? '' : _time(context, deliveredAt.first['at'])),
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
                  TextSpan(text: l.freshAnd),
                  TextSpan(
                    text: l.rightOnTime,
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
          DTxt(
            tripMin != null
                ? l.orderHandedToTrip('#${asString(o?['orderCode'])}', asString(o?['customerName']), tripMin)
                : l.orderHandedTo('#${asString(o?['orderCode'])}', asString(o?['customerName'])),
            x: 20,
            y: 331,
            w: 372,
            s: 13.5,
            wt: FontWeight.w500,
            lh: 20,
            c: C.muted,
            align: TextAlign.center,
            maxLines: 2,
          ),
          DBox(x: 20, y: 372, w: 372, h: 187, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          DBox(
            x: 39,
            y: 371,
            w: 334,
            h: 4,
            r: 2,
            gradient: const LinearGradient(colors: [Color(0xFF247947), Color(0xFF9CC42C), Color(0xFFF8D92F)]),
          ),
          DTxt(l.youEarned, x: 37, y: 405, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt('+${money(earning)}', x: 175, y: 393, w: 200, s: 26, wt: FontWeight.w700, lh: 36, c: C.accent, align: TextAlign.right, maxLines: 1),
          DTxt(l.basePay, x: 37, y: 448, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(money(asInt(o?['payBasePaise'])), x: 175, y: 447, w: 200, s: 14, wt: FontWeight.w700, lh: 20, c: const Color(0xFF222222), align: TextAlign.right, maxLines: 1),
          DTxt(
            tip > 0
                ? '${l.distancePayKm(asDouble(o?['distanceKm']).toString())} · ${l.tipAmount(money(tip))}'
                : l.distancePayKm(asDouble(o?['distanceKm']).toString()),
            x: 37,
            y: 481,
            w: 240,
            s: 13,
            wt: FontWeight.w500,
            lh: 18.2,
            c: C.muted,
            maxLines: 2,
          ),
          DTxt(money(asInt(o?['payDistancePaise']) + tip), x: 245, y: 480, w: 130, s: 14, wt: FontWeight.w700, lh: 20, c: const Color(0xFF222222), align: TextAlign.right, maxLines: 1),
          DBox(x: 37, y: 522, w: 338, h: 1, bg: C.tint5),
          DTxt(l.todaySoFar, x: 37, y: 536, s: 13, wt: FontWeight.w500, lh: 18.2, c: C.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(
            today == null
                ? l.ellipsis
                : l.deliveriesAndAmount(asInt(today['deliveries']), money(asInt(today['netPaise']))),
            x: 175,
            y: 535,
            w: 200,
            s: 14,
            wt: FontWeight.w700,
            lh: 20,
            c: const Color(0xFF222222),
            align: TextAlign.right,
          ),
          DBox(x: 20, y: 578, w: 372, h: 69, r: 22, bg: const Color(0xFFEEF5DB), border: Border.all(color: const Color(0xFFDFEBC3))),
          DTxt(l.availableToWithdrawLabel, x: 37, y: 594, w: 190, s: 14, wt: FontWeight.w700, lh: 20, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(money(asInt(today?['availableBalancePaise'])), x: 235, y: 593, w: 140, s: 14, wt: FontWeight.w700, lh: 20, c: C.accent, align: TextAlign.right, maxLines: 1),
          DTxt(l.weeklyOrInstant, x: 37, y: 615, w: 338, s: 11.5, lh: 15, c: C.muted, maxLines: 2, overflow: TextOverflow.ellipsis),
          DTxt(l.howWasDropoff, x: 20, y: 663, s: 13, wt: FontWeight.w700, lh: 18.2, maxLines: 1),
          Positioned(
            left: 20,
            top: 689,
            width: 372,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < 3; i++)
                  GestureDetector(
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
                          [l.feedbackSmooth, l.feedbackHardToFind, l.feedbackLongWait][i],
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
              ],
            ),
          ),
          Btn(y: 781, label: l.backToOrders, onTap: _backToOrders),
          DTxt(l.backToHome, x: 20, y: 842, w: 372, s: 14, wt: FontWeight.w600, c: C.green, align: TextAlign.center, onTap: _done, maxLines: 1),
        ],
      ),
    );
  }

  static String _time(BuildContext context, dynamic v) {
    final d = parseDate(v);
    if (d == null) return '';
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(d),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }
}

