import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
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
    _load();
  }

  Future<void> _load() async {
    final l = AppLocalizations.of(context);
    try {
      final res = await widget.state.api.get('/v1/me/zone');
      if (!mounted) return;
      final z = res is Map ? Map<String, dynamic>.from(res) : null;
      setState(() {
        _zone = z;
        _km = asInt(z?['deliveryRadiusKm'], 5);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showToast(context, e is ApiException ? e.message : l.errLoadZone);
    }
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
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await widget.state.api.put('/v1/me/zone/radius', body: {'radiusKm': _km});
      await widget.state.loadMe();
      if (!mounted) return;
      showToast(context, l.radiusSetTo(_km));
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted)
        showToast(context, e is ApiException ? e.message : l.errSaveRadius);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final opts = _opts;
    final areas = _areas;
    final recommended = asInt(_zone?['recommendedRadiusKm']);
    final hubName = asString(_zone?['hubName']);

    return DesignCanvas(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 322,
              width: double.infinity,
              child: Stack(
                children: [
                  const DImg('assets/art/map-zone.png', x: 0, y: 0, w: 412, h: 322),
                  Positioned(
                    left: 20,
                    top: 48,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: sh(4, 12, .05)),
                        child: const Icon(LucideIcons.arrowLeft, size: 20, color: C.green),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 20,
                    top: 48,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () async {
                        await _load();
                        if (mounted) showToast(context, l.zoneRefreshed);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: sh(4, 12, .05)),
                        child: const Icon(LucideIcons.locateFixed, size: 20, color: C.green),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    bottom: 16,
                    child: Pill(
                      label: l.serviceRadius(_km),
                      bg: Colors.white,
                      fg: C.ink,
                      dot: const Color(0xFFB6DC45),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.myZone,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, height: 15.4 / 11, color: C.accent, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          hubName.isNotEmpty ? hubName : (_loading ? l.loadingShort : l.noHubAssigned),
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 24, fontWeight: FontWeight.w700, height: 33 / 24, color: C.ink),
                        ),
                      ),
                      if (hubName.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Pill(label: l.yourHub, bg: pillOk.bg, fg: pillOk.fg, dot: pillOk.fg),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.zoneExplain,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, height: 21 / 13.5, color: C.muted),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChangeCityScreen(state: widget.state)));
                      _load();
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.line), boxShadow: sh(8, 20, .04)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l.cityHubChange(asString(_zone?['city'], '—')),
                              style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: C.ink),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.line), boxShadow: sh(8, 20, .04)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(l.deliveryRadius, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, height: 21 / 15, color: C.ink)),
                            ),
                            Text(l.kmValue(_km), style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, height: 28 / 20, color: C.accent)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          height: 56,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: C.line)),
                          child: Row(
                            children: [
                              for (var i = 0; i < opts.length; i++)
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => _km = opts[i]),
                                    child: Container(
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: opts[i] == _km ? C.green : Colors.transparent,
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                      child: Text(
                                        l.kmValue(opts[i]),
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: opts[i] == _km ? Colors.white : C.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          recommended > 0 ? l.recommendedRadius(recommended) : l.pickDistance,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 12, height: 18 / 12, color: C.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.line), boxShadow: sh(8, 20, .04)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.areasCovered, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, height: 21 / 15, color: C.ink)),
                        const SizedBox(height: 10),
                        if (areas.isEmpty)
                          Text(l.areasUnavailable, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w500, color: C.muted))
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final a in areas)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                                  decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(16)),
                                  child: Text(a, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF405947))),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Btn(w: double.infinity, label: _busy ? l.saving : l.saveRadius, onTap: _busy ? null : _save),
                  const SizedBox(height: 12),
                  Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChangeCityScreen(state: widget.state)));
                        _load();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        child: Text(
                          l.changeCityHub,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: C.green),
                        ),
                      ),
                    ),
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
    final l = AppLocalizations.of(context);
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
      showToast(context, e is ApiException ? e.message : l.errLoadCities);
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
    final l = AppLocalizations.of(context);
    if (_cityId == null) {
      showToast(context, l.chooseCityToast);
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
      showToast(context, l.requestSent);
      Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted)
        showToast(context, e is ApiException ? e.message : l.errSendRequest);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = widget.state.partner ?? {};
    final city = me['city'] is Map ? asString((me['city'] as Map)['name']) : '';
    final selected = _cities.where((c) => asInt(c['id']) == _cityId).toList();
    final hub = _hubs.isNotEmpty ? asString(_hubs.first['name']) : '';

    return DesignCanvas(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(
                      children: const [
                        DSvg('assets/ui/back-button.svg', x: -12, y: -8, w: 72, h: 72),
                        DSvg('assets/ui/back-icon.svg', x: 15, y: 14, w: 20, h: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.changeCityTitle,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, height: 28 / 20, color: C.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(l.chooseCity, style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, height: 30 / 22, color: C.ink)),
            const SizedBox(height: 6),
            Text(l.currentCity(city), style: const TextStyle(fontFamily: 'Inter', fontSize: 13, height: 18.2 / 13, color: C.muted)),
            const SizedBox(height: 16),
            if (_loading)
              Text(l.loadingCities, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted))
            else
              for (var i = 0; i < (_cities.length > 3 ? 3 : _cities.length); i++) ...[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _cityId = asInt(_cities[i]['id']));
                    _loadHubs(asInt(_cities[i]['id']));
                  },
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: asInt(_cities[i]['id']) == _cityId ? C.green : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: asInt(_cities[i]['id']) == _cityId ? null : Border.all(color: C.line),
                    ),
                    child: Text(
                      asString(_cities[i]['name']),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: asInt(_cities[i]['id']) == _cityId ? Colors.white : C.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.line)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.deliveryHub, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, height: 21 / 15, color: C.ink)),
                  const SizedBox(height: 10),
                  Text(
                    hub.isNotEmpty ? hub : l.hubToConfirm(selected.isNotEmpty ? asString(selected.first['name']) : l.thisCity),
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, height: 28 / 20, color: C.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(l.changeHubNote, style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, height: 19 / 13.5, color: C.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFEAF2D9), borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.keepZoneTitle, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, height: 21 / 15, color: C.ink)),
                  const SizedBox(height: 10),
                  Text(l.keepZoneNote(city), style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, height: 19 / 13.5, color: Color(0xFF333333))),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Btn(w: double.infinity, label: _sending ? l.sending : l.sendRequestSupport, onTap: _sending ? null : _request),
            const SizedBox(height: 12),
            Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                  child: Text(l.keepCurrentLocation, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, height: 20 / 14, color: C.ink)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}