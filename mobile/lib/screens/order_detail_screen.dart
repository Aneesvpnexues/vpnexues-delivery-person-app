import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'handover_screen.dart';
import 'pickup_qr_screen.dart';
import 'trip_screen.dart';
import 'home_shell.dart';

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
  static const _steps = [
    ('assigned', 'Order assigned', 'Accept to lock it in'),
    ('accepted', 'Accepted', 'Head to the hub'),
    ('picked_up', 'Picked up', 'Scan every crate’s QR at the hub'),
    ('arrived', 'At doorstep', 'Swipe when you arrive'),
    ('delivered', 'Delivered', 'Seller confirms with the handover code'),
  ];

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
        _error = e is ApiException ? e.message : 'Could not load this order';
      });
    }
  }

  static int _stepIndex(String status) {
    if (status == 'at_pickup') return 1;
    final i = _steps.indexWhere((s) => s.$1 == status);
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
        if (mounted) showToast(context, 'Order accepted. Head to the hub.');
      } catch (e) {
        if (mounted) {
          showToast(
            context,
            e is ApiException ? e.message : 'Could not accept the order',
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
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        String selected = 'Too far';
        const reasons = ['Too far', 'Vehicle issue', 'Not available now', 'Other'];
        return StatefulBuilder(builder: (ctx, setM) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Decline this order?', style: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
              const SizedBox(height: 6),
              const Text('Choose a reason. The order will be hidden from your list for this session.', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted, height: 1.4)),
              const SizedBox(height: 12),
              for (final r in reasons)
                RadioListTile<String>(value: r, groupValue: selected, activeColor: C.green, dense: true, contentPadding: EdgeInsets.zero,
                  title: Text(r, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                  onChanged: (v) => setM(() => selected = v ?? selected)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: GestureDetector(onTap: () => Navigator.of(ctx).pop(), child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: C.green, width: 2)), child: const Text('CANCEL', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: C.green))))),
                const SizedBox(width: 12),
                Expanded(child: GestureDetector(onTap: () => Navigator.of(ctx).pop(selected), child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(24)), child: const Text('DECLINE ORDER', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))))),
              ]),
            ])),
          );
        });
      },
    );
    if (reason == null || !mounted) return;
    widget.state.declineOrderForSession(widget.orderId);
    showToast(context, 'Order declined');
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
      if (mounted) showToast(context, 'Could not open Maps');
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
            const BackBar(title: 'Order'),
            DTxt(
              _error ?? 'Order unavailable',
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
              Btn(y: 360, label: 'RETRY', onTap: () { setState(() { _loading = true; _error = null; }); _load(); }),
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
      'assigned' => _busy ? 'ACCEPTING…' : 'ACCEPT ORDER',
      'accepted' || 'at_pickup' => 'SCAN PICKUP QR',
      'picked_up' => 'CONTINUE TRIP',
      'arrived' => 'HAND OVER ORDER',
      _ => 'BACK TO ORDERS',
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
                      label: statusLabel(status),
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
                          const Text('Handover OTP', style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: C.muted)),
                          const SizedBox(width: 10),
                          Text(handoverCode, style: const TextStyle(fontFamily: 'Inter', fontSize: 19, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: 3)),
                        ]),
                      ),
                    Pill(
                      x: 20, y: 190, w: 170,
                      label: '${asDouble(o['distanceKm'])} km · ${asInt(o['etaMinutes']) > 0 ? '${asInt(o['etaMinutes'])} min' : 'ETA n/a'}',
                      bg: Colors.white, fg: const Color(0xFF3A4A40), dot: const Color(0xFF555555),
                    ),
                    Positioned(
                      left: 259, top: 174,
                      child: Btn(w: 133, h: 48, fs: 12, icon: LucideIcons.navigation, label: 'NAVIGATE', onTap: () => _navigate(o, current <= 1)),
                    ),

                    const DTxt('ORDER', x: 20, y: 248, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: .3),
                    DTxt('#${asString(o['orderCode'])}', x: 20, y: 261, s: 28, wt: FontWeight.w700, lh: 38),
                    const DTxt('You earn', x: 292, y: 247, w: 100, s: 12, lh: 16.8, c: C.muted, align: TextAlign.right),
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
                      DTxt(_steps[i].$2, x: 69, y: 340 + i * 48 - 11, s: 14, wt: FontWeight.w700, lh: 19.6, c: (i < current || status == 'delivered' || i == current) ? C.ink : C.muted),
                      DTxt(
                        at(_steps[i].$1) != null ? '${_time(at(_steps[i].$1))}${i == 2 ? ' · ${crates.length} crates' : ''}' : _steps[i].$3,
                        x: 69, y: 340 + i * 48 + 9, w: 300, s: 12, lh: 16.8, c: C.muted, maxLines: 1,
                      ),
                    ],

                    DBox(x: 20, y: 592, w: 372, h: 96, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
                    DBox(x: 37, y: 611, w: 48, h: 48, r: 24, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9CC42C), Color(0xFF247947)]),
                      child: Center(child: Text(initials(asString(o['customerName'], 'Customer')), style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)))),
                    DTxt(asString(o['customerName'], 'Customer'), x: 97, y: 608, w: 220, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1),
                    DTxt(asString(o['dropAddress']), x: 97, y: 628, w: 215, s: 12, lh: 18, c: C.muted, maxLines: 2),
                    RoundBtn(icon: LucideIcons.phone, x: 328, y: 611, onTap: () => showToast(context, 'Calls connect through a masked number (${asString(o['customerPhoneMasked'])}). Coming soon.')),

                    DBox(x: 20, y: 704, w: 372, h: 78, r: 22, bg: const Color(0xFFFFF5D9), border: Border.all(color: const Color(0xFFF0DC8C))),
                    const Positioned(left: 36, top: 719, child: Icon(LucideIcons.messageCircle, size: 16, color: Color(0xFF795109))),
                    Positioned(
                      left: 65, top: 714, width: 310,
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Customer note: ', style: TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: asString(o['dropInstructions']).isEmpty ? 'No special instructions.' : asString(o['dropInstructions'])),
                        ]),
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, color: Color(0xFF795109), height: 20 / 13.5),
                        maxLines: 3, overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    DBox(x: 20, y: 798, w: 372, h: 118, r: 22, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
                    const DTxt('ORDER DETAILS', x: 36, y: 812, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent, ls: .3),
                    DTxt('Crates: ${crates.isNotEmpty ? crates.length : asInt(o['crateCount'])}  •  Total weight: ${(crates.fold<int>(0, (p, c) => p + asInt(c['weightGrams'])) / 1000).toStringAsFixed(1)} kg', x: 36, y: 832, w: 340, s: 13, wt: FontWeight.w600, lh: 18, c: C.ink, maxLines: 2),
                    DTxt('Pay: base ${money(asInt(o['payBasePaise']))}  + distance ${money(asInt(o['payDistancePaise']))}  + tip ${money(asInt(o['tipPaise']))}', x: 36, y: 858, w: 340, s: 12.5, lh: 18, c: C.muted, maxLines: 2),
                    DTxt('Pickup: ${asString((o['pickup'] is Map) ? (o['pickup'] as Map)['name'] : o['hubName'])}', x: 36, y: 884, w: 340, s: 12.5, lh: 18, c: C.muted, maxLines: 1),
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
                          child: const Text('REJECT', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: C.danger))),
                      )),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _busy ? null : () => _primary(o),
                        child: Container(height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(26), boxShadow: sh(10, 18, .18)),
                          child: _busy
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                              : const Text('ACCEPT ORDER', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white))),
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
                                Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                              ]),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => showToast(context, 'Open Help & support from your profile'),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text('Report a problem with this order', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: C.green)),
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