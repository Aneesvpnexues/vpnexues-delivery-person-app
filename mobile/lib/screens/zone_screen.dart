import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/location_service.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import '../i18n/tr_text.dart';

class ZoneScreen extends StatefulWidget {
  const ZoneScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ZoneScreen> createState() => _ZoneScreenState();
}

class _ZoneScreenState extends State<ZoneScreen> {
  Map<String, dynamic>? _zone;
  int? _km;
  bool _loading = true;
  bool _busy = false;
  bool _locating = false;
  String? _loadError;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<int> get _allowedRadii {
    final raw = _zone?['allowedRadiiKm'];
    if (raw is! List) return const [];
    final out = <int>[];
    for (final v in raw) {
      final n = asInt(v);
      if (n > 0 && !out.contains(n)) out.add(n);
    }
    out.sort();
    return out;
  }

  bool get _hasHub {
    final z = _zone;
    if (z == null) return false;
    if (z['hubId'] != null) return true;
    return asString(z['hubName']).trim().isNotEmpty;
  }

  bool get _canSave =>
      !_loading &&
      !_busy &&
      _loadError == null &&
      _hasHub &&
      _km != null &&
      _allowedRadii.contains(_km);

  Map<String, dynamic> _normalizeZone(Map<String, dynamic> raw) {
    final z = Map<String, dynamic>.from(raw);
    z['hubId'] ??= z['hub_id'];
    z['hubName'] ??= z['hub_name'];
    z['deliveryRadiusKm'] ??= z['delivery_radius_km'];
    z['allowedRadiiKm'] ??= z['allowed_radii_km'];
    z['recommendedRadiusKm'] ??= z['recommended_radius_km'];
    z['areasByRadius'] ??= z['areas_by_radius'];
    z['city'] ??= z['city_name'];
    final city = z['city'];
    if (city != null && city is! String) {
      final parsed = nestedMap(city);
      z['city'] = asString(parsed['name'], asString(city));
    }
    return z;
  }

  /// Older deployed backends do not expose GET /v1/me/zone, but /v1/me already
  /// carries the assigned city, hub and saved radius. Build the zone view from
  /// that profile so location selection and radius saving stay usable.
  Map<String, dynamic>? _zoneFromProfile() {
    final me = widget.state.partner;
    if (me == null) return null;
    final city = nestedMap(me['city']);
    final hub = nestedMap(me['hub']);
    final cityName = asString(city['name']).trim();
    final hubName = asString(hub['name']).trim();
    final hubId = asString(hub['id']).trim();
    final radius = asInt(me['deliveryRadiusKm'] ?? me['delivery_radius_km']);
    // A bare city without an assigned hub or saved radius is not enough to
    // treat the zone as loaded; authorization/errors must still surface.
    if (hubName.isEmpty && hubId.isEmpty && radius <= 0) {
      return null;
    }
    return {
      'hubId': hubId.isEmpty ? null : hubId,
      'hubName': hubName.isEmpty ? null : hubName,
      'city': cityName.isEmpty ? null : cityName,
      'deliveryRadiusKm': radius > 0 ? radius : null,
      'allowedRadiiKm': const [2, 3, 5, 7, 10],
      'recommendedRadiusKm': 5,
      'areasByRadius': const <String, dynamic>{},
      'lat': hub['lat'],
      'lng': hub['lng'],
    };
  }

  void _applyZone(Map<String, dynamic> z) {
    final allowed = <int>[];
    final rawAllowed = z['allowedRadiiKm'];
    if (rawAllowed is List) {
      for (final v in rawAllowed) {
        final n = asInt(v);
        if (n > 0 && !allowed.contains(n)) allowed.add(n);
      }
    }
    allowed.sort();
    final saved = asInt(z['deliveryRadiusKm']);
    final confirmed = widget.state.confirmedDeliveryRadiusKm;
    final selected = confirmed != null && allowed.contains(confirmed)
        ? confirmed
        : saved > 0
        ? saved
        : null;
    _zone = {
      ...z,
      'allowedRadiiKm': allowed,
      'deliveryRadiusKm': selected,
    };
    _km = selected;
    _loading = false;
    _loadError = null;
  }

  bool _applyProfileFallback() {
    final fallback = _zoneFromProfile();
    if (fallback == null) return false;
    _applyZone(fallback);
    return true;
  }

  Future<bool> _load() async {
    final generation = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final res = await widget.state.api.get('/v1/me/zone');
      if (!mounted || generation != _loadGeneration) return false;
      if (res is! Map) {
        if (_applyProfileFallback()) {
          setState(() {});
          return true;
        }
        throw const FormatException('Unexpected zone response');
      }
      final z = _normalizeZone(Map<String, dynamic>.from(res));
      setState(() => _applyZone(z));
      return true;
    } on ApiException catch (e) {
      if (!mounted || generation != _loadGeneration) return false;
      if (e.status != 401 && _applyProfileFallback()) {
        setState(() {});
        return true;
      }
      setState(() {
        _loading = false;
        _loadError = e.status == 401
            ? 'Sign in again to view your delivery zone.'
            : e.status == 403
            ? 'Your account is not authorized to view My Zone. Contact support.'
            : 'Could not load My Zone. Check your connection and retry.';
        _zone = null;
        _km = null;
      });
      return false;
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return false;
      if (_applyProfileFallback()) {
        setState(() {});
        return true;
      }
      setState(() {
        _loading = false;
        _loadError =
            'Could not load your zone. Check your connection and try again.';
        _zone = null;
        _km = null;
      });
      return false;
    }
  }

  /// Opens the location picker immediately. Detection runs inside the picker
  /// while the manual city/hub list stays usable, so a denied, slow or
  /// mismatched GPS result never blocks choosing a location.
  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeCityScreen(
          state: widget.state,
          autoDetect: true,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _locating = false);
    await _load();
  }

  List<String> get _areas {
    final raw = _zone?['areasByRadius'];
    if (raw is Map && _km != null) {
      return stringList(raw['$_km']);
    }
    return const [];
  }

  String _saveErrorMessage(ApiException e) {
    if (e.status == 403) {
      return 'You are not allowed to change the radius. Check your hub assignment or contact support.';
    }
    return e.message;
  }

  Future<void> _save() async {
    if (_busy) return;
    final km = _km;
    if (km == null || !_canSave || _zone == null) return;

    setState(() => _busy = true);
    try {
      final result = await widget.state.api.put(
        '/v1/me/zone/radius',
        body: {'radiusKm': km},
      );
      if (result is! Map || asInt(result['radiusKm']) != km) {
        throw ApiException(
          502,
          'UNCONFIRMED_RADIUS',
          'The server did not confirm the radius. Refresh before retrying.',
        );
      }
      widget.state.updateConfirmedRadius(km);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, _saveErrorMessage(e));
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, 'Could not save the radius');
      return;
    }

    if (!mounted) return;
    setState(() {
      _zone = {...?_zone, 'deliveryRadiusKm': km};
      _busy = false;
    });
    showToast(context, 'Delivery radius set to $km km');

    // The profile refresh is a separate operation: a failure here must not be
    // reported as a failed radius update.
    try {
      await widget.state.loadMe();
    } catch (_) {
      if (!mounted) return;
      showToast(
        context,
        'Radius saved, but the profile could not be refreshed. Reopen My Zone to sync.',
      );
      return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final opts = _allowedRadii;
    final w = opts.isEmpty ? 0.0 : 331 / opts.length;
    final areas = _areas;
    final recommended = asInt(_zone?['recommendedRadiusKm']);
    final hubName = asString(_zone?['hubName']).trim();
    final hubTitle = _loading
        ? 'Loading…'
        : _loadError != null
        ? 'Zone unavailable'
        : hubName.isNotEmpty
        ? hubName
        : 'No hub assigned';
    final zoneHint = _loadError != null
        ? _loadError!
        : _loading
        ? 'Checking your hub and delivery radius…'
        : !_hasHub
        ? 'Assign a hub before setting a radius. Request a hub change below.'
        : opts.isEmpty
        ? 'No delivery radius options are configured for your hub.'
        : 'Orders are offered only inside your radius. A bigger radius means more orders but longer trips.';

    return DesignCanvas(
      child: Stack(
        children: [
          Positioned(
            left: 0, top: 0, width: 412, height: 322,
            child: CustomPaint(painter: _ZoneIllustration(hasHub: _hasHub)),
          ),
          RoundBtn(
            icon: LucideIcons.arrowLeft,
            x: 20,
            y: 48,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          RoundBtn(
            icon: LucideIcons.locateFixed,
            x: 344,
            y: 48,
            onTap: _locating ? null : _useCurrentLocation,
          ),
          Pill(
            x: 20,
            y: 279,
            w: 155,
            label: _km == null ? 'Radius not set' : '$_km km service radius',
            bg: Colors.white,
            fg: C.ink,
            dot: const Color(0xFFB6DC45),
          ),

          const DTxt(
            'MY ZONE',
            x: 20,
            y: 334,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DTxt(
            hubTitle,
            x: 20,
            y: 349,
            w: 260,
            s: 24,
            wt: FontWeight.w700,
            lh: 33,
            maxLines: 1,
          ),
          if (hubName.isNotEmpty)
            Pill(
              x: 289,
              y: 344,
              w: 103,
              label: 'Your hub',
              bg: pillOk.bg,
              fg: pillOk.fg,
              dot: pillOk.fg,
            ),
          DTxt(zoneHint, x: 20, y: 385, w: 360, s: 13.5, lh: 21, c: C.muted),

          DBox(
            x: 20,
            y: 438,
            w: 372,
            h: 64,
            r: 22,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChangeCityScreen(state: widget.state),
                ),
              );
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${asString(_zone?['city'], '…')} · Change city / hub',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: C.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _locating ? null : _useCurrentLocation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF5DB),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.locate,
                            size: 14,
                            color: C.green,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _locating ? 'Locating…' : 'Locate',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: C.green,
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

          DBox(
            x: 20,
            y: 519,
            w: 372,
            h: 177,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          const DTxt(
            'Delivery radius',
            x: 36,
            y: 538,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          DTxt(
            _km == null ? '—' : '$_km km',
            x: 275,
            y: 534,
            w: 100,
            s: 20,
            wt: FontWeight.w700,
            lh: 28,
            c: C.accent,
            align: TextAlign.right,
          ),
          DBox(
            x: 36,
            y: 577,
            w: 339,
            h: 56,
            r: 28,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          if (opts.isEmpty)
            DTxt(
              _loading
                  ? 'Loading radius options…'
                  : 'No radius options available',
              x: 36,
              y: 595,
              w: 339,
              s: 12,
              c: C.muted,
              align: TextAlign.center,
            ),
          if (_km != null && opts.contains(_km))
            AnimatedPositioned(
              duration: const Duration(milliseconds: 200),
              left: 40 + opts.indexOf(_km!) * w,
              top: 581,
              width: w,
              height: 48,
              child: Container(
                decoration: BoxDecoration(
                  color: C.green,
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          for (var i = 0; i < opts.length; i++)
            Positioned(
              left: 40 + i * w,
              top: 581,
              width: w,
              height: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _busy ? null : () => setState(() => _km = opts[i]),
                child: Center(
                  child: Text(
                    '${opts[i]} km',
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
          DTxt(
            _loadError != null
                ? 'Tap refresh to try again.'
                : !_hasHub
                ? 'Radius can be set once a hub is assigned.'
                : recommended > 0
                ? 'Recommended for this hub: $recommended km.'
                : 'Pick the distance you’re comfortable riding.',
            x: 36,
            y: 645,
            w: 335,
            s: 12,
            lh: 18,
            c: C.muted,
          ),

          DBox(
            x: 20,
            y: 710,
            w: 372,
            h: 80,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          const DTxt(
            'Areas covered',
            x: 36,
            y: 721,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          Positioned(
            left: 36,
            top: 747,
            width: 340,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: areas.isEmpty
                    ? [
                        Text(
                          _loading
                              ? 'Loading areas…'
                              : _loadError != null
                              ? 'Area list unavailable'
                              : 'Area list not available for this hub yet',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: C.muted,
                          ),
                        ),
                      ]
                    : [
                        for (final a in areas)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Container(
                              height: 32,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border.all(color: C.line),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                a,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF405947),
                                ),
                              ),
                            ),
                          ),
                      ],
              ),
            ),
          ),
          Btn(
            y: 806,
            label: _busy ? 'SAVING…' : 'SAVE RADIUS',
            kind: _canSave ? BtnKind.primary : BtnKind.muted,
            onTap: _canSave ? _save : null,
          ),
          DTxt(
            'Change city or request a different hub',
            x: 20,
            y: 876,
            w: 372,
            s: 13,
            wt: FontWeight.w600,
            c: C.green,
            align: TextAlign.center,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChangeCityScreen(state: widget.state),
                ),
              );
              _load();
            },
          ),
        ],
      ),
    );
  }
}

class ChangeCityScreen extends StatefulWidget {
  const ChangeCityScreen({
    super.key,
    required this.state,
    this.detected,
    this.autoDetect = false,
    this.initialCities = const [],
  });

  final AppState state;
  final DetectedLocation? detected;
  final bool autoDetect;
  final List<Map<String, dynamic>> initialCities;

  @override
  State<ChangeCityScreen> createState() => _ChangeCityScreenState();
}

/// A schematic background. Interactive controls and live labels are widgets.
class _ZoneIllustration extends CustomPainter {
  const _ZoneIllustration({required this.hasHub});

  final bool hasHub;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = const Color(0xFFDDE7D0));
    final roads = Paint()..color = const Color(0xFFF4F7EF)..strokeWidth = 3;
    for (double x = 0; x < size.width; x += 48) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), roads);
    }
    for (double y = 12; y < size.height; y += 43) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), roads);
    }
    canvas.drawLine(Offset(size.width * .72, -10), Offset(size.width * .32, size.height + 10),
      Paint()..color = const Color(0xFFB9DDE4)..strokeWidth = 20);
    if (hasHub) {
      final center = Offset(size.width / 2, size.height * .55);
      final radius = size.height * .34;
      canvas.drawCircle(center, radius, Paint()..color = const Color(0x3394BB57));
      final outline = Paint()..color = C.green..style = PaintingStyle.stroke..strokeWidth = 2;
      for (var i = 0; i < 64; i++) {
        canvas.drawArc(Rect.fromCircle(center: center, radius: radius),
          i * math.pi / 32, math.pi / 52, false, outline);
      }
      canvas.drawCircle(center, 16, Paint()..color = C.green);
      final marker = TextPainter(
        text: const TextSpan(text: 'H', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      marker.paint(canvas, center - Offset(marker.width / 2, marker.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ZoneIllustration oldDelegate) => oldDelegate.hasHub != hasHub;
}

class _ChangeCityScreenState extends State<ChangeCityScreen> {
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _hubs = [];
  int? _cityId;
  String? _hubId;
  bool _loading = true;
  bool _hubsLoading = false;
  bool _hubsFailed = false;
  bool _sending = false;
  bool _locating = false;
  bool _detectionApplied = false;
  bool _manualCitySelected = false;
  DetectedLocation? _detected;

  @override
  void initState() {
    super.initState();
    final city = nestedMap(widget.state.partner?['city']);
    final parsedCity = asInt(city['id']);
    _cityId = parsedCity > 0 ? parsedCity : null;
    _detected = widget.detected;
    _cities = List<Map<String, dynamic>>.from(widget.initialCities);
    _loading = _cities.isEmpty;
    _load();
    if (widget.autoDetect) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useCurrentLocation();
      });
    }
  }

  Future<void> _load() async {
    try {
      final res = await widget.state.api.get('/v1/cities');
      if (!mounted) return;
      setState(() {
        final fetched = mapList(res);
        if (fetched.isNotEmpty) _cities = fetched;
        _loading = false;
      });
      if (_detected != null &&
          !_detectionApplied &&
          !_manualCitySelected) {
        _detectionApplied = true;
        await _applyDetected(_detected!);
      } else if (_cityId != null && !_locating) {
        _loadHubs(_cityId!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (_detected != null &&
          !_detectionApplied &&
          !_manualCitySelected &&
          _cities.isNotEmpty) {
        _detectionApplied = true;
        await _applyDetected(_detected!);
        return;
      }
      if (_cities.isEmpty) {
        showToast(
          context,
          e is ApiException ? e.message : 'Could not load cities',
        );
      }
    }
  }

  Future<void> _applyDetected(DetectedLocation detected) async {
    final match = LocationService.matchCity(detected, _cities);
    if (!mounted) return;
    if (_manualCitySelected) {
      // The partner already picked a city manually while detection was running.
      setState(() => _detected = detected);
      return;
    }
    if (match != null) {
      final id = asInt(match['id']);
      setState(() {
        _cityId = id;
        _detected = detected;
      });
      showToast(
        context,
        'Location detected: ${asString(match['name'])}',
      );
      if (id > 0) await _loadHubs(id);
    } else {
      setState(() => _detected = detected);
      showToast(
        context,
        'Location detected: ${detected.label}. Pick your city manually below.',
      );
      _ensureCurrentCityHubs();
    }
  }

  void _ensureCurrentCityHubs() {
    if (_cityId != null && _hubs.isEmpty && !_hubsLoading) {
      _loadHubs(_cityId!);
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _manualCitySelected = false;
    });
    try {
      final detected = await LocationService.detect();
      if (!mounted) return;
      if (_cities.isEmpty) {
        try {
          final res = await widget.state.api.get('/v1/cities');
          _cities = mapList(res);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _locating = false);
      await _applyDetected(detected);
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      showToast(
        context,
        '${e.message} You can select your city manually below.',
      );
      _ensureCurrentCityHubs();
    } catch (_) {
      if (!mounted) return;
      setState(() => _locating = false);
      showToast(
        context,
        'Could not detect your current location. Select your city manually below.',
      );
      _ensureCurrentCityHubs();
    }
  }

  Future<void> _loadHubs(int cityId) async {
    setState(() {
      _hubsLoading = true;
      _hubsFailed = false;
      _hubs = [];
      _hubId = null;
    });
    try {
      // Do not let a cold or slow backend keep the picker blocked; after the
      // timeout the partner can pick another city or continue without a hub.
      final res = await widget.state.api
          .get('/v1/cities/$cityId/hubs')
          .timeout(const Duration(seconds: 8));
      if (!mounted || _cityId != cityId) return;
      final hubs = mapList(res);
      setState(() {
        _hubs = hubs;
        _hubsLoading = false;
      });
      if (hubs.isEmpty) {
        showToast(
          context,
          'No hub available for this city yet. Pick another city or send the request; support will assign a hub.',
        );
      }
    } catch (_) {
      if (!mounted || _cityId != cityId) return;
      setState(() {
        _hubsLoading = false;
        _hubsFailed = true;
      });
      showToast(
        context,
        'Hub list is slow or unavailable. Pick another city manually or send the request; support will assign a hub.',
      );
    }
  }

  Future<void> _request() async {
    if (_sending) return;
    if (_cityId == null) {
      showToast(context, 'Choose a city');
      return;
    }
    if (_hubs.isNotEmpty && _hubId == null) {
      showToast(context, 'Choose a delivery hub');
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.state.api.post(
        '/v1/me/zone/change-request',
        body: {'cityId': _cityId, if (_hubId != null) 'hubId': _hubId},
      );
      if (!mounted) return;
      try {
        await widget.state.loadMe();
      } catch (_) {
        // The request was saved; profile refresh is best-effort.
      }
      if (!mounted) return;
      showToast(context, 'Location updated. Support will confirm the change.');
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
    final city = asString(nestedMap(me['city'])['name']);
    final selectedHub = _hubs
        .where((h) => asString(h['id']) == _hubId)
        .toList();
    final hubTitle = _hubsLoading
        ? 'Loading hubs…'
        : _hubsFailed
        ? 'Could not load hubs'
        : selectedHub.isNotEmpty
        ? asString(selectedHub.first['name'])
        : _hubs.isNotEmpty
        ? 'Choose a hub'
        : 'Hub to be confirmed';

    return DesignCanvas(
      child: Stack(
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
          DBox(
            x: 20,
            y: 194,
            w: 372,
            h: 46,
            r: 18,
            bg: const Color(0xFFEEF5DB),
            border: Border.all(color: const Color(0xFFCBDFA0)),
            onTap: _locating ? null : _useCurrentLocation,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.locateFixed, size: 16, color: C.green),
                const SizedBox(width: 8),
                Text(
                  _locating
                      ? 'DETECTING YOUR LOCATION…'
                      : 'USE MY CURRENT LOCATION',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: C.green,
                    letterSpacing: .2,
                  ),
                ),
              ],
            ),
          ),
          if (_detected != null)
            DTxt(
              'Detected: ${_detected!.label}',
              x: 22,
              y: 244,
              w: 368,
              s: 11.5,
              wt: FontWeight.w600,
              lh: 15,
              c: C.muted,
              maxLines: 1,
            ),
          Positioned(
            left: 20,
            top: _detected != null ? 286 : 252,
            width: 372,
            height: _detected != null ? 118 : 152,
            child: _loading
                ? const Center(
                    child: Text(
                      'Loading cities…',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: C.muted,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: _cities.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final selected = asInt(_cities[i]['id']) == _cityId;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final id = asInt(_cities[i]['id']);
                          setState(() {
                            _cityId = id;
                            _manualCitySelected = true;
                            _locating = false;
                          });
                          _loadHubs(id);
                        },
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: selected ? C.green : Colors.white,
                            border: selected
                                ? null
                                : Border.all(color: C.line),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  asString(_cities[i]['name']),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? Colors.white : C.ink,
                                  ),
                                ),
                              ),
                              if (asString(_cities[i]['state']).isNotEmpty)
                                Text(
                                  asString(_cities[i]['state']),
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: selected
                                        ? Colors.white70
                                        : C.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          DBox(
            x: 20,
            y: 424,
            w: 372,
            h: 160,
            r: 22,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          const DTxt(
            'Delivery hub',
            x: 38,
            y: 441,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          DTxt(
            hubTitle,
            x: 38,
            y: 470,
            w: 340,
            s: 18,
            wt: FontWeight.w700,
            lh: 24,
            maxLines: 1,
          ),
          if (_hubs.isNotEmpty)
            Positioned(
              left: 38,
              top: 500,
              width: 336,
              height: 34,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final h in _hubs)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _hubId = asString(h['id'])),
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: asString(h['id']) == _hubId
                                  ? C.green
                                  : Colors.white,
                              border: asString(h['id']) == _hubId
                                  ? null
                                  : Border.all(color: C.line),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              asString(h['name'], 'Hub'),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: asString(h['id']) == _hubId
                                    ? Colors.white
                                    : C.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          DTxt(
            _hubsFailed
                ? 'Hub list could not be loaded. You can still request a city change.'
                : _hubs.isEmpty && !_hubsLoading
                ? 'No hubs listed for this city yet. Send the request and support will assign one.'
                : 'Changing your hub or city? Support will confirm coverage before the change takes effect.',
            x: 38,
            y: 538,
            w: 336,
            s: 12.5,
            lh: 17.5,
            c: C.muted,
          ),

          DBox(
            x: 20,
            y: 600,
            w: 372,
            h: 118,
            r: 22,
            bg: const Color(0xFFEAF2D9),
          ),
          const DTxt(
            'Keep your current zone active',
            x: 38,
            y: 617,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          DTxt(
            'Your current $city zone stays unchanged until support confirms the move.',
            x: 38,
            y: 648,
            w: 330,
            s: 13.5,
            lh: 19,
            c: const Color(0xFF333333),
          ),

          Btn(
            y: 760,
            label: _sending ? 'SENDING…' : 'SEND REQUEST TO SUPPORT',
            onTap: _sending ? null : _request,
          ),
          DTxt(
            'Keep my current location',
            x: 20,
            y: 850,
            w: 372,
            s: 14,
            wt: FontWeight.w700,
            lh: 20,
            align: TextAlign.center,
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
