import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'transactions_screen.dart';
import '../i18n/tr_text.dart';

class MoneyTab extends StatefulWidget {
  const MoneyTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends State<MoneyTab> with SingleTickerProviderStateMixin {
  String _range = 'today';
  bool _loading = true;
  bool _withdraw = false;
  bool _loadingInFlight = false;
  Timer? _poll;
  late final AnimationController _enterCtrl;

  static const _periods = [
    ('Today', 'today'),
    ('Yesterday', 'yesterday'),
    ('Weekly', 'week'),
    ('Monthly', 'month'),
    ('Yearly', 'year'),
  ];
  static const _hours = [7, 9, 11, 13, 15, 17, 19];
  static const _hourLabels = ['7a', '9a', '11a', '1p', '3p', '5p', '7p'];

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    )..forward();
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
    _enterCtrl.dispose();
    widget.state.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (_loadingInFlight) return;
    _loadingInFlight = true;
    try {
      await widget.state.refreshEarnings(range: _range);
      if (mounted) setState(() => _loading = false);
    } finally {
      _loadingInFlight = false;
    }
  }

  Map<String, dynamic>? get _summary => widget.state.earningsFor(_range);

  String get _tag {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return switch (_range) {
      'today' => 'TODAY · ${_wd(now.weekday)} ${now.day} ${_mon(now.month)}'.toUpperCase(),
      'yesterday' => 'YESTERDAY · ${_wd(yesterday.weekday)} ${yesterday.day} ${_mon(yesterday.month)}'.toUpperCase(),
      'week' => 'THIS WEEK',
      'month' => '${_mon(now.month)} ${now.year}'.toUpperCase(),
      _ => 'YEAR ${now.year}',
    };
  }

  String get _chartTitle => switch (_range) {
        'today' => 'Today by hour',
        'yesterday' => 'Yesterday by hour',
        'week' => 'This week by hour',
        'month' => 'This month by hour',
        _ => 'This year by hour',
      };

  static String _wd(int d) => const ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'][d - 1];
  static String _mon(int m) => const ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'][m - 1];

  @override
  Widget build(BuildContext context) {
    final d = _summary;
    final rawBase = asInt(d?['basePaise'] ?? d?['basePayPaise'] ?? d?['deliveryPayPaise']);
    final dist = asInt(d?['distancePaise'] ?? d?['distancePayPaise']);
    final extras = asInt(d?['extrasPaise'] ?? d?['tipsBonusesPaise'] ?? d?['tipsPaise']);
    final rawNet = asInt(d?['netPaise']);
    final net = rawNet != 0 ? rawNet : (rawBase + dist + extras);
    final base = (rawBase == 0 && dist == 0 && extras == 0 && net > 0) ? net : rawBase;
    final total = base + dist + extras;
    final rawHours = mapList(d?['byHour'] ?? d?['hourly'] ?? d?['hourlyBreakdown']);
    final buckets = List<int>.filled(_hours.length, 0);
    for (final x in rawHours) {
      final hr = asInt(x['hour'] ?? x['hr']);
      final paise = asInt(x['paise'] ?? x['amountPaise'] ?? x['amount']);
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
    final maxBucket = buckets.fold<int>(0, (a, b) => b > a ? b : a);
    final peak = maxBucket == 0 ? 1 : maxBucket;
    final hot = maxBucket == 0 ? -1 : buckets.indexOf(maxBucket);
    final deliveries = asInt(d?['deliveries']);
    final avg = deliveries == 0 ? 0 : (net / deliveries).round();
    final withdrawable = asInt(d?['availableBalancePaise']);
    final periodIndex = _periods.indexWhere((p) => p.$2 == _range);

    return DesignCanvas(
      bottomNav: BottomNav(
        active: 'earnings',
        onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 2),
      ),
      child: Stack(
        children: [
          const Backdrop(),

          // Top header
          Positioned(
            left: 20,
            top: 52,
            width: 372,
            height: 48,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 0,
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Earnings',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            height: 28 / 24,
                            color: C.ink,
                          ),
                        ),
                        Text(
                          'Payout summary & hourly breakdown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: C.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  BouncyTap(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TransactionsScreen(state: widget.state),
                    )),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.line.withValues(alpha: 0.9)),
                        boxShadow: sh(6, 14, .06),
                      ),
                      child: const Icon(LucideIcons.receipt, size: 19, color: C.green),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Animated period switcher
          Positioned(
            left: 20,
            top: 112,
            width: 372,
            height: 50,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(color: C.line),
                  boxShadow: sh(6, 14, .04),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final pillW = constraints.maxWidth / _periods.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          left: periodIndex * pillW,
                          top: 0,
                          width: pillW,
                          height: constraints.maxHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [C.green, C.accent],
                              ),
                              borderRadius: BorderRadius.circular(21),
                              boxShadow: sh(6, 12, .16),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < _periods.length; i++)
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    final next = _periods[i].$2;
                                    if (_range == next) return;
                                    setState(() {
                                      _range = next;
                                      _loading = widget.state.earningsFor(next) == null;
                                    });
                                    _load();
                                  },
                                  child: Center(
                                    child: AnimatedDefaultTextStyle(
                                      duration: const Duration(milliseconds: 180),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: _periods[i].$2 == _range ? Colors.white : C.muted,
                                      ),
                                      child: Text(_periods[i].$1),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          // Redesigned Hero Earnings Card
          Positioned(
            left: 20,
            top: 174,
            width: 372,
            height: 202,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 1,
              child: _EarningsHeroCard(
                tag: _tag,
                loading: _loading,
                netPaise: net,
                deliveries: deliveries,
                avgPaise: avg,
                withdrawablePaise: withdrawable,
              ),
            ),
          ),

          // Animated Today by hour chart
          Positioned(
            left: 20,
            top: 388,
            width: 372,
            height: 164,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 2,
              child: _HourlyChartCard(
                title: _chartTitle,
                buckets: buckets,
                peak: peak,
                hot: hot,
                labels: _hourLabels,
              ),
            ),
          ),

          // Every rupee explained breakdown card
          Positioned(
            left: 20,
            top: 564,
            width: 372,
            height: 168,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 3,
              child: _BreakdownCard(
                base: base,
                dist: dist,
                extras: extras,
                total: total,
              ),
            ),
          ),

          // Weekly payout / instant withdraw CTA bar
          Positioned(
            left: 20,
            top: 744,
            width: 372,
            height: 54,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 3,
              child: BouncyTap(
                onTap: () => setState(() => _withdraw = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xFFEEF5DB), Color(0xFFE3EFC6)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFD4E5B2)),
                    boxShadow: sh(6, 16, .06),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(LucideIcons.calendarClock, size: 17, color: C.green),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Next payout · ${d?['nextWeeklyPayoutAt'] == null ? 'Monday' : dateOnly(d!['nextWeeklyPayoutAt'])}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                          ),
                        ),
                      ),
                      Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: C.green,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Withdraw',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(LucideIcons.arrowUpRight, size: 13, color: C.yellow),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
                  showToast(context, 'Instant payout requested');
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

class _EarningsHeroCard extends StatelessWidget {
  const _EarningsHeroCard({
    required this.tag,
    required this.loading,
    required this.netPaise,
    required this.deliveries,
    required this.avgPaise,
    required this.withdrawablePaise,
  });

  final String tag;
  final bool loading;
  final int netPaise;
  final int deliveries;
  final int avgPaise;
  final int withdrawablePaise;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (LucideIcons.packageCheck, deliveries.toString(), 'Deliveries'),
      (LucideIcons.trendingUp, money(avgPaise), 'Avg. / order'),
      (LucideIcons.wallet, money(withdrawablePaise), 'Withdrawable'),
    ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF063A2A), Color(0xFF135837), Color(0xFF1F7945)],
          stops: [0.0, 0.52, 1.0],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: sh(18, 28, .22),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [C.lime.withValues(alpha: 0.18), C.lime.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -50,
              bottom: -60,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF2FA160).withValues(alpha: 0.22),
                      const Color(0xFF2FA160).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFB6DC45).withValues(alpha: 0.28)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(color: Color(0xFFB6DC45), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tag,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDFEE91),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (loading)
                        const Pill(
                          label: 'Updating…',
                          bg: Color(0xFF39773F),
                          fg: Color(0xFFDFEE91),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      money(netPaise),
                      key: ValueKey('$tag-$netPaise'),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 40 / 34,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$deliveries ${deliveries == 1 ? 'delivery' : 'deliveries'} · after deductions',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFCFE3D0),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        if (i > 0) const SizedBox(width: 9),
                        Expanded(
                          child: Container(
                            height: 66,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(tiles[i].$1, size: 12, color: const Color(0xFFDFEE91)),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        tiles[i].$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tiles[i].$3,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFCFE3D0),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourlyChartCard extends StatelessWidget {
  const _HourlyChartCard({
    required this.title,
    required this.buckets,
    required this.peak,
    required this.hot,
    required this.labels,
  });

  final String title;
  final List<int> buckets;
  final int peak;
  final int hot;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: C.line),
        boxShadow: sh(8, 22, .05),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: C.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6F0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '7 AM – 9 PM',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: C.muted,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          if (buckets.every((b) => b == 0))
            SizedBox(
              height: 108,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Expanded(
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.barChart3, size: 16, color: C.muted),
                          SizedBox(width: 7),
                          Text(
                            'No hourly earnings recorded yet',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: C.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < buckets.length; i++) ...[
                        if (i > 0) const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            children: [
                              Container(
                                height: 5,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE7EDE2),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: C.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 108,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < buckets.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (buckets[i] > 0 && i == hot)
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.only(bottom: 4),
                            decoration: const BoxDecoration(
                              color: C.lime,
                              shape: BoxShape.circle,
                            ),
                          ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutCubic,
                          height: buckets[i] == 0
                              ? 5
                              : (buckets[i] / peak * 72).round().clamp(10, 72).toDouble(),
                          decoration: BoxDecoration(
                            gradient: buckets[i] > 0 && i == hot
                                ? const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [C.lime, C.green],
                                  )
                                : null,
                            color: buckets[i] > 0 && i == hot
                                ? null
                                : (buckets[i] > 0 ? const Color(0xFF96CFA6) : const Color(0xFFE7EDE2)),
                            borderRadius: BorderRadius.circular(buckets[i] == 0 ? 3 : 10),
                            boxShadow: buckets[i] > 0 && i == hot
                                ? [
                                    BoxShadow(
                                      color: C.accent.withValues(alpha: 0.25),
                                      offset: const Offset(0, 4),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: buckets[i] > 0 && i == hot ? FontWeight.w700 : FontWeight.w600,
                            color: buckets[i] > 0 && i == hot ? C.green : C.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({
    required this.base,
    required this.dist,
    required this.extras,
    required this.total,
  });

  final int base;
  final int dist;
  final int extras;
  final int total;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Delivery pay', base, C.green),
      ('Distance pay', dist, C.lime),
      ('Tips & bonuses', extras, const Color(0xFFE0B021)),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: C.line),
        boxShadow: sh(8, 22, .05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Every rupee, explained',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: C.ink,
            ),
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 11,
              child: total == 0
                  ? Container(color: const Color(0xFFE5ECE0))
                  : Row(
                      children: [
                        for (var i = 0; i < rows.length; i++)
                          if (rows[i].$2 > 0)
                            Expanded(
                              flex: rows[i].$2,
                              child: Container(
                                margin: EdgeInsets.only(right: i == rows.length - 1 ? 0 : 2),
                                decoration: BoxDecoration(
                                  color: rows[i].$3,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 11, thickness: 1, color: C.tint5),
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: rows[i].$3, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rows[i].$1,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: C.ink,
                    ),
                  ),
                ),
                if (total > 0 && rows[i].$2 > 0)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F6F0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${((rows[i].$2 / total) * 100).round()}%',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: C.muted,
                      ),
                    ),
                  ),
                Text(
                  money(rows[i].$2),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: C.ink,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PayoutForm extends StatefulWidget {
  const _PayoutForm({required this.state, required this.balance, required this.onDone, required this.onCancel});

  final AppState state;
  final int balance;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  State<_PayoutForm> createState() => _PayoutFormState();
}

class _PayoutFormState extends State<_PayoutForm> {
  late final TextEditingController _amount = TextEditingController(text: rupeesInput(widget.balance));
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final rupees = int.tryParse(_amount.text.trim());
    if (rupees == null || rupees < 100) {
      setState(() => _error = 'Minimum withdrawal is ₹100');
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
        headers: {'Idempotency-Key': DateTime.now().microsecondsSinceEpoch.toString()},
      );
      if (mounted) widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException ? e.message : 'Could not start the payout');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Instant payout',
            style: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
        const SizedBox(height: 6),
        const Text('Money reaches your verified account in minutes.',
            style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: C.muted, height: 19 / 13)),
        const SizedBox(height: 18),
        Field(
          label: 'Amount (₹)',
          controller: _amount,
          keyboard: TextInputType.number,
          h: 52,
        ),
        const SizedBox(height: 10),
        Text('Available: ${money(widget.balance)} · ₹10 instant fee · minimum ₹100',
            style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, color: C.muted)),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: C.danger)),
        ],
        const SizedBox(height: 16),
        Btn(w: 324, label: _busy ? 'WITHDRAWING…' : 'WITHDRAW', onTap: _busy ? null : _submit),
        const SizedBox(height: 8),
        Btn(w: 324, kind: BtnKind.outline, h: 48, label: 'CANCEL', onTap: _busy ? null : widget.onCancel),
      ],
    );
  }
}
