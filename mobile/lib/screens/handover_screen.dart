import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'delivered_screen.dart';

class HandOverScreen extends StatefulWidget {
  const HandOverScreen({
    super.key,
    required this.state,
    required this.orderId,
  });

  final AppState state;
  final String orderId;

  @override
  State<HandOverScreen> createState() => _HandOverScreenState();
}

class _HandOverScreenState extends State<HandOverScreen> {
  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _busy = false;
  String? _codeError;
  int _focus = 0;
  final _controllers = List.generate(4, (_) => TextEditingController());
  final _nodes = List.generate(4, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _nodes.length; i++) {
      final idx = i;
      _nodes[i].addListener(() {
        if (_nodes[idx].hasFocus && mounted) setState(() => _focus = idx);
      });
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final l = AppLocalizations.of(context);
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
      showToast(context, e is ApiException ? e.message : l.errLoadOrder);
    }
  }

  void _set(int i, String v) {
    final digit = v.replaceAll(RegExp(r'\D'), '');
    _controllers[i].text = digit.isEmpty ? '' : digit.substring(digit.length - 1);
    _controllers[i].selection = TextSelection.collapsed(offset: _controllers[i].text.length);
    if (_codeError != null) setState(() => _codeError = null);
    if (digit.isNotEmpty && i < 3) _nodes[i + 1].requestFocus();
    if (digit.isNotEmpty && i == 3) setState(() {});
  }

  Future<void> _confirm() async {
    final l = AppLocalizations.of(context);
    final code = _controllers.map((c) => c.text).join();
    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      setState(() => _codeError = l.errEnterDeliveryCode);
      return;
    }
    setState(() { _busy = true; _codeError = null; });
    try {
      await widget.state.api.post('/v1/orders/${widget.orderId}/deliver', body: {'code': code});
      unawaited(widget.state.refreshAllEarnings());
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => DeliveredScreen(state: widget.state, orderId: widget.orderId),
      ));
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException
          ? ((e.status == 400 || e.status == 409 || e.code.toUpperCase().contains('INVALID'))
              ? l.errWrongDeliveryCode
              : (e.message.isNotEmpty ? e.message : l.errConfirmDelivery))
          : l.errConfirmDelivery;
      setState(() => _codeError = msg);
      for (final c in _controllers) { c.clear(); }
      _nodes[0].requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final o = _order;
    if (_loading && o == null) {
      return const DesignCanvas(child: Center(child: CircularProgressIndicator(color: C.green)));
    }
    final l = AppLocalizations.of(context);
    final who = firstName(asString(o?['customerName'], l.customerFallback));
    final masked = asString(o?['customerPhoneMasked']);

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: l.handoverTitle, onBack: () => Navigator.of(context).maybePop()),
          DBox(
            x: 260,
            y: 48,
            w: 112,
            h: 40,
            r: 20,
            bg: const Color(0xFFE0EFF3),
            border: Border.all(color: const Color(0xFFCFE3EA)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(width: 7, height: 7, child: DecoratedBox(decoration: BoxDecoration(color: Color(0xFF145B73), shape: BoxShape.circle))),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(l.atDoorstep, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF145B73))),
                ),
              ],
            ),
          ),

          DBox(
            x: 20,
            y: 112,
            w: 372,
            h: 101,
            r: 24,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF073E29), Color(0xFF1B7849)],
            ),
            shadow: sh(15, 25, .2),
          ),
          Positioned(
            left: 38,
            top: 135,
            width: 56,
            height: 56,
            child: const Center(child: Icon(LucideIcons.package, size: 24, color: Color(0xFFB6DC45))),
          ),
          DTxt(l.orderCratesLine(asString(o?['code']), l.crates(asInt(o?['crateCount']))),
              x: 108, y: 131, w: 265, s: 12, wt: FontWeight.w700, lh: 16.8, c: const Color(0xFFCFE3D0), maxLines: 1),
          DTxt(l.askDeliveryCode(who),
              x: 108, y: 146, w: 265, s: 18, wt: FontWeight.w700, lh: 23, c: Colors.white, maxLines: 2, overflow: TextOverflow.visible),

          for (var i = 0; i < 4; i++)
            Positioned(
              left: 20 + i * 96.0,
              top: 236,
              width: 83,
              height: 70,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _focus == i ? C.green : C.line,
                    width: _focus == i ? 1.5 : 1,
                  ),
                  boxShadow: _focus == i ? [BoxShadow(color: C.green.withValues(alpha: .08), spreadRadius: 4)] : null,
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: _controllers[i],
                  focusNode: _nodes[i],
                  onTap: () => _nodes[i].requestFocus(),
                  onChanged: (v) => _set(i, v),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(1)],
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 28, fontWeight: FontWeight.w700, color: C.ink),
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),
          DTxt(_codeError ?? l.deliveryCodeHint,
              x: 20, y: 324, w: 372, s: 13.5, wt: FontWeight.w500, lh: 20, c: _codeError != null ? C.danger : C.muted, align: TextAlign.center, maxLines: 2),

          DBox(x: 20, y: 381, w: 372, h: 258, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          DTxt(l.customerNotAnswering, x: 37, y: 396, s: 11, wt: FontWeight.w700, lh: 15.4, c: C.accent),
          for (var i = 0; i < 3; i++)
            Positioned(
              left: 36,
              top: 415 + i * 73,
              width: 340,
              height: 76,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i == 0) {
                    showToast(context, l.maskedCallsSoon(masked));
                  } else {
                    showToast(context, l.openSupportFromProfile);
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    border: i == 0 ? null : const Border(top: BorderSide(color: C.tint5)),
                  ),
                  child: Row(
                    children: [
                      Tile(
                        s: 44,
                        bg: i == 2 ? const Color(0xFFFFF3BF) : const Color(0xFFEEF5DB),
                        icon: [LucideIcons.phone, LucideIcons.camera, LucideIcons.messageCircle][i],
                        isize: 19,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [l.callCustomer(who), l.leaveWithSecurity, l.contactSupport][i],
                              style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: C.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [l.maskedPrivacy, l.photoProofApproval, l.avgReplyTwoMin][i],
                              style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
                    ],
                  ),
                ),
              ),
            ),

          Btn(y: 816, label: _busy ? l.confirming : l.confirmDelivery, disabled: _busy || _controllers.any((c) => c.text.trim().isEmpty), onTap: _busy ? null : _confirm),
        ],
      ),
    );
  }
}
