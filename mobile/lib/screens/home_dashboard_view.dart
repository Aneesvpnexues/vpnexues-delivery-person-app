import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

/// Responsive, data-driven visual layer for the partner home dashboard.
class HomeDashboardView extends StatelessWidget {
  const HomeDashboardView({
    super.key,
    required this.state,
    required this.greeting,
    required this.today,
    required this.hub,
    required this.order,
    required this.queued,
    required this.netPaise,
    required this.availablePaise,
    required this.deliveries,
    required this.loading,
    required this.creating,
    required this.onToggleOnline,
    required this.onChangeArea,
    required this.onOpenSos,
    required this.onOpenNotifications,
    required this.onOpenOrder,
    required this.onCreateDemo,
    required this.onOpenTab,
  });

  final AppState state;
  final String greeting;
  final String today;
  final Map<String, dynamic> hub;
  final Map<String, dynamic>? order;
  final int queued;
  final int netPaise;
  final int availablePaise;
  final int deliveries;
  final bool loading;
  final bool creating;
  final ValueChanged<bool> onToggleOnline;
  final VoidCallback onChangeArea;
  final VoidCallback onOpenSos;
  final VoidCallback onOpenNotifications;
  final VoidCallback? onOpenOrder;
  final VoidCallback? onCreateDemo;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final partner = state.partner ?? const <String, dynamic>{};
    final city = partner['city'] is Map
        ? asString((partner['city'] as Map)['name'])
        : '';
    final hubName = asString(hub['name']).replaceAll(RegExp(r' Hub$'), '');
    final area = hubName.isNotEmpty
        ? hubName
        : city.isNotEmpty
        ? city
        : 'Set delivery area';
    final online = state.online;

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          Positioned(
            left: 20,
            top: 36,
            width: 372,
            height: 76,
            child: _DashboardEntrance(
              child: Row(
                children: [
                  const Logo(s: 46),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 54, color: C.line),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          today,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: C.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$greeting, ${firstName(state.name)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 17,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: C.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _DashboardPress(
                    onTap: onOpenSos,
                    child: Container(
                      width: 68,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: sh(5, 12, .15),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.alertTriangle, size: 15, color: Colors.white),
                          SizedBox(width: 4),
                          Text('SOS', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _DashboardPress(
                    onTap: onOpenNotifications,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: sh(3, 10, .06),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          const Icon(LucideIcons.bell, size: 21, color: C.green),
                          if (state.unread > 0)
                            Positioned(
                              right: 8,
                              top: 7,
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 13, minHeight: 13),
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(color: C.yellow, shape: BoxShape.circle),
                                child: Text(
                                  state.unread > 9 ? '9+' : '${state.unread}',
                                  style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: C.green),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 126,
            width: 372,
            height: 58,
            child: _DashboardEntrance(
              delay: 60,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: sh(6, 18, .05),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => onToggleOnline(!online),
                      borderRadius: BorderRadius.circular(22),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(color: online ? const Color(0xFFE5F5E8) : C.tint5, shape: BoxShape.circle),
                            child: Center(child: Container(width: 13, height: 13, decoration: BoxDecoration(color: online ? const Color(0xFF2FB463) : C.muted, shape: BoxShape.circle))),
                          ),
                          const SizedBox(width: 6),
                          Text(online ? 'Online' : 'Offline', style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w800, color: C.green)),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: C.green),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(width: 1, height: 32, color: C.line),
                    const SizedBox(width: 10),
                    const Icon(LucideIcons.mapPin, size: 19, color: C.green),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$area · ${asInt(partner['deliveryRadiusKm'], 5)} km',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: C.inkSoft),
                      ),
                    ),
                    const SizedBox(width: 5),
                    TextButton(
                      onPressed: onChangeArea,
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFEEF5DB),
                        foregroundColor: C.green,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                      child: const Text('Change'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 200,
            width: 372,
            height: 292,
            child: _DashboardEntrance(
              delay: 100,
              duration: 620,
              slide: 16,
              child: _MainOrderCard(
                order: order,
                loading: loading,
                creating: creating,
                queued: queued,
                onOpenOrder: onOpenOrder,
                onCreateDemo: onCreateDemo,
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 510,
            width: 372,
            height: 164,
            child: _DashboardEntrance(
              delay: 140,
              child: _DeliverySummaryCard(
                order: order,
                queued: queued,
                deliveries: deliveries,
                netPaise: netPaise,
                onOpenEarnings: () => onOpenTab(2),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 692,
            width: 372,
            height: 92,
            child: _DashboardEntrance(
              delay: 180,
              child: _EarningsCard(
                earned: netPaise,
                available: availablePaise,
                onTap: () => onOpenTab(2),
              ),
            ),
          ),
          BottomNav(
            active: 'home',
            onTap: (key) => onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[key] ?? 0),
          ),
        ],
      ),
    );
  }

}

class _MainOrderCard extends StatelessWidget {
  const _MainOrderCard({
    required this.order,
    required this.loading,
    required this.creating,
    required this.queued,
    required this.onOpenOrder,
    required this.onCreateDemo,
  });

  final Map<String, dynamic>? order;
  final bool loading;
  final bool creating;
  final int queued;
  final VoidCallback? onOpenOrder;
  final VoidCallback? onCreateDemo;

  @override
  Widget build(BuildContext context) {
    final status = asString(order?['status']);
    final orderCode = asString(order?['orderCode']);
    final hub = asString(order?['hubName'], 'Hub not assigned');
    final crates = asInt(order?['crateCount']);
    final active = order != null;
    final badge = loading
        ? 'Checking orders…'
        : !active
        ? 'All caught up'
        : status == 'assigned'
        ? 'New order · tap to accept'
        : 'Next · ${statusLabel(status).toLowerCase()}';
    final headline = loading
        ? 'Loading your orders'
        : !active
        ? 'No active orders'
        : '#$orderCode ${status == 'picked_up' || status == 'arrived' ? 'is on its way' : 'is waiting at the hub'}';

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF07543B), Color(0xFF0D7746), Color(0xFF2C8A2C)],
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: sh(13, 25, .18),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(right: -40, top: 20, child: Container(width: 190, height: 190, decoration: const BoxDecoration(color: Color(0x2B8FD8EE), shape: BoxShape.circle))),
          const _HubParcelIllustration(),
          Positioned(
            left: 22,
            top: 20,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 220),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: const Color(0xFFB7E62C), borderRadius: BorderRadius.circular(18)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.package, size: 16, color: C.green),
                  const SizedBox(width: 6),
                  Flexible(child: Text(badge, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5, fontWeight: FontWeight.w800, color: C.green))),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            top: 66,
              width: 198,
            child: Text(
              headline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 22, height: 1.12, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
          if (active) ...[
            Positioned(left: 25, top: 126, child: _OrderMeta(icon: LucideIcons.mapPin, label: hub, width: 190)),
            Positioned(left: 25, top: 153, child: _OrderMeta(icon: LucideIcons.package, label: '$crates ${crates == 1 ? 'crate' : 'crates'}', width: 150)),
            if (queued > 0)
              Positioned(left: 25, top: 181, child: Text('+ $queued more active', style: const TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFD8E8D9)))),
          ] else
            Positioned(left: 25, top: 130, width: 205, child: Text(loading ? 'Your latest delivery updates will appear here.' : 'Go online to receive deliveries from your hub.', maxLines: 3, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, height: 1.4, fontWeight: FontWeight.w500, color: Color(0xFFD8E8D9)))),
          Positioned(
            left: 24,
            right: 24,
            bottom: 19,
            height: 48,
            child: _DashboardPress(
              onTap: active ? onOpenOrder : onCreateDemo,
              child: Container(
                decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(28), boxShadow: sh(5, 12, .12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(active ? LucideIcons.scan : LucideIcons.plus, size: 18, color: C.green),
                    const SizedBox(width: 9),
                    Text(
                      active
                          ? (status == 'assigned' ? 'View order' : 'Continue delivery')
                          : loading
                          ? 'Checking orders…'
                          : creating
                          ? 'Creating order…'
                          : 'Create a demo order',
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w800, color: C.green),
                    ),
                    if (active) ...[const SizedBox(width: 7), const Icon(Icons.arrow_forward_rounded, size: 18, color: C.green)],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HubParcelIllustration extends StatelessWidget {
  const _HubParcelIllustration();

  @override
  Widget build(BuildContext context) => Positioned(
    right: 7,
    top: 63,
    width: 140,
    height: 151,
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Positioned(right: 2, top: 9, child: Icon(Icons.storefront_rounded, size: 112, color: Colors.white.withValues(alpha: .92))),
        Positioned(right: 15, top: 73, child: Container(width: 54, height: 47, decoration: BoxDecoration(color: const Color(0xFF194C35), borderRadius: BorderRadius.circular(5)), child: const Icon(Icons.inventory_2_outlined, size: 24, color: Color(0xFFFFD65A)))),
        Positioned(left: 3, bottom: 7, child: _ParcelBox(size: 48)),
        Positioned(left: 41, bottom: 2, child: _ParcelBox(size: 54)),
        Positioned(left: 25, bottom: 45, child: _ParcelBox(size: 38)),
      ],
    ),
  );
}

class _ParcelBox extends StatelessWidget {
  const _ParcelBox({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size * .72,
    decoration: BoxDecoration(
      color: const Color(0xFFFFC65A),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: const Color(0xFFE8A337), width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x33002215), blurRadius: 5, offset: Offset(0, 3))],
    ),
    child: Icon(LucideIcons.package, size: size * .38, color: const Color(0xFF9E6520)),
  );
}

class _OrderMeta extends StatelessWidget {
  const _OrderMeta({required this.icon, required this.label, required this.width});
  final IconData icon;
  final String label;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Row(children: [Icon(icon, size: 17, color: const Color(0xFFD9EF83)), const SizedBox(width: 8), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white))) ]),
  );
}

class _DeliverySummaryCard extends StatelessWidget {
  const _DeliverySummaryCard({required this.order, required this.queued, required this.deliveries, required this.netPaise, required this.onOpenEarnings});
  final Map<String, dynamic>? order;
  final int queued;
  final int deliveries;
  final int netPaise;
  final VoidCallback onOpenEarnings;

  @override
  Widget build(BuildContext context) {
    final hasOrder = order != null;
    final crates = asInt(order?['crateCount']);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: sh(5, 16, .05)),
      child: Column(
        children: [
          Row(children: [Expanded(child: Text(hasOrder ? 'Then deliver to' : 'Your day so far', style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w800, color: C.green))), _NewOrderBadge(label: hasOrder ? (asString(order?['status']) == 'assigned' ? 'New order' : statusLabel(asString(order?['status']))) : '$deliveries deliveries')]),
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(width: 45, height: 45, decoration: BoxDecoration(color: const Color(0xFFEEF5DB), borderRadius: BorderRadius.circular(14)), child: const Icon(LucideIcons.mapPin, size: 22, color: C.green)),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hasOrder ? asString(order?['customerName'], 'Customer') : '$deliveries ${deliveries == 1 ? 'delivery' : 'deliveries'} completed', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w800, color: C.ink)),
                  const SizedBox(height: 3),
                  Text(hasOrder ? asString(order?['dropAddress'], 'Address not available') : 'Earnings are credited after each handover', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5, height: 1.25, color: C.muted)),
                ]),
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 42, color: C.line),
              const SizedBox(width: 9),
              Text(money(hasOrder ? asInt(order?['earningPaise']) : netPaise), style: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w800, color: C.green)),
            ],
          ),
          const Spacer(),
          Container(height: 1, color: C.tint5),
          const SizedBox(height: 9),
          if (hasOrder)
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _DeliveryMetric(icon: LucideIcons.route, label: '${asDouble(order?['distanceKm'])} km'),
              _DeliveryMetric(icon: LucideIcons.clock3, label: '${asInt(order?['etaMinutes'])} min'),
              _DeliveryMetric(icon: LucideIcons.package, label: '$crates crates${queued > 0 ? ' · +$queued' : ''}'),
            ])
          else
            GestureDetector(onTap: onOpenEarnings, child: Row(children: [const Icon(LucideIcons.wallet, size: 16, color: C.green), const SizedBox(width: 7), const Text('View today’s earnings', style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, color: C.green)), const Spacer(), Text(money(netPaise), style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w800, color: C.green)), const SizedBox(width: 4), const Icon(Icons.arrow_forward_rounded, size: 15, color: C.green)])),
        ],
      ),
    );
  }
}

class _NewOrderBadge extends StatelessWidget {
  const _NewOrderBadge({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(18)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 7, height: 7, decoration: const BoxDecoration(color: C.yellow, shape: BoxShape.circle)), const SizedBox(width: 6), Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white))]),
  );
}

class _DeliveryMetric extends StatelessWidget {
  const _DeliveryMetric({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: C.green), const SizedBox(width: 5), Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w600, color: C.inkSoft))]);
}

class _EarningsCard extends StatelessWidget {
  const _EarningsCard({required this.earned, required this.available, required this.onTap});
  final int earned;
  final int available;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFEEF5DB),
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFDDEDB9), borderRadius: BorderRadius.circular(15)), child: const Icon(LucideIcons.wallet, size: 23, color: C.green)),
          const SizedBox(width: 10),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Today’s earnings', maxLines: 1, style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, color: C.green)), const SizedBox(height: 3), Text(money(earned), maxLines: 1, style: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w800, color: C.green))])),
          Container(width: 1, height: 47, color: const Color(0xFFCFE0AD)),
          const SizedBox(width: 11),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Available to withdraw', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w600, color: C.muted)), const SizedBox(height: 3), Text(money(available), maxLines: 1, style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w800, color: C.green))])),
          const SizedBox(width: 8),
          Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFDDEDB9), borderRadius: BorderRadius.circular(12)), child: const Icon(LucideIcons.star, size: 18, color: C.green)),
        ]),
      ),
    ),
  );
}

class _DashboardEntrance extends StatelessWidget {
  const _DashboardEntrance({required this.child, this.delay = 0, this.duration = 520, this.slide = 10});
  final Widget child;
  final int delay;
  final int duration;
  final double slide;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final totalMs = delay + duration;
    final startAt = totalMs == 0 ? 0.0 : delay / totalMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: reduced ? 0 : totalMs),
      builder: (context, value, child) {
        final progress = reduced
            ? 1.0
            : Interval(startAt, 1, curve: Curves.easeOutCubic).transform(value);
        return Opacity(
          opacity: progress,
          child: Transform.translate(offset: Offset(0, (1 - progress) * slide), child: child),
        );
      },
      child: child,
    );
  }
}

class _DashboardPress extends StatefulWidget {
  const _DashboardPress({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<_DashboardPress> createState() => _DashboardPressState();
}

class _DashboardPressState extends State<_DashboardPress> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? .985 : 1,
          duration: reduced ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}
