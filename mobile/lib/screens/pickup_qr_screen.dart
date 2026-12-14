import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'trip_screen.dart';

class PickupQrScreen extends StatefulWidget {
  const PickupQrScreen({
    super.key,
    required this.state,
    required this.orderId,
  });

  final AppState state;
  final String orderId;

  @override
  State<PickupQrScreen> createState() => _PickupQrScreenState();
}

class _PickupQrScreenState extends State<PickupQrScreen> {
  static const _qr = ['###.#.##', '#.##.##.', '###..###', '.......#', '.#....##', '###..#.#', '#.##.#.#', '###.#.##'];

  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _busy = false;
  bool _torch = false;
  String? _manual;
    String? _manualError;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/orders/${widget.orderId}');
      if (!mounted) return;
      setState(() {
        _order = res is Map ? Map<String, dynamic>.from(res) : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errLoadCrates);
    }
  }

  Future<void> _scan(String code) async {
    setState(() { _busy = true; _manualError = null; });
    try {
      final res = await widget.state.api.post('/v1/orders/${widget.orderId}/crates/scan', body: {'qrCode': code.trim()});
      if (!mounted) return;
      final crate = res is Map && res['crate'] is Map ? Map<String, dynamic>.from(res['crate'] as Map) : const <String, dynamic>{};
      HapticFeedback.mediumImpact();
      final l = AppLocalizations.of(context);
      showToast(
        context,
        l.crateVerifiedToast(
          asInt(crate['position']),
          asInt(res is Map ? res['total'] : null),
          asString(crate['label']),
        ),
      );
      setState(() { _manual = null; _manualError = null; });
      _code.clear();
      await _load();
    } catch (e) {
      final l = AppLocalizations.of(context);
      var msg = l.errVerifyCrate;
      if (e is ApiException) {
        msg = e.message.isNotEmpty ? e.message : l.errVerifyCrate;
        if (e.code.isNotEmpty) {
          msg = l.errCodeSuffix(msg, e.code);
        }
      }
      if (mounted) {
        setState(() => _manualError = msg);
        showToast(context, msg);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  void _tapScan() async {
    final crates = mapList(_order?['crates']);
    final next = crates.where((c) => !asBool(c['scanned'])).toList();
    if (next.isEmpty) {
      showToast(context, AppLocalizations.of(context).allCratesScanned);
      return;
    }
    // Verify the next crate immediately on tap: trial orders expose the code
    // as `trialQr`, real orders carry the printed crate code as `qrCode`.
    final trialQr = asString(next.first['trialQr']);
    final qr = trialQr.isNotEmpty ? trialQr : asString(next.first['qrCode']);
    await _scan(qr.isNotEmpty ? qr : 'DEV-AUTO-SCAN');
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    try {
      await widget.state.api.post('/v1/orders/${widget.orderId}/pickup', body: const <String, dynamic>{});
      if (!mounted) return;
      showToast(context, AppLocalizations.of(context).pickupConfirmed);
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => TripScreen(state: widget.state, orderId: widget.orderId),
      ));
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errConfirmPickup);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final o = _order;
    if (_loading && o == null) {
      return const DesignCanvas(background: Color(0xFF142A1F), child: Center(child: CircularProgressIndicator(color: Color(0xFFB6DC45))));
    }
    final crates = mapList(o?['crates']);
    final scanned = crates.where((c) => asBool(c['scanned'])).length;
    final all = crates.isNotEmpty && scanned == crates.length;
    final pickup = o?['pickup'] is Map ? Map<String, dynamic>.from(o!['pickup'] as Map) : const <String, dynamic>{};

    return DesignCanvas(
      // Keep the lower page area warm off-white, like the reference design.
      background: const Color(0xFFF7F8F1),
      outerColor: const Color(0xFF142A1F),
      outerDecoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF142A1F), Color(0xFF142A1F), Color(0xFFF7F8F1), Color(0xFFF7F8F1)],
          stops: [0.0, 0.52, 0.52, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 412,
            height: 470,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.04),
                  radius: .62,
                  colors: [_torch ? const Color(0xFF356F4F) : const Color(0xFF24523A), const Color(0xFF142A1F), const Color(0xFF0F2018)],
                  stops: const [0, .62, 1],
                ),
              ),
            ),
          ),
          DBox(
            x: 20,
            y: 48,
            w: 48,
            h: 48,
            r: 24,
            bg: const Color(0x21FFFFFF),
            onTap: () => Navigator.of(context).maybePop(),
            child: const Icon(LucideIcons.arrowLeft, size: 20, color: Colors.white),
          ),
          DTxt(l.scanPickupQr, x: 70, y: 57, w: 272, s: 20, wt: FontWeight.w700, lh: 28, c: Colors.white, align: TextAlign.center, maxLines: 2),
          DBox(
            x: 344,
            y: 48,
            w: 48,
            h: 48,
            r: 24,
            bg: _torch ? const Color(0x59B6DC45) : const Color(0x21FFFFFF),
            onTap: () => setState(() => _torch = !_torch),
            child: const Icon(LucideIcons.flashlight, size: 20, color: Colors.white),
          ),

          Positioned(
            left: 91,
            top: 115,
            width: 230,
            height: 230,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _busy ? null : _tapScan,
              child: Stack(
                children: [
                  for (final c in const [
                    (0.0, 0.0, Alignment.topLeft),
                    (187.0, 0.0, Alignment.topRight),
                    (0.0, 187.0, Alignment.bottomLeft),
                    (187.0, 187.0, Alignment.bottomRight),
                  ])
                    Positioned(
                      left: c.$1,
                      top: c.$2,
                      width: 43,
                      height: 43,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            top: c.$3 == Alignment.topLeft || c.$3 == Alignment.topRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                            bottom: c.$3 == Alignment.bottomLeft || c.$3 == Alignment.bottomRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                            left: c.$3 == Alignment.topLeft || c.$3 == Alignment.bottomLeft ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                            right: c.$3 == Alignment.topRight || c.$3 == Alignment.bottomRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                          ),
                          borderRadius: BorderRadius.only(
                            topLeft: c.$3 == Alignment.topLeft ? const Radius.circular(22) : Radius.zero,
                            topRight: c.$3 == Alignment.topRight ? const Radius.circular(22) : Radius.zero,
                            bottomLeft: c.$3 == Alignment.bottomLeft ? const Radius.circular(22) : Radius.zero,
                            bottomRight: c.$3 == Alignment.bottomRight ? const Radius.circular(22) : Radius.zero,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          DBox(x: 125, y: 149, w: 162, h: 162, r: 14, bg: const Color(0xFFF4F6F1)),
          for (var r = 0; r < _qr.length; r++)
            for (var i = 0; i < _qr[r].length; i++)
              if (_qr[r][i] == '#')
                DBox(x: 137 + i * 16, y: 161 + r * 16, w: 13, h: 13, r: 3, bg: const Color(0xFF10251A)),
          DBox(x: 111, y: 233, w: 190, h: 3, r: 2, bg: const Color(0xFFB6DC45), shadow: [BoxShadow(color: const Color(0x8CB6DC45), blurRadius: 16, spreadRadius: 5)]),
          if (all)
            DBox(
              x: 170,
              y: 194,
              w: 72,
              h: 72,
              r: 36,
              bg: const Color(0xFF1F7A45),
              border: Border.all(color: const Color(0xFFF4F6F1), width: 4),
              child: const Icon(LucideIcons.check, size: 28, color: Colors.white),
            ),
          DTxt(
            all ? l.allCratesVerified : l.pointAtQr,
            x: 20,
            y: 379,
            w: 372,
            s: 14,
            wt: FontWeight.w600,
            lh: 21,
            c: const Color(0xFFB6DC45),
            align: TextAlign.center,
            maxLines: 2,
          ),

          DBox(x: 20, y: 410, w: 372, h: 296, r: 28, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .06)),
          Pill(
            x: 39,
            y: 426,
            w: all ? 110 : 136,
            label: all ? l.qrVerified : l.scanningCrates,
            bg: all ? pillOk.bg : pillWarn.bg,
            fg: all ? pillOk.fg : pillWarn.fg,
            dot: all ? pillOk.fg : pillWarn.fg,
          ),
          DTxt(
            all ? l.orderMatched(asString(o?['orderCode'])) : '#${asString(o?['orderCode'])}',
            x: 39,
            y: 456,
            w: 250,
            s: 20,
            wt: FontWeight.w700,
            lh: 28,
          ),
          DTxt('$scanned/${crates.length}', x: 300, y: 448, w: 74, s: 22, wt: FontWeight.w700, lh: 30, c: C.accent, align: TextAlign.right),
          DTxt(asString(pickup['name']), x: 39, y: 486, w: 334, s: 12, lh: 16.8, c: C.muted, maxLines: 1),
          Positioned(
            left: 39,
            top: 510,
            width: 334,
            height: 180,
            child: crates.isEmpty
                ? Center(child: Text(l.noCratesFound, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted)))
                : ListView.separated(
                    padding: const EdgeInsets.only(top: 2, bottom: 4),
                    itemCount: crates.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final c = crates[i];
                      final scannedCrate = asBool(c['scanned']);
                      final next = !scannedCrate && crates.take(i).every((x) => asBool(x['scanned']));
                      return Container(
                        height: 62,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: scannedCrate ? const Color(0xFFF4F8EA) : (next ? const Color(0xFFFFFBEA) : const Color(0xFFFBFCF6)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: scannedCrate ? const Color(0xFFDBE7C2) : (next ? const Color(0xFFE9D98A) : const Color(0xFFC9D6C9)), width: scannedCrate ? 1 : 1.5),
                        ),
                        child: Row(children: [
                          Container(width: 34, height: 34, decoration: BoxDecoration(color: scannedCrate ? const Color(0xFFE7F2D7) : const Color(0xFFF0F3EA), borderRadius: BorderRadius.circular(10)),
                            child: Icon(scannedCrate ? LucideIcons.check : LucideIcons.package, size: 17, color: scannedCrate ? C.accent : C.green)),
                          const SizedBox(width: 10),
                          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.crateOf(asInt(c['position']), crates.length), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w700, color: C.ink)),
                            const SizedBox(height: 2),
                            Text(l.crateMeta(asString(c['label']), (asInt(c['weightGrams']) / 1000).toStringAsFixed(1), scannedCrate ? l.crateVerified : (next ? l.crateScanNext : l.crateNotScanned)), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, color: C.muted)),
                          ])),
                          Icon(scannedCrate ? LucideIcons.checkCircle2 : (next ? LucideIcons.scanLine : LucideIcons.circle), size: 18, color: scannedCrate ? C.accent : (next ? C.green : const Color(0xFFB7C4B7))),
                        ]),
                      );
                    },
                  ),
          ),
          DBox(x: 20, y: 714, w: 372, h: 68, r: 22, bg: const Color(0xFFFFF5D9), border: Border.all(color: const Color(0xFFF0DC8C))),
          const Positioned(left: 36, top: 734, child: Icon(LucideIcons.alertTriangle, size: 16, color: Color(0xFF795109))),
          DTxt(
            l.damagedCrateWarning,
            x: 64,
            y: 724,
            w: 314,
            s: 12.5,
            lh: 17,
            c: const Color(0xFF795109),
            maxLines: 2,
          ),

          Btn(
            y: 792,
            label: _busy ? l.pleaseWait : all ? l.confirmPickupStartTrip : l.scanMoreCrates(crates.length - scanned),
            kind: _busy ? BtnKind.muted : BtnKind.primary,
            disabled: _busy,
            onTap: _busy ? null : (all ? _confirm : _tapScan),
          ),
          DTxt(
            l.enterCrateCodeManually,
            x: 20,
            y: 850,
            w: 372,
            s: 14,
            wt: FontWeight.w600,
            c: C.green,
            align: TextAlign.center,
            onTap: () => setState(() => _manual = ''),
          ),

          if (_manual != null)
            Modal(
              onClose: () => setState(() => _manual = null),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.enterCrateCode,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
                  const SizedBox(height: 6),
                  Text(l.typeCodeUnderQr,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: C.muted, height: 19 / 13)),
                  const SizedBox(height: 14),
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      border: Border.all(color: _manualError != null ? C.danger : C.green, width: 1.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.keyboard, size: 18, color: C.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _code,
                            autofocus: true,
                            textCapitalization: TextCapitalization.characters,
                            onChanged: (_) {
                              if (_manualError != null) setState(() => _manualError = null);
                            },
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: C.ink),
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              hintText: AppLocalizations.of(context).scanCodeHint,
                              hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: C.muted),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_manualError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _manualError!,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w500, color: C.danger, height: 16 / 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Btn(
                    w: 324,
                    h: 48,
                    label: _busy ? l.checking : l.verifyCrate,
                    onTap: _busy ? null : () {
                      if (_code.text.trim().isEmpty) {
                        showToast(context, l.enterCrateCodeToast);
                      } else {
                        _scan(_code.text);
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
