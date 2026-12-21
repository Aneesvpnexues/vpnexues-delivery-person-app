import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

class ZoneScreen extends StatefulWidget {
  const ZoneScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ZoneScreen> createState() => _ZoneScreenState();
}

class _ZoneScreenState extends State<ZoneScreen> {
  Map<String, dynamic>? _zone;
  int _km = 5;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _km = asInt(widget.state.partner?['deliveryRadiusKm'], 5);
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/me/zone');
      if (!mounted) return;
      final z = res is Map ? Map<String, dynamic>.from(res) : null;
      setState(() {
        _zone = z;
        _km = asInt(
          z?['deliveryRadiusKm'],
          asInt(widget.state.partner?['deliveryRadiusKm'], 5),
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // Fall back to partner profile data so the screen still works when the
      // zone endpoint is unavailable or returns an auth/permission error.
      final fallback = _zoneFromPartner();
      setState(() {
        _zone = fallback;
        _km = asInt(
          fallback?['deliveryRadiusKm'],
          asInt(widget.state.partner?['deliveryRadiusKm'], 5),
        );
        _loading = false;
      });
      // Avoid surfacing a noisy error when we already have usable zone info.
      if (fallback == null) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not load your zone',
        );
      }
    }
  }

  Map<String, dynamic>? _zoneFromPartner() {
    final p = widget.state.partner;
    if (p == null) return null;
    final hub = p['hub'] is Map ? Map<String, dynamic>.from(p['hub'] as Map) : null;
    final city = p['city'] is Map ? Map<String, dynamic>.from(p['city'] as Map) : null;
    return <String, dynamic>{
      'deliveryRadiusKm': asInt(p['deliveryRadiusKm'], 5),
      'hubId': asString(hub?['id']),
      'hubName': asString(hub?['name']),
      'city': asString(city?['name']),
      'allowedRadiiKm': const [3, 5, 7],
      'recommendedRadiusKm': asInt(p['deliveryRadiusKm'], 5),
      'areasByRadius': const <String, dynamic>{},
    };
  }

  List<int> get _opts {
    final allowed = stringList(_zone?['allowedRadiiKm'])
        .map(asInt)
        .where((e) => e > 0)
        .toList();
    return (allowed.isEmpty ? [3, 5, 7] : allowed).take(3).toList();
  }

  List<String> get _areas {
    final raw = _zone?['areasByRadius'];
    if (raw is Map) {
      final list = raw['$_km'];
      return stringList(list);
    }
    return const [];
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.state.api.put('/v1/me/zone/radius', body: {'radiusKm': _km});
      final p = widget.state.partner;
      if (p != null) p['deliveryRadiusKm'] = _km;
      try {
        await widget.state.loadMe();
      } catch (_) {
        // Radius was saved; keep the local value even if refresh fails.
      }
      if (!mounted) return;
      showToast(context, 'Delivery radius set to $_km km');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not save the radius',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opts = _opts;
    final areas = _areas;
    final recommended = asInt(_zone?['recommendedRadiusKm']);
    final hubName = asString(_zone?['hubName']);

    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 190,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF08714D), Color(0xFF06442F)],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(34),
                ),
              ),
            ),
          ),
          const Positioned(
            top: 0,
            right: 0,
            child: Opacity(
              opacity: .18,
              child: Image(
                image: AssetImage('assets/art/leaves.png'),
                width: 142,
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                    child: Row(
                      children: [
                        _zoneHeaderButton(
                          icon: LucideIcons.arrowLeft,
                          tooltip: 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'My Zone',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 25,
                                  height: 1.1,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'Your delivery zone and service area',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: .88),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _zoneHeaderButton(
                          icon: LucideIcons.locateFixed,
                          tooltip: 'Refresh zone',
                          onTap: () async {
                            await _load();
                            if (!context.mounted) return;
                            showToast(context, 'Zone refreshed');
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _zoneCard(
                          padding: EdgeInsets.zero,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(25),
                            child: AspectRatio(
                              aspectRatio: 1.78,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    'assets/art/map-zone.png',
                                    fit: BoxFit.cover,
                                  ),
                                  Align(
                                    alignment: Alignment.bottomLeft,
                                    child: Container(
                                      margin: const EdgeInsets.all(13),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: .96,
                                        ),
                                        borderRadius: BorderRadius.circular(24),
                                        boxShadow: sh(4, 12, .12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.circle,
                                            size: 10,
                                            color: C.lime,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '$_km km service radius',
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: C.ink,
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
                        ),
                        const SizedBox(height: 16),
                        _zoneCard(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF08714D), Color(0xFF06442F)],
                          ),
                          padding: const EdgeInsets.all(19),
                          child: Row(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .12),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .16),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.warehouse_outlined,
                                  color: C.yellow,
                                  size: 31,
                                ),
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'YOUR HUB',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11,
                                        letterSpacing: 1.1,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xB8FFFFFF),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      hubName.isNotEmpty
                                          ? hubName
                                          : (_loading
                                                ? 'Loading…'
                                                : 'No hub assigned'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 19,
                                        height: 1.2,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Orders are offered inside your radius. A wider area can mean more orders and longer trips.',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        height: 1.4,
                                        color: Colors.white.withValues(
                                          alpha: .88,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _zoneCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 17,
                            vertical: 17,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ChangeCityScreen(state: widget.state),
                              ),
                            );
                            _load();
                          },
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.mapPin,
                                color: C.green,
                                size: 23,
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Text(
                                  '${asString(_zone?['city'], '…')} · Change city / hub',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: C.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: C.ink,
                                size: 25,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _zoneCard(
                          padding: const EdgeInsets.fromLTRB(17, 18, 17, 17),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    LucideIcons.layers2,
                                    color: C.accent,
                                    size: 23,
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      'Delivery radius',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: C.ink,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$_km km',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: C.green,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 15),
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAF5),
                                  border: Border.all(color: C.line),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Row(
                                  children: [
                                    for (final option in opts)
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: option == _km
                                                  ? const LinearGradient(
                                                      colors: [
                                                        Color(0xFF08714D),
                                                        C.green,
                                                      ],
                                                    )
                                                  : null,
                                              color: option == _km
                                                  ? null
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(25),
                                            ),
                                            child: Semantics(
                                              button: true,
                                              selected: option == _km,
                                              label:
                                                  '$option kilometer service radius',
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(25),
                                                onTap: () => setState(
                                                  () => _km = option,
                                                ),
                                                child: SizedBox(
                                                  height: 46,
                                                  child: Center(
                                                    child: Text(
                                                      '$option km',
                                                      style: TextStyle(
                                                        fontFamily: 'Inter',
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: option == _km
                                                            ? Colors.white
                                                            : C.ink,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 13),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0F7E9),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.info_outline_rounded,
                                      color: C.accent,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        recommended > 0
                                            ? 'Recommended for this hub: $recommended km.'
                                            : 'Pick the distance you’re comfortable riding.',
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          height: 1.3,
                                          color: C.green,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _zoneCard(
                          padding: const EdgeInsets.fromLTRB(17, 18, 17, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    LucideIcons.layers,
                                    color: C.ink,
                                    size: 23,
                                  ),
                                  SizedBox(width: 12),
                                  Text(
                                    'Areas covered',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: C.ink,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              if (areas.isEmpty)
                                const Text(
                                  'Area list not available for this hub yet',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: C.muted,
                                  ),
                                )
                              else
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final area in areas)
                                      Container(
                                        constraints: const BoxConstraints(
                                          maxWidth: 300,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF4F8EF),
                                          border: Border.all(
                                            color: const Color(0xFFDCE9D4),
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              LucideIcons.mapPin,
                                              size: 16,
                                              color: C.accent,
                                            ),
                                            const SizedBox(width: 7),
                                            Flexible(
                                              child: Text(
                                                area,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: C.green,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 58,
                          child: ElevatedButton.icon(
                            onPressed: _busy ? null : _save,
                            icon: _busy
                                ? const SizedBox(
                                    width: 19,
                                    height: 19,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined, size: 21),
                            label: Text(
                              _busy ? 'SAVING…' : 'SAVE RADIUS',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w800,
                                letterSpacing: .35,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: C.green,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: C.green.withValues(
                                alpha: .7,
                              ),
                              elevation: 5,
                              shadowColor: C.green.withValues(alpha: .25),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _zoneHeaderButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) => Material(
    color: Colors.white,
    shape: const CircleBorder(),
    elevation: 2,
    child: IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, color: C.green, size: 21),
    ),
  );

  Widget _zoneCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    Gradient? gradient,
    VoidCallback? onTap,
  }) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? Colors.white : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(25),
        border: gradient == null
            ? Border.all(color: C.line.withValues(alpha: .8))
            : null,
        boxShadow: sh(7, 18, .07),
      ),
      child: child,
    );
    return onTap == null
        ? content
        : Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(25),
              onTap: onTap,
              child: content,
            ),
          );
  }
}

class ChangeCityScreen extends StatefulWidget {
  const ChangeCityScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ChangeCityScreen> createState() => _ChangeCityScreenState();
}

class _ChangeCityScreenState extends State<ChangeCityScreen> {
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _hubs = [];
  int? _cityId;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final city = widget.state.partner?['city'];
    _cityId = city is Map ? asInt(city['id']) : null;
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/cities');
      if (!mounted) return;
      setState(() {
        _cities = mapList(res);
        _loading = false;
      });
      if (_cityId != null) _loadHubs(_cityId!);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(
        context,
        e is ApiException ? e.message : 'Could not load cities',
      );
    }
  }

  Future<void> _loadHubs(int cityId) async {
    try {
      final res = await widget.state.api.get('/v1/cities/$cityId/hubs');
      if (!mounted) return;
      setState(() => _hubs = mapList(res));
    } catch (_) {}
  }

  Future<void> _request() async {
    if (_cityId == null) {
      showToast(context, 'Choose a city');
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.state.api.post(
        '/v1/me/zone/change-request',
        body: {
          'cityId': _cityId,
          if (_hubs.isNotEmpty) 'hubId': asString(_hubs.first['id']),
        },
      );
      if (!mounted) return;
      showToast(context, 'Request sent. Support will confirm the change.');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not send the request',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.partner ?? {};
    final city = me['city'] is Map ? asString((me['city'] as Map)['name']) : '';
    final selected = _cities.where((c) => asInt(c['id']) == _cityId).toList();
    final hub = _hubs.isNotEmpty ? asString(_hubs.first['name']) : '';

    // Lay every city out in one vertical flow and scroll when the list pushes
    // the hub/support cards below the viewport (no cap on city count).
    final citySlots = _loading ? 0 : _cities.length;
    final double listEnd = (201 + citySlots * 58 + 25).toDouble();
    final double hubY = listEnd > 400 ? listEnd : 400.0;

    return DesignCanvas(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportH = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : kDesignH;
          final contentH = hubY + 510;
          final canvasH = contentH > viewportH ? contentH : viewportH;
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: SizedBox(
              width: kDesignW,
              height: canvasH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Backdrop(),
                  const BackBar(title: 'Change city or hub'),
                  const DTxt(
                    'Choose your delivery city',
                    x: 20,
                    y: 122,
                    s: 22,
                    wt: FontWeight.w700,
                    lh: 30,
                  ),
                  DTxt(
                    'Current city: $city',
                    x: 20,
                    y: 164,
                    s: 13,
                    lh: 18.2,
                    c: C.muted,
                  ),
                  if (_loading)
                    const DTxt('Loading cities…', x: 20, y: 201, s: 13, c: C.muted)
                  else if (_cities.isEmpty)
                    const DTxt(
                      'No cities are available right now. Try again shortly.',
                      x: 20,
                      y: 201,
                      w: 372,
                      s: 13,
                      c: C.muted,
                    )
                  else
                    for (var i = 0; i < _cities.length; i++)
                      DBox(
                        x: 20,
                        y: 201 + i * 58,
                        w: 372,
                        h: 48,
                        r: 16,
                        bg: asInt(_cities[i]['id']) == _cityId
                            ? C.green
                            : Colors.white,
                        border: asInt(_cities[i]['id']) == _cityId
                            ? null
                            : Border.all(color: C.line),
                        onTap: () {
                          setState(() => _cityId = asInt(_cities[i]['id']));
                          _loadHubs(asInt(_cities[i]['id']));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              asString(_cities[i]['name']),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: asInt(_cities[i]['id']) == _cityId
                                    ? Colors.white
                                    : C.ink,
                              ),
                            ),
                          ),
                        ),
                      ),

                  DBox(
                    x: 20,
                    y: hubY,
                    w: 372,
                    h: 172,
                    r: 22,
                    bg: Colors.white,
                    border: Border.all(color: C.line),
                  ),
                  DTxt(
                    'Delivery hub',
                    x: 38,
                    y: hubY + 21,
                    s: 15,
                    wt: FontWeight.w700,
                    lh: 21,
                  ),
                  DTxt(
                    hub.isNotEmpty
                        ? hub
                        : '${selected.isNotEmpty ? asString(selected.first['name']) : 'This city'} · hub to be confirmed',
                    x: 38,
                    y: hubY + 56,
                    w: 340,
                    s: 20,
                    wt: FontWeight.w700,
                    lh: 28,
                    maxLines: 1,
                  ),
                  DTxt(
                    'Changing your hub or city? Support will confirm coverage before the change takes effect.',
                    x: 38,
                    y: hubY + 95,
                    w: 300,
                    s: 13.5,
                    lh: 19,
                    c: C.muted,
                  ),

                  DBox(
                    x: 20,
                    y: hubY + 196,
                    w: 372,
                    h: 148,
                    r: 22,
                    bg: const Color(0xFFEAF2D9),
                  ),
                  DTxt(
                    'Keep your current zone active',
                    x: 38,
                    y: hubY + 217,
                    s: 15,
                    wt: FontWeight.w700,
                    lh: 21,
                  ),
                  DTxt(
                    'Your current $city zone stays unchanged until support confirms the move.',
                    x: 38,
                    y: hubY + 250,
                    w: 330,
                    s: 13.5,
                    lh: 19,
                    c: const Color(0xFF333333),
                  ),

                  Btn(
                    y: hubY + 384,
                    label: _sending ? 'SENDING…' : 'SEND REQUEST TO SUPPORT',
                    onTap: _sending ? null : _request,
                  ),
                  DTxt(
                    'Keep my current location',
                    x: 20,
                    y: hubY + 460,
                    w: 372,
                    s: 14,
                    wt: FontWeight.w700,
                    lh: 20,
                    align: TextAlign.center,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
