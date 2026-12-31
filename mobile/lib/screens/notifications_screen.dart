import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'order_detail_screen.dart';
import 'sos_screen.dart';
import '../i18n/tr_text.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with SingleTickerProviderStateMixin {
  static const _cats = [
    ('All', LucideIcons.bell),
    ('Orders', LucideIcons.package),
    ('Payouts', LucideIcons.wallet),
    ('Account', LucideIcons.shieldCheck),
  ];

  List<Map<String, dynamic>> _items = [];
  int _unread = 0;
  bool _loading = true;
  String _cat = 'All';
  late final AnimationController _enterCtrl;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _load();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/notifications?limit=50');
      if (!mounted) return;
      final map = res is Map ? Map<String, dynamic>.from(res) : {};
      setState(() {
        _items = mapList(map['items']);
        _unread = asInt(map['unreadCount']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : 'Could not load notifications');
    }
  }

  Future<void> _readAll() async {
    try {
      await widget.state.api.post('/v1/notifications/read');
      await _load();
      widget.state.refreshUnread();
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : 'Could not mark all as read');
    }
  }

  Future<void> _open(Map<String, dynamic> x) async {
    if (asString(x['readAt']).isEmpty) {
      final id = asString(x['id']);
      widget.state.api.post('/v1/notifications/$id/read').catchError((_) => <String, dynamic>{});
      widget.state.refreshUnread();
      if (mounted) {
        setState(() => _items = [
              for (final i in _items)
                asString(i['id']) == id ? {...i, 'readAt': DateTime.now().toIso8601String()} : i,
            ]);
      }
    }
    final match = RegExp(r'^/orders/([0-9a-f-]{36})$').firstMatch(asString(x['actionUrl']));
    if (!mounted) return;
    if (match != null) {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OrderDetailScreen(state: widget.state, orderId: match.group(1)!),
      ));
      if (mounted) _load();
      return;
    }
    switch (asString(x['category'])) {
      case 'safety':
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosScreen(state: widget.state)));
      case 'payout':
        Navigator.of(context).maybePop();
      case 'account':
        Navigator.of(context).maybePop();
      default:
        break;
    }
  }

  bool _match(Map<String, dynamic> x) {
    if (_cat == 'All') return true;
    final c = asString(x['category']);
    if (_cat == 'Orders') return c == 'order';
    if (_cat == 'Payouts') return c == 'payout';
    return c == 'account' || c == 'promo' || c == 'safety';
  }

  static (IconData, Color, Color) _icon(String cat) {
    switch (cat) {
      case 'payout':
        return (LucideIcons.landmark, const Color(0xFFFFF3BF), C.ink);
      case 'account':
        return (LucideIcons.shieldCheck, const Color(0xFFE0EFF3), const Color(0xFF145B73));
      case 'promo':
        return (LucideIcons.zap, const Color(0xFFFFF3BF), C.ink);
      case 'safety':
        return (LucideIcons.alertTriangle, const Color(0xFFFDE0DD), const Color(0xFFC92526));
      default:
        return (LucideIcons.package, const Color(0xFFEEF5DB), C.green);
    }
  }

  static String _catTag(String cat) {
    switch (cat) {
      case 'payout':
        return 'Payout';
      case 'account':
        return 'Account';
      case 'promo':
        return 'Offer';
      case 'safety':
        return 'Safety';
      default:
        return 'Order';
    }
  }

  String _ago(String iso) {
    final d = parseDate(iso);
    if (d == null) return '';
    final m = DateTime.now().difference(d).inMinutes;
    if (m < 1) return 'Just now';
    if (m < 60) return '$m min ago';
    if (m < 24 * 60) return '${(m / 60).round()} h ago';
    return dateOnly(d);
  }

  @override
  Widget build(BuildContext context) {
    final list = _items.where(_match).toList();
    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(showLeaves: false),
          const BackBar(title: 'Notifications'),
          Positioned(
            right: 20,
            top: 49,
            child: BouncyTap(
              onTap: _unread > 0 ? _readAll : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: _unread > 0 ? const Color(0xFFEEF5DB) : Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _unread > 0 ? const Color(0xFFD4E5B2) : C.line,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.checkCheck,
                      size: 13.5,
                      color: _unread > 0 ? C.green : C.muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Mark all read',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _unread > 0 ? C.green : C.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 102,
            width: 372,
            height: 42,
            child: StaggerFadeSlide(
              animation: _enterCtrl,
              tier: 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _cats.length; i++)
                      Padding(
                        padding: EdgeInsets.only(right: i == _cats.length - 1 ? 0 : 6),
                        child: BouncyTap(
                          onTap: () => setState(() => _cat = _cats[i].$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: _cat == _cats[i].$1
                                  ? const LinearGradient(colors: [C.green, C.accent])
                                  : null,
                              color: _cat == _cats[i].$1 ? null : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: _cat == _cats[i].$1 ? null : Border.all(color: C.line),
                              boxShadow: _cat == _cats[i].$1 ? sh(5, 10, .14) : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _cats[i].$2,
                                  size: 13,
                                  color: _cat == _cats[i].$1 ? const Color(0xFFDFEE91) : C.muted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _cats[i].$1 == 'All' && _unread > 0 ? 'All · $_unread' : _cats[i].$1,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _cat == _cats[i].$1 ? Colors.white : C.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 162,
            width: 372,
            child: Row(
              children: [
                const Text(
                  'NOTIFICATIONS',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: C.accent,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                if (!_loading)
                  Text(
                    '${list.length} ${list.length == 1 ? 'update' : 'updates'}',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: C.muted,
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            top: 186,
            width: 372,
            height: 710,
            child: _loading && _items.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: C.green),
                  )
                : list.isEmpty
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: StaggerFadeSlide(
                          animation: _enterCtrl,
                          tier: 1,
                          child: Container(
                            margin: const EdgeInsets.only(top: 16),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: C.line),
                              boxShadow: sh(8, 20, .04),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF5DB),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFD4E5B2)),
                                  ),
                                  child: const Icon(LucideIcons.bell, size: 26, color: C.green),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _cat == 'All' ? 'You’re all caught up' : 'No $_cat updates yet',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: C.ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Order, payout and account updates will show up here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: C.muted,
                                    height: 19 / 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 11),
                        itemBuilder: (_, i) => StaggerFadeSlide(
                          animation: _enterCtrl,
                          tier: i.clamp(0, 4),
                          step: 0.08,
                          child: _tile(list[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Map<String, dynamic> x) {
    final fresh = asString(x['readAt']).isEmpty;
    final cat = asString(x['category']);
    final ic = _icon(cat);
    final hasAction = asString(x['actionUrl']).isNotEmpty ||
        cat == 'safety' ||
        cat == 'payout' ||
        cat == 'account';

    return BouncyTap(
      onTap: () => _open(x),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          gradient: fresh
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF3F8EA), Colors.white],
                )
              : null,
          color: fresh ? null : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: fresh ? C.accent.withValues(alpha: 0.35) : C.line,
            width: fresh ? 1.2 : 1,
          ),
          boxShadow: fresh ? sh(6, 16, .06) : sh(4, 12, .03),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ic.$2,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(child: Icon(ic.$1, size: 19, color: ic.$3)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          asString(x['title']),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                            height: 20 / 14.5,
                          ),
                        ),
                      ),
                      if (fresh)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: C.accent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: C.accent.withValues(alpha: 0.4),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    asString(x['body']),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: C.muted,
                      height: 18 / 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F6F0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _catTag(cat),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: C.green,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(LucideIcons.clock, size: 11.5, color: Color(0xFF7B887F)),
                      const SizedBox(width: 4),
                      Text(
                        _ago(asString(x['createdAt'])),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF7B887F),
                        ),
                      ),
                      const Spacer(),
                      if (hasAction)
                        const Icon(LucideIcons.chevronRight, size: 15, color: Color(0xFF8A988F)),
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
