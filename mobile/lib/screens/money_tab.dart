import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'transactions_screen.dart';

class MoneyTab extends StatefulWidget {
  const MoneyTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends State<MoneyTab> {
  String _range = 'today';
  bool _loading = true;
  bool _withdraw = false;
  Timer? _poll;

  static const _periods = ['today', 'yesterday', 'week', 'month', 'year'];
  static const _hours = [7, 9, 11, 13, 15, 17, 19];
  static const _hourLabels = ['7a', '9a', '11a', '1p', '3p', '5p', '7p'];

  static String _periodLabel(AppLocalizations l, String key) => switch (key) {
    'yesterday' => l.periodYesterday,
    'week' => l.periodWeekly,
    'month' => l.periodMonthly,
    'year' => l.periodYearly,
    _ => l.periodToday,
  };

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onAppStateChanged);
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void didUpdateWidget(covariant MoneyTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onAppStateChanged);
      widget.state.addListener(_onAppStateChanged);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    widget.state.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await widget.state.refreshEarnings(range: _range);
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic>? get _summary => widget.state.earningsFor(_range);

  String _tag(AppLocalizations l, MaterialLocalizations m) {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return switch (_range) {
      'today' => l.tagToday(m.formatShortMonthDay(now)),
      'yesterday' => l.tagYesterday(m.formatShortMonthDay(yesterday)),
      'week' => l.tagThisWeek,
      'month' => l.tagMonthYear(m.formatMonthYear(now)),
      _ => l.tagYear(now.year),
    }.toUpperCase();
  }

  String _chartTitle(AppLocalizations l) => switch (_range) {
    'today' => l.chartToday,
    'yesterday' => l.chartYesterday,
    'week' => l.chartWeek,
    'month' => l.chartMonth,
    _ => l.chartYear,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = MaterialLocalizations.of(context);
    final d = _summary;
    final base = asInt(d?['basePaise']);
    final dist = asInt(d?['distancePaise']);
    final extras = asInt(d?['extrasPaise']);
    final total = base + dist + extras;
    final widths = [base, dist, extras]
        .map<double>(
          (v) => total == 0 || v == 0
              ? 0
              : (v / total * 326).clamp(6, 326).toDouble(),
        )
        .toList();
    final rawHours = mapList(d?['byHour']);
    final buckets = List<int>.filled(_hours.length, 0);
    for (final x in rawHours) {
      final hr = asInt(x['hour']);
      final paise = asInt(x['paise']);
      if (hr < _hours[1]) {
        buckets[0] += paise;
      } else if (hr >= _hours.last) {
        buckets[buckets.length - 1] += paise;
      } else {
        for (var i = 1; i < _hours.length - 1; i++) {
          if (hr >= _hours[i] && hr < _hours[i] + 2) {
            buckets[i] += paise;
            break;
          }
        }
      }
    }
    final peak = buckets.fold<int>(1, (a, b) => b > a ? b : a);
    final hot = buckets.indexOf(buckets.reduce((a, b) => b > a ? b : a));
    final deliveries = asInt(d?['deliveries']);
    final avg = deliveries == 0 ? 0 : ((base + dist) / deliveries).round();
    final withdrawable = asInt(d?['availableBalancePaise']);

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          DTxt(
            l.earningsTitle,
            x: 20,
            y: 49,
            s: 24,
            wt: FontWeight.w700,
            lh: 33.6,
          ),
          RoundBtn(
            icon: LucideIcons.receipt,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TransactionsScreen(state: widget.state),
              ),
            ),
          ),
          DBox(
            x: 20,
            y: 102,
            w: 372,
            h: 56,
            r: 28,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            left: 24 + _periods.indexOf(_range) * (364 / _periods.length),
            top: 106,
            width: 364 / _periods.length,
            height: 48,
            child: Container(
              decoration: BoxDecoration(
                color: C.green,
                borderRadius: BorderRadius.circular(24),
                boxShadow: sh(6, 10, .12),
              ),
            ),
          ),
          for (var i = 0; i < _periods.length; i++)
            Positioned(
              left: 24 + i * (364 / _periods.length),
              top: 106,
              width: 364 / _periods.length,
              height: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _range = _periods[i]);
                  _load();
                },
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _periodLabel(l, _periods[i]),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _periods[i] == _range ? Colors.white : C.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          DBox(
            x: 20,
            y: 174,
            w: 372,
            h: 202,
            r: 32,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF063A2A), Color(0xFF1F7945)],
            ),
            shadow: sh(18, 28, .2),
          ),
          DTxt(
            _tag(l, m),
            x: 40,
            y: 199,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: const Color(0xFFB6DC45),
          ),
          if (_loading)
            Pill(
              x: 278,
              y: 193,
              w: 94,
              label: l.updating,
              bg: const Color(0xFF39773F),
              fg: const Color(0xFFDFEE91),
            ),
          DTxt(
            money(asInt(d?['netPaise'])),
            x: 40,
            y: 222,
            s: 34,
            wt: FontWeight.w700,
            lh: 46,
            c: Colors.white,
          ),
          DTxt(
            l.deliveriesAfterDeductions(deliveries),
            x: 40,
            y: 273,
            w: 330,
            s: 13,
            wt: FontWeight.w500,
            lh: 18.2,
            c: const Color(0xFFCFE3D0),
          ),
          for (var i = 0; i < 3; i++)
            DBox(
              x: 40 + i * 113.5,
              y: 294,
              w: 105,
              h: 72,
              r: 18,
              bg: const Color(0x1AFFFFFF),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        [
                          deliveries.toString(),
                          money(avg),
                          money(withdrawable),
                        ][i],
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      [
                        l.statDeliveries,
                        l.statAvgDelivery,
                        l.statWithdrawable,
                      ][i],
                      maxLines: 3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDFEEE0),
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          DBox(
            x: 20,
            y: 391,
            w: 372,
            h: 167,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          DTxt(
            _chartTitle(l),
            x: 37,
            y: 408,
            w: 210,
            s: 16,
            wt: FontWeight.w700,
            lh: 22.4,
          ),
          DTxt(
            l.timeRange,
            x: 255,
            y: 410,
            w: 120,
            s: 12,
            wt: FontWeight.w600,
            lh: 17,
            c: C.muted,
            align: TextAlign.right,
          ),
          for (var i = 0; i < buckets.length; i++) ...[
            Positioned(
              left: 37 + i * 49.5,
              top:
                  (518 -
                          (buckets[i] == 0
                              ? 3
                              : (buckets[i] / peak * 82).round().clamp(8, 82)))
                      .toDouble(),
              width: 42,
              height: buckets[i] == 0
                  ? 3
                  : (buckets[i] / peak * 82).round().clamp(8, 82).toDouble(),
              child: Container(
                decoration: BoxDecoration(
                  gradient: buckets[i] > 0 && i == hot
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF9CC42C), Color(0xFF0B5A36)],
                        )
                      : null,
                  color: buckets[i] > 0 && i == hot
                      ? null
                      : const Color(0xFFDDE8CF),
                  borderRadius: BorderRadius.circular(
                    ((buckets[i] == 0
                                    ? 3
                                    : (buckets[i] / peak * 82).round().clamp(
                                        8,
                                        82,
                                      )) >
                                10
                            ? 10
                            : 2)
                        .toDouble(),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 37 + i * 49.5,
              top: 532,
              width: 42,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _hourLabels[i],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: C.muted,
                  ),
                ),
              ),
            ),
          ],

          DBox(
            x: 20,
            y: 572,
            w: 372,
            h: 174,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          DTxt(
            l.everyRupeeExplained,
            x: 37,
            y: 590,
            w: 338,
            s: 16,
            wt: FontWeight.w700,
            lh: 22.4,
          ),
          if (total == 0)
            DBox(
              x: 37,
              y: 619,
              w: 338,
              h: 12,
              r: 6,
              bg: const Color(0xFFE2EADC),
            )
          else ...[
            DBox(x: 37, y: 619, w: widths[0], h: 12, r: 6, bg: C.green),
            DBox(
              x: 37 + widths[0] + 3,
              y: 619,
              w: widths[1],
              h: 12,
              r: 6,
              bg: const Color(0xFF9CC42C),
            ),
            DBox(
              x: 37 + widths[0] + widths[1] + 6,
              y: 619,
              w: widths[2],
              h: 12,
              r: 6,
              bg: const Color(0xFFE0B021),
            ),
          ],
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) DBox(x: 37, y: 639 + i * 26, w: 338, h: 1, bg: C.tint5),
            DBox(
              x: 37,
              y: 647 + i * 26,
              w: 10,
              h: 10,
              r: 3,
              bg: [
                C.green,
                const Color(0xFF9CC42C),
                const Color(0xFFE0B021),
              ][i],
            ),
            DTxt(
              [l.payDelivery, l.payDistance, l.payTips][i],
              x: 59,
              y: 643 + i * 26,
              w: 170,
              s: 13,
              lh: 18.2,
              c: const Color(0xFF333333),
            ),
            DTxt(
              money([base, dist, extras][i]),
              x: 235,
              y: 642 + i * 26,
              w: 140,
              s: 14,
              wt: FontWeight.w700,
              lh: 20,
              c: const Color(0xFF222222),
              align: TextAlign.right,
            ),
          ],

          Positioned(
            left: 20,
            top: 752,
            width: 372,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _withdraw = true),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF5DB),
                  borderRadius: BorderRadius.circular(21),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.nextPayout(
                          d?['nextWeeklyPayoutAt'] == null
                              ? l.weekdayMonday
                              : dateOnly(d!['nextWeeklyPayoutAt']),
                        ),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF3A4A40),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        l.withdrawNow,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF5D8A22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          BottomNav(
            active: 'earnings',
            onTap: (k) => widget.onOpenTab(
              {'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 2,
            ),
          ),

          if (_withdraw)
            Modal(
              onClose: () => setState(() => _withdraw = false),
              child: _PayoutForm(
                state: widget.state,
                balance: withdrawable,
                onDone: () {
                  setState(() => _withdraw = false);
                  showToast(
                    context,
                    AppLocalizations.of(context).instantPayoutRequested,
                  );
                  _load();
                },
                onCancel: () => setState(() => _withdraw = false),
              ),
            ),
        ],
      ),
    );
  }
}

class _PayoutForm extends StatefulWidget {
  const _PayoutForm({
    required this.state,
    required this.balance,
    required this.onDone,
    required this.onCancel,
  });

  final AppState state;
  final int balance;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  State<_PayoutForm> createState() => _PayoutFormState();
}

class _PayoutFormState extends State<_PayoutForm> {
  late final TextEditingController _amount = TextEditingController(
    text: rupeesInput(widget.balance),
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final rupees = int.tryParse(_amount.text.trim());
    if (rupees == null || rupees < 100) {
      setState(() => _error = l.minWithdrawal);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.api.post(
        '/v1/payouts/instant',
        body: {'amountPaise': rupees * 100},
        headers: {
          'Idempotency-Key': DateTime.now().microsecondsSinceEpoch.toString(),
        },
      );
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException ? e.message : l.errStartPayout,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.instantPayout,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: C.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l.payoutBlurb,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: C.muted,
            height: 19 / 13,
          ),
        ),
        const SizedBox(height: 18),
        Field(
          label: l.amountRupees,
          controller: _amount,
          keyboard: TextInputType.number,
          h: 52,
        ),
        const SizedBox(height: 10),
        Text(
          l.availableFeeLine(money(widget.balance)),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            color: C.muted,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: C.danger,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Btn(
          w: 324,
          label: _busy ? l.withdrawing : l.withdrawBtn,
          onTap: _busy ? null : _submit,
        ),
        const SizedBox(height: 8),
        Btn(
          w: 324,
          kind: BtnKind.outline,
          h: 48,
          label: l.cancelBtn,
          onTap: _busy ? null : widget.onCancel,
        ),
      ],
    );
  }
}
