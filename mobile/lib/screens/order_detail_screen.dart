import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'handover_screen.dart';
import 'pickup_qr_screen.dart';
import 'trip_screen.dart';
import 'home_shell.dart';

String _stepTitle(AppLocalizations l, String status) => switch (status) {
      'assigned' => l.statusAssigned,
      'accepted' => l.statusAccepted,
      'picked_up' => l.statusPickedUp,
      'arrived' => l.atDoorstep,
      _ => l.statusDelivered,
    };

String _stepSub(AppLocalizations l, String status) => switch (status) {
      'assigned' => l.stepAssignedSub,
      'accepted' => l.stepAcceptedSub,
      'picked_up' => l.stepPickedSub,
      'arrived' => l.stepArrivedSub,
      _ => l.stepDeliveredSub,
    };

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

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.state,
    required this.orderId,
  });

  final AppState state;
  final String orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  static const _steps = ['assigned', 'accepted', 'picked_up', 'arrived', 'delivered'];

  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = AppLocalizations.of(context);
    try {
      final res = await widget.state.api.get('/v1/orders/${widget.orderId}');
      if (!mounted) return;
      setState(() {
        _order = res is Map ? Map<String, dynamic>.from(res) : null;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiException ? e.message : l.errLoadOrder;
      });
    }
  }

  static int _stepIndex(String status) {
    if (status == 'at_pickup') return 1;
    final i = _steps.indexOf(status);
    return i < 0 ? 0 : i;
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  Future<void> _primary(Map<String, dynamic> o) async {
    final status = asString(o['status']);

    if (status == 'assigned') {
      setState(() => _busy = true);
      try {
        await widget.state.api.post('/v1/orders/${widget.orderId}/accept');
        if (!mounted) return;
        await _load();
        if (mounted) showToast(context, AppLocalizations.of(context).orderAccepted);
      } catch (e) {
        if (mounted) {
          showToast(
            context,
            e is ApiException ? e.message : AppLocalizations.of(context).errAcceptOrder,
          );
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } else if (status == 'accepted' || status == 'at_pickup') {
      await _open(PickupQrScreen(state: widget.state, orderId: widget.orderId));
    } else if (status == 'picked_up') {
      await _open(TripScreen(state: widget.state, orderId: widget.orderId));
    } else if (status == 'arrived') {
      await _open(HandOverScreen(state: widget.state, orderId: widget.orderId));
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _reject() async {
    final l = AppLocalizations.of(context);
    String reasonLabel(String key) => switch (key) {
          'vehicle' => l.declineVehicle,
          'unavailable' => l.declineUnavailable,
          'other' => l.declineOther,
          _ => l.declineTooFar,
        };
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        String selected = 'too_far';
        const reasons = ['too_far', 'vehicle', 'unavailable', 'other'];
        return StatefulBuilder(builder: (ctx, setM) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.declineTitle, style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
              const SizedBox(height: 6),
              Text(l.declineBody, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted, height: 1.4)),
              const SizedBox(height: 12),
              for (final r in reasons)
                RadioListTile<String>(value: r, groupValue: selected, activeColor: C.green, dense: true, contentPadding: EdgeInsets.zero,
                  title: Text(reasonLabel(r), style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                  onChanged: (v) => setM(() => selected = v ?? selected)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: GestureDetector(onTap: () => Navigator.of(ctx).pop(), child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: C.green, width: 2)), child: Text(l.cancelBtn, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: C.green))))),
                const SizedBox(width: 12),
                Expanded(child: GestureDetector(onTap: () => Navigator.of(ctx).pop(selected), child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(24)), child: Text(l.declineOrderBtn, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))))),
              ]),
            ])),
          );
        });
      },
    );
    if (reason == null || !mounted) return;
    widget.state.declineOrderForSession(widget.orderId);
    showToast(context, l.orderDeclined);
    Navigator.of(context).maybePop();
  }

  Future<void> _navigate(Map<String, dynamic> o, bool toPickup) async {
    final lat = toPickup
        ? asDouble((o['pickup'] is Map) ? (o['pickup'] as Map)['lat'] : null)
        : asDouble(o['dropLat']);
    final lng = toPickup
        ? asDouble((o['pickup'] is Map) ? (o['pickup'] as Map)['lng'] : null)
        : asDouble(o['dropLng']);
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=two-wheeler',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) showToast(context, AppLocalizations.of(context).errOpenMaps);
    }
  }

  void _goHome() {
    widget.state.setHomeTabIndex(0);

    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute<void>(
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
      return const DesignCanvas(
        child: Center(child: CircularProgressIndicator(color: C.green)),
      );
    }
    if (o == null) {
      return DesignCanvas(
        child: Stack(
          children: [
            const Backdrop(),
            BackBar(title: l.odTitle),
            DTxt(
              _error ?? l.orderUnavailable,
              x: 20,
              y: 300,
              w: 372,
              s: 15,
              wt: FontWeight.w600,
              c: C.muted,
              align: TextAlign.center,
              maxLines: 3,
            ),
            if (_error != null)
              Btn(y: 360, label: l.retryBtn, onTap: () { setState(() { _loading = true; _error = null; }); _load(); }),
          ],
        ),
      );
    }
    final status = asString(o['status']);
    final current = _stepIndex(status);
    final events = mapList(o['timeline']);
    final crates = mapList(o['crates']);
    final earning = asInt(o['payBasePaise']) + asInt(o['payDistancePaise']) + asInt(o['tipPaise']);
    final delivered = status == 'delivered' || status == 'cancelled';
    final handoverCode = asString(o['handoverCode']);
    final label = switch (status) {
      'assigned' => _busy ? l.odAccepting : l.odAcceptOrder,
      'accepted' || 'at_pickup' => l.odScanPickup,
      'picked_up' => l.odContinueTrip,
      'arrived' => l.odHandOver,
      _ => l.odBackToOrders,
    };

    String? at(String key) {
      for (final e in events) {
        if (asString(e['status']) == key) return asString(e['at']);
      }
      return null;
    }

    final canReject = status == 'assigned';
    final contentH = 980.0;

    return DesignCanvas(
      child: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 120),
              child: SizedBox(
                height: contentH,
                child: Stack(
                  children: [
                    DImg('assets/art/map-details.png', x: 0, y: 0, w: 412, h: 232),
                    Positioned(
                      left: 20,
                      top: 48,
                      width: 48,
                      height: 48,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 3,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _goHome,
                          child: const Center(child: Icon(LucideIcons.arrowLeft, size: 20, color: C.green)),
                        ),
                      ),
                    ),
                    Pill(
                      x: 240,
                      y: 60,
                      w: 152,
                      label: _statusText(l, status),
                      bg: C.green,
                      fg: const Color(0xFFD6EE75),
                    ),
                    if (handoverCode.isNotEmpty)
                      DBox(
                        x: 20, y: 120, w: 228, h: 48, r: 24, bg: Colors.white,
                        border: Border.all(color: C.line), shadow: sh(4, 12, .05),
                        child: Row(children: [
                          const SizedBox(width: 14),
                          const Icon(LucideIcons.lock, size: 16, color: C.green),
                          const SizedBox(width: 8),
                          Text(l.handoverOtp, maxLines: 1, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: C.muted)),
                          const SizedBox(width: 10),
                          Text(handoverCode, style: const TextStyle(fontFamily: 'Inter', fontSize: 19, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: 3)),
                        ]),
                      ),
                    Pill(
                      x: 20, y: 190, w: 170,
                      label: asInt(o['etaMinutes']) > 0
                          ? l.distanceEta(asDouble(o['distanceKm']).toStringAsFixed(1), asInt(o['etaMinutes']))
                          : l.distanceEtaNa(asDouble(o['distanceKm']).toStringAsFixed(1)),
                      bg: Colors.white, fg: const Color(0xFF3A4A40), dot: const Color(0xFF555555),
                    ),
                    Positioned(
                      left: 259, top: 174,
                      child: Btn(w: 133, h: 48, fs: 12, icon: LucideIcons.navigation, label: l.navigateBtn, onTap: () => _navigate(o, current <= 1)),
                    ),

                    DTxt(l.orderUpper, x: 20, y: 248, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: .3),
                    DTxt('#${asString(o['orderCode'])}', x: 20, y: 261, s: 28, wt: FontWeight.w700, lh: 38, maxLines: 1),
                    DTxt(l.youEarn, x: 292, y: 247, w: 100, s: 12, lh: 16.8, c: C.muted, align: TextAlign.right),
                    DTxt(money(earning), x: 292, y: 266, w: 100, s: 24, wt: FontWeight.w700, lh: 32, c: C.accent, align: TextAlign.right),

                    DBox(x: 20, y: 314, w: 372, h: 262, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
                    DBox(x: 46, y: 346, w: 2, h: (current > 0 ? current : 0) * 48, bg: C.accent),
                    DBox(x: 46, y: 346 + current * 48, w: 2, h: (4 - current) * 48 - 10, bg: const Color(0xFFE2EADC)),
                    for (var i = 0; i < _steps.length; i++) ...[
                      if (i == current && status != 'delivered') ...[
                        DBox(x: 36, y: 340 + i * 48 - 11, w: 22, h: 22, r: 11, bg: const Color(0xFFE3ECB5)),
                        DBox(x: 40, y: 340 + i * 48 - 7, w: 14, h: 14, r: 7, bg: Colors.white, border: Border.all(color: C.green, width: 4)),
                      ] else if (i < current || status == 'delivered') ...[
                        DBox(x: 40, y: 340 + i * 48 - 7, w: 14, h: 14, r: 7, bg: const Color(0xFFD9ECD9)),
                        DBox(x: 43, y: 340 + i * 48 - 4, w: 8, h: 8, r: 4, bg: C.accent),
                      ] else
                        DBox(x: 41, y: 340 + i * 48 - 6, w: 12, h: 12, r: 6, bg: Colors.white, border: Border.all(color: const Color(0xFFC9D6C9), width: 2)),
                      DTxt(_stepTitle(l, _steps[i]), x: 69, y: 340 + i * 48 - 11, w: 300, s: 14, wt: FontWeight.w700, lh: 19.6, maxLines: 1, c: (i < current || status == 'delivered' || i == current) ? C.ink : C.muted),
                      DTxt(
                        at(_steps[i]) != null
                            ? (i == 2
                                ? l.stepPickedAt(_time(at(_steps[i])), l.crates(crates.length))
                                : _time(at(_steps[i])))
                            : _stepSub(l, _steps[i]),
                        x: 69, y: 340 + i * 48 + 9, w: 300, s: 12, lh: 16.8, c: C.muted, maxLines: 1,
                      ),
                    ],

                    DBox(x: 20, y: 592, w: 372, h: 96, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
                    DBox(x: 37, y: 611, w: 48, h: 48, r: 24, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9CC42C), Color(0xFF247947)]),
                      child: Center(child: Text(initials(asString(o['customerName'], l.customerFallback)), style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)))),
                    DTxt(asString(o['customerName'], l.customerFallback), x: 97, y: 608, w: 220, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1),
                    DTxt(asString(o['dropAddress']), x: 97, y: 628, w: 215, s: 12, lh: 18, c: C.muted, maxLines: 2),
                    RoundBtn(icon: LucideIcons.phone, x: 328, y: 611, onTap: () => showToast(context, l.maskedCallsSoon(asString(o['customerPhoneMasked'])))),

                    DBox(x: 20, y: 704, w: 372, h: 78, r: 22, bg: const Color(0xFFFFF5D9), border: Border.all(color: const Color(0xFFF0DC8C))),
                    const Positioned(left: 36, top: 719, child: Icon(LucideIcons.messageCircle, size: 16, color: Color(0xFF795109))),
                    Positioned(
                      left: 65, top: 714, width: 310,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: l.customerNotePrefix, style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: asString(o['dropInstructions']).isEmpty ? l.noInstructions : asString(o['dropInstructions'])),
                        ]),
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: Color(0xFF795109), height: 20 / 13.5),
                        maxLines: 3, overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    DBox(x: 20, y: 798, w: 372, h: 118, r: 22, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
                    DTxt(l.orderDetailsUpper, x: 36, y: 812, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: .3),
                    DTxt(
                      l.detailsCratesWeight(
                        crates.isNotEmpty ? crates.length : asInt(o['crateCount']),
                        (crates.fold<int>(0, (p, c) => p + asInt(c['weightGrams'])) / 1000).toStringAsFixed(1),
                      ),
                      x: 36, y: 832, w: 340, s: 13, wt: FontWeight.w600, lh: 18, c: C.ink, maxLines: 2,
                    ),
                    DTxt(
                      l.detailsPay(money(asInt(o['payBasePaise'])), money(asInt(o['payDistancePaise'])), money(asInt(o['tipPaise']))),
                      x: 36, y: 858, w: 340, s: 12.5, lh: 18, c: C.muted, maxLines: 2,
                    ),
                    DTxt(
                      l.detailsPickup(asString((o['pickup'] is Map) ? (o['pickup'] as Map)['name'] : o['hubName'])),
                      x: 36, y: 884, w: 340, s: 12.5, lh: 18, c: C.muted, maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Sticky bottom actions
          Positioned(
            left: 0, right: 0, bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              decoration: const BoxDecoration(
                color: C.bg,
                border: Border(top: BorderSide(color: Color(0x14000000))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canReject) ...[
                    Row(children: [
                      Expanded(child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _busy ? null : _reject,
                        child: Container(height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: C.danger, width: 1.5)),
                          child: Text(l.rejectBtn, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: C.danger))),
                      )),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _busy ? null : () => _primary(o),
                        child: Container(height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(26), boxShadow: sh(10, 18, .18)),
                          child: _busy
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                              : Text(l.odAcceptOrder, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
                      )),
                    ]),
                  ] else ...[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: delivered ? () => Navigator.of(context).maybePop() : (_busy ? null : () => _primary(o)),
                      child: Container(
                        height: 56, alignment: Alignment.center,
                        decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(28), boxShadow: sh(10, 18, .18)),
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                if (status == 'accepted' || status == 'at_pickup') ...[const Icon(LucideIcons.scanLine, size: 16, color: Colors.white), const SizedBox(width: 8)],
                                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                              ]),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => showToast(context, l.openSupportFromProfile),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(l.reportProblem, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: C.green)),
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

  static String _time(String? v) {
    final d = parseDate(v);
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'am' : 'pm'}';
  }
}