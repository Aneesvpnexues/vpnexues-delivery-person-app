import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/labels.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  static const _cats = ['all', 'earnings', 'payouts', 'bonuses', 'deductions'];

  static String _catLabel(AppLocalizations l, String key) => switch (key) {
    'earnings' => l.catEarnings,
    'payouts' => l.catPayouts,
    'bonuses' => l.catBonuses,
    'deductions' => l.catDeductions,
    _ => l.catAll,
  };

  final _q = TextEditingController();
  String _cat = 'all';
  String _search = '';
  List<Map<String, dynamic>> _items = [];
  int _monthNet = 0;
  int _paidOut = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        widget.state.api.get(
          '/v1/transactions',
          query: {
            'filter': _cat,
            'limit': '100',
            if (_search.isNotEmpty) 'search': _search,
          },
        ),
        widget.state.api.get('/v1/earnings/summary', query: {'range': 'month'}),
        widget.state.api.get('/v1/payouts'),
      ]);
      if (!mounted) return;
      final items = res[0] is Map
          ? mapList((res[0] as Map)['items'])
          : mapList(res[0]);
      final month = res[1] is Map
          ? Map<String, dynamic>.from(res[1] as Map)
          : const <String, dynamic>{};
      final payouts = mapList(res[2]);
      final now = DateTime.now();
      final paid = payouts
          .where((p) {
            final d = parseDate(p['requestedAt']);
            return d != null &&
                d.year == now.year &&
                d.month == now.month &&
                asString(p['status']) != 'failed';
          })
          .fold<int>(0, (a, p) => a + asInt(p['amountPaise']));
      setState(() {
        _items = items;
        _monthNet = asInt(month['netPaise']);
        _paidOut = paid;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(
        context,
        e is ApiException
            ? e.message
            : AppLocalizations.of(context).errLoadTransactions,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final monthName = MaterialLocalizations.of(context)
        .formatMonthYear(DateTime.now());
    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: l.transactionsTitle),
          RoundBtn(
            icon: LucideIcons.download,
            x: 344,
            y: 41,
            onTap: () => showToast(context, l.statementSoon),
          ),
          Positioned(
            left: 20,
            top: 116,
            width: 372,
            height: 55,
            child: TextField(
              controller: _q,
              onSubmitted: (v) {
                setState(() => _search = v.trim());
                _load();
              },
              onChanged: (v) {
                if (v.isEmpty && _search.isNotEmpty) {
                  setState(() => _search = '');
                  _load();
                }
              },
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: C.ink,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: l.searchTxnHint,
                hintMaxLines: 1,
                hintStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: C.muted,
                ),
                prefixIcon: const Icon(
                  LucideIcons.search,
                  size: 17,
                  color: C.muted,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 46),
                contentPadding: const EdgeInsets.symmetric(vertical: 18),
                filled: true,
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: C.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: C.green),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 186,
            width: 372,
            height: 40,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in _cats)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _cat = c);
                          _load();
                        },
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12.5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _cat == c ? C.green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: _cat == c
                                ? null
                                : Border.all(color: C.line),
                          ),
                          child: Text(
                            _catLabel(l, c),
                            softWrap: false,
                            overflow: TextOverflow.visible,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _cat == c ? Colors.white : C.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (var i = 0; i < 2; i++)
            DBox(
              x: 20 + i * 191.0,
              y: 239,
              w: 181,
              h: 86,
              r: 22,
              bg: Colors.white,
              border: Border.all(color: C.line),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        l.txnInMonth(monthName),
                        l.txnPaidOutMonth(monthName),
                      ][i],
                      maxLines: 2,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: C.muted,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        [money(_monthNet), money(_paidOut)][i],
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: i == 0 ? C.accent : C.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          DTxt(
            l.txnsSection,
            x: 20,
            y: 337,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          Positioned(
            left: 20,
            top: 364,
            width: 372,
            height: 446,
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: _items.length + (_items.isEmpty ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                if (_items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      _loading
                          ? l.loadingShort
                          : _search.isNotEmpty
                          ? l.noTxnSearch
                          : l.noTxns,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: C.muted,
                        height: 20 / 13,
                      ),
                    ),
                  );
                }
                return _TxnRow(txn: _items[i]);
              },
            ),
          ),
          Positioned(
            left: 20,
            top: 823,
            child: Btn(
              kind: BtnKind.outline,
              icon: LucideIcons.download,
              label: l.downloadStatement,
              fs: 13,
              onTap: () => showToast(context, l.statementSoon),
            ),
          ),
        ],
      ),
    );
  }
}

class _TxnRow extends StatelessWidget {
  const _TxnRow({required this.txn});

  final Map<String, dynamic> txn;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final type = asString(txn['type']);
    final amount = asInt(txn['amountPaise']);
    final neg = amount < 0;
    final (icon, bg, fg) = switch (type) {
      'delivery_base' || 'delivery_distance' => (
        LucideIcons.package,
        const Color(0xFFEEF5DB),
        C.green,
      ),
      'tip' || 'bonus' || 'incentive' => (
        LucideIcons.star,
        const Color(0xFFFFF3BF),
        const Color(0xFF825605),
      ),
      'payout' => (
        LucideIcons.arrowUpRight,
        const Color(0xFFE0EFF3),
        const Color(0xFF145B73),
      ),
      _ => (
        LucideIcons.minus,
        const Color(0xFFFDE0DD),
        const Color(0xFFC92526),
      ),
    };
    final utr = asString(txn['utr']);
    final payoutStatus = asString(txn['payoutStatus']);
    final sub =
        '${dateOnly(txn['createdAt'])} · ${_time(context, txn['createdAt'])}'
        '${utr.isNotEmpty ? ' · ${l.utrLabel} $utr' : ''}'
        '${payoutStatus.isNotEmpty ? ' · ${statusText(l, payoutStatus)}' : ''}';

    return Container(
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tile(s: 44, bg: bg, icon: icon, c: fg, isize: 18),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asString(txn['description'], ledgerText(l, type)),
                  maxLines: 2,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: C.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  maxLines: 2,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: C.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${amount >= 0 ? '+' : '-'}${money(amount.abs())}',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: neg
                  ? (type == 'payout' ? C.ink : const Color(0xFFC92526))
                  : C.accent,
            ),
          ),
        ],
      ),
    );
  }

  String _time(BuildContext context, dynamic v) {
    final d = parseDate(v);
    if (d == null) return '';
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(d),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }
}
