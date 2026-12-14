import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/labels.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'add_payout_screen.dart';

class BankScreen extends StatefulWidget {
  const BankScreen({super.key, required this.state});

  final AppState state;

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  List<Map<String, dynamic>> _methods = [];
  Map<String, dynamic>? _pan;
  bool _loading = true;
  Map<String, dynamic>? _pick;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        widget.state.api.get('/v1/payout-methods'),
        widget.state.api.get('/v1/documents'),
      ]);
      if (!mounted) return;
      final docs = res[1] is Map ? Map<String, dynamic>.from(res[1] as Map) : const <String, dynamic>{};
      setState(() {
        _methods = mapList(res[0]);
        _pan = mapList(docs['documents']).where((d) => asString(d['type']) == 'pan').toList().firstOrNull;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errLoadPayoutMethods);
    }
  }

  static String methodName(AppLocalizations l, Map<String, dynamic> m) => asString(m['type']) == 'upi'
      ? asString(m['upiVpa'])
      : '${asString(m['bankName'], l.bankWord)} • • ${asString(m['accountLast4'])}';

  Future<void> _makePrimary(Map<String, dynamic> m) async {
    try {
      await widget.state.api.put('/v1/payout-methods/${asString(m['id'])}/primary');
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      setState(() => _pick = null);
      showToast(context, l.primaryNow(methodName(l, m)));
      _load();
    } catch (e) {
      if (mounted) {
        showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errUpdateAccount);
      }
    }
  }

  Future<void> _remove(Map<String, dynamic> m) async {
    try {
      await widget.state.api.delete('/v1/payout-methods/${asString(m['id'])}');
      if (!mounted) return;
      setState(() => _pick = null);
      showToast(context, AppLocalizations.of(context).payoutMethodRemoved);
      _load();
    } catch (e) {
      if (mounted) {
        showToast(context, e is ApiException ? e.message : AppLocalizations.of(context).errRemoveAccount);
      }
    }
  }

  Future<void> _add(String mode) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AddPayoutScreen(state: widget.state, mode: mode),
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final primary = _methods.where((m) => asBool(m['isPrimary'])).toList();
    final main = primary.isNotEmpty ? primary.first : (_methods.isNotEmpty ? _methods.first : null);
    final others = _methods.where((m) => m != main).toList();
    final ordered = main == null ? <Map<String, dynamic>>[] : [main, ...others];
    final pan = _pan;

    // Grow the account list area with its content and pull the schedule card
    // up so the hero card is never followed by a large empty gap.
    final listH = (ordered.length * 85.0).clamp(0.0, 160.0).toDouble();
    final cardsTop = ordered.isEmpty ? 322.0 : 322.0 + listH + (listH >= 160 ? 12.0 : 18.0);

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: l.bankTitle),
          DBox(
            x: 20,
            y: 104,
            w: 372,
            h: 200,
            r: 28,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A4A30), Color(0xFF2F7A3B), Color(0xFF479440)],
            ),
            shadow: sh(18, 28, .2),
          ),
          if (main != null) ...[
            DTxt(
              asString(main['type']) == 'upi' ? l.upiLabel : asString(main['bankName'], l.bankAccount),
              x: 40,
              y: 122,
              w: 240,
              s: 17,
              wt: FontWeight.w700,
              lh: 24,
              c: Colors.white,
              maxLines: 2,
            ),
            Pill(x: 289, y: 124, w: 83, label: l.primaryPill, bg: C.yellow, fg: const Color(0xFF3A3E34), dot: C.green),
            DBox(
              x: 40,
              y: 167,
              w: 40,
              h: 30,
              r: 8,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF3D721), Color(0xFFC4A300)],
              ),
            ),
            DTxt(
              asString(main['type']) == 'upi' ? asString(main['upiVpa']) : '••••  ••••  ${asString(main['accountLast4'])}',
              x: 40,
              y: 206,
              w: 330,
              s: asString(main['type']) == 'upi' ? 18 : 22,
              wt: FontWeight.w700,
              lh: 30,
              c: Colors.white,
              ls: asString(main['type']) == 'upi' ? 0 : 5,
            ),
            DTxt(
              asString(main['type']) == 'upi'
                  ? (asString(main['verification']) == 'verified'
                      ? l.statusVerified.toUpperCase()
                      : l.verificationPending)
                  : '${asString(main['accountHolderName']).toUpperCase()} · ${asString(main['accountType']).toUpperCase()}',
              x: 40,
              y: 258,
              w: 200,
              s: 12,
              wt: FontWeight.w500,
              lh: 16.8,
              c: const Color(0xFFDFEEE0),
              maxLines: 2,
            ),
            DTxt(asString(main['ifsc']), x: 232, y: 258, w: 140, s: 12, wt: FontWeight.w500, lh: 16.8, c: const Color(0xFFDFEEE0), align: TextAlign.right),
          ] else ...[
            DTxt(_loading ? l.loadingShort : l.noPayoutAccount,
                x: 40, y: 128, w: 330, s: 20, wt: FontWeight.w700, lh: 28, c: Colors.white, maxLines: 1, overflow: TextOverflow.ellipsis),
            DTxt(l.addPayoutAccountBlurb,
                x: 40, y: 164, w: 330, s: 13, lh: 19, c: const Color(0xFFDFEEE0), maxLines: 3, overflow: TextOverflow.ellipsis),
            if (!_loading)
              Positioned(
                left: 40,
                top: 232,
                child: Btn(
                  w: 190,
                  h: 44,
                  fs: 12,
                  kind: BtnKind.yellow,
                  icon: LucideIcons.plus,
                  label: l.addAccountBtn,
                  onTap: () => _add('bank'),
                ),
              ),
          ],

          if (ordered.isNotEmpty)
            Positioned(
              left: 20,
              top: 322,
              width: 372,
              height: listH,
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: ordered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final m = ordered[i];
                  final verified = asString(m['verification']) == 'verified';
                  final failed = asString(m['verification']) == 'failed';
                  final typeLabel = asString(m['type']) == 'upi' ? l.upiLabel : l.bankWord;
                  final tags = <String>[
                    typeLabel,
                    l.addedOn(dateOnly(m['createdAt'])),
                    if (asBool(m['isPrimary'])) l.primaryWord else if (asBool(m['isBackup'])) l.backupWord,
                  ];
                  return GestureDetector(
                    onTap: () => setState(() => _pick = m),
                    child: Container(
                      height: 75,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: C.line),
                        boxShadow: sh(8, 20, .04),
                      ),
                      child: Row(
                        children: [
                          Tile(s: 44, icon: asString(m['type']) == 'upi' ? LucideIcons.zap : LucideIcons.landmark, isize: 19),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(methodName(l, m),
                                    style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
                                Text(
                                  tags.join(' · '),
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Pill(
                            label: verified ? l.statusVerified : failed ? l.statusFailed : l.statusPending,
                            bg: verified ? pillOk.bg : failed ? pillBad.bg : pillWarn.bg,
                            fg: verified ? pillOk.fg : failed ? pillBad.fg : pillWarn.fg,
                            dot: verified ? pillOk.fg : failed ? pillBad.fg : pillWarn.fg,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          DBox(x: 20, y: cardsTop, w: 372, h: 216, r: 24, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .04)),
          DTxt(l.payoutSchedule, x: 36, y: cardsTop + 15, w: 220, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(l.everyMondayAuto, x: 36, y: cardsTop + 38, w: 250, s: 12, lh: 16.8, c: C.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(l.withdrawWord, x: 292, y: cardsTop + 28, w: 84, s: 14, wt: FontWeight.w700, lh: 20, c: C.green, align: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis),
          DBox(x: 36, y: cardsTop + 72, w: 339, h: 1, bg: C.tint5),
          DTxt(l.panLinkedTds, x: 36, y: cardsTop + 86, w: 250, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(
            pan == null
                ? l.addPanInDocs
                : l.maskedStatus(
                    asString(pan['numberMasked'], l.panNumber),
                    statusText(l, asString(pan['status'])),
                  ),
            x: 36,
            y: cardsTop + 109,
            w: 250,
            s: 12,
            lh: 16.8,
            c: C.muted,
          ),
          if (pan != null)
            Pill(
              x: 290,
              y: cardsTop + 96,
              w: 85,
              label: asString(pan['status']) == 'verified' ? l.linkedPill : l.statusInReview,
              bg: asString(pan['status']) == 'verified' ? pillOk.bg : pillWarn.bg,
              fg: asString(pan['status']) == 'verified' ? pillOk.fg : pillWarn.fg,
              dot: asString(pan['status']) == 'verified' ? pillOk.fg : pillWarn.fg,
            ),
          DBox(x: 36, y: cardsTop + 143, w: 339, h: 1, bg: C.tint5),
          DTxt(l.payoutHistory, x: 36, y: cardsTop + 157, w: 250, s: 15, wt: FontWeight.w700, lh: 21, maxLines: 1, overflow: TextOverflow.ellipsis),
          DTxt(l.payoutHistorySub, x: 36, y: cardsTop + 180, w: 290, s: 12, lh: 16.8, c: C.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
          Positioned(left: 360, top: cardsTop + 170, child: const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F))),

          // Bottom action buttons: same width, same left alignment,
          // consistent vertical spacing, and enough room below the last button.
          Btn(
            y: cardsTop + 240,
            w: 372,
            h: 56,
            kind: BtnKind.outline,
            icon: LucideIcons.plus,
            label: l.addBankAccountBtn,
            onTap: () => _add('bank'),
          ),
          Btn(
            y: cardsTop + 240 + 68,
            w: 372,
            h: 56,
            kind: BtnKind.outline,
            icon: LucideIcons.zap,
            label: l.addUpiBtn,
            onTap: () => _add('upi'),
          ),

          if (_pick != null)
            Modal(
              onClose: () => setState(() => _pick = null),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(methodName(l, _pick!),
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
                  const SizedBox(height: 6),
                  Text(
                    asBool(_pick!['isPrimary']) ? l.primaryPayoutAccountDesc : l.makePrimaryDesc,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: C.muted, height: 19 / 13),
                  ),
                  const SizedBox(height: 18),
                  if (!asBool(_pick!['isPrimary'])) ...[
                    Btn(w: 324, h: 48, icon: LucideIcons.star, label: l.makePrimaryBtn, onTap: () => _makePrimary(_pick!)),
                    const SizedBox(height: 10),
                  ],
                  Btn(
                    w: 324,
                    h: 48,
                    kind: asBool(_pick!['isPrimary']) ? BtnKind.muted : BtnKind.danger,
                    icon: LucideIcons.trash2,
                    label: asBool(_pick!['isPrimary']) ? l.primaryCantRemove : l.removeBtn,
                    onTap: asBool(_pick!['isPrimary'])
                        ? () => showToast(context, l.chooseAnotherPrimary)
                        : () => _remove(_pick!),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
