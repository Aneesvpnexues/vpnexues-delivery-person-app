import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../i18n/tr_text.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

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
  final MapController _mapController = MapController();

  Map<String, dynamic>? _zone;
  int? _km;
  bool _loading = true;
  bool _busy = false;
  String? _loadError;
  int _loadGeneration = 0;

  LatLng? _myLocation;
  double? _myAccuracy;
  bool _locating = false;
  String? _locationNote;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    _load();
    _initLocation();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _mapController.dispose();
    super.dispose();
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
    if (z['hubId'] != null || z['hub_id'] != null) return true;
    return asString(z['hubName'], asString(z['hub_name'])).trim().isNotEmpty;
  }

  LatLng? get _hubLatLng {
    final lat = double.tryParse('${_zone?['lat']}');
    final lng = double.tryParse('${_zone?['lng']}');
    if (lat == null || lng == null) return null;
    if (!lat.isFinite || !lng.isFinite) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    if (lat == 0 && lng == 0) return null;
    return LatLng(lat, lng);
  }

  bool get _canSave =>
      !_loading &&
      !_busy &&
      _loadError == null &&
      _hasHub &&
      _km != null &&
      _allowedRadii.contains(_km);

  double? get _distanceToHubKm {
    final hub = _hubLatLng;
    final me = _myLocation;
    if (hub == null || me == null) return null;
    final meters = const Distance().as(LengthUnit.Meter, hub, me);
    return meters / 1000.0;
  }

  bool? get _isInsideZone {
    final d = _distanceToHubKm;
    final km = _km;
    if (d == null || km == null) return null;
    return d <= km;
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
        throw const FormatException('Unexpected zone response');
      }
      final z = Map<String, dynamic>.from(res);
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
      setState(() {
        _zone = {...z, 'deliveryRadiusKm': selected};
        _km = selected;
        _loading = false;
      });
      _moveToHub();
      return true;
    } on ApiException catch (e) {
      if (!mounted || generation != _loadGeneration) return false;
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

  Future<void> _initLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() => _locationNote = 'Location services are off');
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(
            () => _locationNote = permission == LocationPermission.deniedForever
                ? 'Location permission denied'
                : 'Location permission not granted',
          );
        }
        return;
      }
      await _refreshMyLocation(moveCamera: false);
      _positionSub?.cancel();
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 20,
        ),
      ).listen((pos) {
        if (!mounted) return;
        setState(() {
          _myLocation = LatLng(pos.latitude, pos.longitude);
          _myAccuracy = pos.accuracy;
          _locationNote = null;
        });
      });
    } catch (_) {
      if (mounted) {
        setState(() => _locationNote = 'Could not read your location');
      }
    }
  }

  Future<void> _refreshMyLocation({bool moveCamera = true}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() => _locationNote = 'Turn on location services');
          showToast(context, 'Turn on location services to see your position.');
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          final msg = permission == LocationPermission.deniedForever
              ? 'Location permission is blocked. Enable it in settings.'
              : 'Location permission is needed to show your position.';
          setState(() => _locationNote = 'Location permission denied');
          showToast(context, msg);
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _myLocation = point;
        _myAccuracy = pos.accuracy;
        _locationNote = null;
      });
      if (moveCamera) {
        final targetZoom =
            _mapController.camera.zoom < 14 ? 15.0 : _mapController.camera.zoom;
        _mapController.move(point, targetZoom);
      }
    } catch (_) {
      if (mounted) {
        showToast(context, 'Could not get your current location.');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _moveToHub() {
    final hub = _hubLatLng;
    if (hub == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _mapController.move(hub, _zoomForRadius(_km));
      } catch (_) {
        // Map may not be ready yet; initialCenter handles first render.
      }
    });
  }

  double _zoomForRadius(int? km) {
    switch (km) {
      case null:
        return 13.2;
      case 1:
        return 14.5;
      case 2:
        return 14.0;
      case 3:
        return 13.5;
      case 5:
        return 12.8;
      case 7:
        return 12.3;
      case 10:
        return 11.8;
      default:
        if (km <= 3) return 13.5;
        if (km <= 5) return 12.8;
        if (km <= 8) return 12.2;
        return 11.5;
    }
  }

  void _onRadiusChanged(int km) {
    if (_busy) return;
    setState(() => _km = km);
    final hub = _hubLatLng;
    if (hub != null) {
      try {
        _mapController.move(hub, _zoomForRadius(km));
      } catch (_) {}
    }
    // Save automatically for an effortless experience.
    _save();
  }

  List<String> get _areas {
    final raw = _zone?['areasByRadius'];
    if (raw is Map && _km != null) {
      return stringList(raw['$_km']);
    }
    return const [];
  }

  Future<void> _openHubInMaps() async {
    final hub = _hubLatLng;
    if (!_hasHub || hub == null) {
      showToast(context, 'Hub location is unavailable.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${hub.latitude},${hub.longitude}',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Report launch failures without exposing location data.
    }
    if (mounted) showToast(context, 'Could not open the hub location.');
  }

  String _saveErrorMessage(ApiException e) {
    if (e.status == 403) {
      return 'You are not allowed to change the radius. Check your hub assignment or contact support.';
    }
    return e.message;
  }

  Future<void> _save({bool popOnSuccess = false}) async {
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
      // Silent: radius was already saved.
    }
    if (popOnSuccess && mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final opts = _allowedRadii;
    final w = opts.isEmpty ? 0.0 : 331 / opts.length;
    final areas = _areas;
    final recommended = asInt(_zone?['recommendedRadiusKm']);
    final hubName = asString(_zone?['hubName'], asString(_zone?['hub_name'])).trim();
    final hubTitle = _loading
        ? 'Loading...'
        : _loadError != null
        ? 'Zone unavailable'
        : hubName.isNotEmpty
        ? hubName
        : 'No hub assigned';
    final zoneHint = _loadError != null
        ? _loadError!
        : _loading
        ? 'Checking your hub and delivery radius...'
        : !_hasHub
        ? 'Assign a hub before setting a radius. Change your hub below.'
        : opts.isEmpty
        ? 'No delivery radius options are configured for your hub.'
        : 'Orders are offered only inside your radius. A bigger radius means more orders but longer trips.';

    final inside = _isInsideZone;
    final distanceKm = _distanceToHubKm;
    final statusLabel = distanceKm == null
        ? (_locationNote ?? 'Locating you...')
        : inside == true
        ? '${distanceKm.toStringAsFixed(1)} km away - Inside zone'
        : '${distanceKm.toStringAsFixed(1)} km away - Outside zone';
    final statusBg = distanceKm == null
        ? Colors.white
        : inside == true
        ? const Color(0xFFEAF6EE)
        : const Color(0xFFFFF1EE);
    final statusFg = distanceKm == null
        ? C.ink
        : inside == true
        ? C.green
        : const Color(0xFFB23A2E);
    final statusDot = distanceKm == null
        ? const Color(0xFFB6DC45)
        : inside == true
        ? const Color(0xFF2E9B63)
        : const Color(0xFFE06A5A);

    return DesignCanvas(
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 412,
            height: 330,
            child: _ZoneMap(
              mapController: _mapController,
              hub: _hubLatLng,
              myLocation: _myLocation,
              myAccuracy: _myAccuracy,
              radiusKm: _km,
              hasHub: _hasHub,
              loading: _loading,
            ),
          ),
          // Soft fade so the map blends into the content sheet.
          Positioned(
            left: 0,
            top: 270,
            width: 412,
            height: 60,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      C.bg.withValues(alpha: 0.0),
                      C.bg,
                    ],
                  ),
                ),
              ),
            ),
          ),
          RoundBtn(
            icon: LucideIcons.arrowLeft,
            x: 20,
            y: 48,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          RoundBtn(
            icon: _locating ? LucideIcons.loaderCircle : LucideIcons.locateFixed,
            x: 344,
            y: 48,
            onTap: _locating ? null : () => _refreshMyLocation(moveCamera: true),
          ),
          RoundBtn(
            icon: LucideIcons.store,
            x: 344,
            y: 100,
            onTap: _moveToHub,
          ),
          RoundBtn(
            icon: LucideIcons.externalLink,
            x: 344,
            y: 152,
            onTap: _openHubInMaps,
          ),

          Positioned(
            left: 20,
            top: 282,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Pill(
                  label: _km == null ? 'Radius not set' : '$_km km radius',
                  bg: Colors.white,
                  fg: C.ink,
                  dot: const Color(0xFFB6DC45),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: _StatusPillInline(
                    label: statusLabel,
                    bg: statusBg,
                    fg: statusFg,
                    dot: statusDot,
                  ),
                ),
              ],
            ),
          ),

          const DTxt(
            'MY ZONE',
            x: 20,
            y: 342,
            s: 11,
            wt: FontWeight.w700,
            lh: 15.4,
            c: C.accent,
            ls: 1.2,
          ),
          DTxt(
            hubTitle,
            x: 20,
            y: 357,
            w: 260,
            s: 24,
            wt: FontWeight.w700,
            lh: 33,
            maxLines: 1,
          ),
          if (hubName.isNotEmpty)
            Pill(
              x: 289,
              y: 352,
              w: 103,
              label: 'Your hub',
              bg: pillOk.bg,
              fg: pillOk.fg,
              dot: pillOk.fg,
            ),
          DTxt(zoneHint, x: 20, y: 393, w: 360, s: 13.5, lh: 21, c: C.muted),

          DBox(
            x: 20,
            y: 446,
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
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F7EA),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.mapPinned,
                      size: 18,
                      color: C.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${asString(_zone?['city'], '...')} · Change city / hub',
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
                  const Icon(LucideIcons.chevronRight, size: 18, color: C.muted),
                ],
              ),
            ),
          ),

          DBox(
            x: 20,
            y: 527,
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
            y: 546,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          DTxt(
            _km == null ? '—' : '$_km km',
            x: 275,
            y: 542,
            w: 100,
            s: 20,
            wt: FontWeight.w700,
            lh: 28,
            c: C.accent,
            align: TextAlign.right,
          ),
          DBox(
            x: 36,
            y: 585,
            w: 339,
            h: 56,
            r: 28,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          if (opts.isEmpty)
            DTxt(
              _loading
                  ? 'Loading radius options...'
                  : 'No radius options available',
              x: 36,
              y: 603,
              w: 339,
              s: 12,
              c: C.muted,
              align: TextAlign.center,
            ),
          if (_km != null && opts.contains(_km))
            AnimatedPositioned(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              left: 40 + opts.indexOf(_km!) * w,
              top: 589,
              width: w,
              height: 48,
              child: Container(
                decoration: BoxDecoration(
                  color: C.green,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: C.green.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          for (var i = 0; i < opts.length; i++)
            Positioned(
              left: 40 + i * w,
              top: 589,
              width: w,
              height: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _busy ? null : () => _onRadiusChanged(opts[i]),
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
                ? 'Recommended for this hub: $recommended km. The map updates as you choose.'
                : 'Pick the distance you’re comfortable riding. The map updates live.',
            x: 36,
            y: 653,
            w: 335,
            s: 12,
            lh: 18,
            c: C.muted,
          ),

          DBox(
            x: 20,
            y: 718,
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
            y: 729,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          Positioned(
            left: 36,
            top: 755,
            width: 340,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: areas.isEmpty
                    ? [
                        Text(
                          _loading
                              ? 'Loading areas...'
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
                                color: const Color(0xFFF7FAF4),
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
            y: 814,
            label: _busy ? 'SAVING...' : 'DONE',
            kind: BtnKind.primary,
            onTap: _busy ? null : () => Navigator.of(context).maybePop(),
          ),
          DTxt(
            'Change city or hub',
            x: 20,
            y: 884,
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

class _StatusPillInline extends StatelessWidget {
  const _StatusPillInline({
    required this.label,
    required this.bg,
    required this.fg,
    required this.dot,
  });

  final String label;
  final Color bg;
  final Color fg;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.line),
        boxShadow: sh(4, 10, .05),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoneMap extends StatelessWidget {
  const _ZoneMap({
    required this.mapController,
    required this.hub,
    required this.myLocation,
    required this.myAccuracy,
    required this.radiusKm,
    required this.hasHub,
    required this.loading,
  });

  final MapController mapController;
  final LatLng? hub;
  final LatLng? myLocation;
  final double? myAccuracy;
  final int? radiusKm;
  final bool hasHub;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final hubPoint = hub;
    final myPoint = myLocation;
    final center = hubPoint ?? myPoint ?? const LatLng(20.5937, 78.9629);
    final zoom = hubPoint != null ? _zoomFor(radiusKm) : (myPoint != null ? 14.0 : 5.0);

    final markers = <Marker>[];
    if (hubPoint != null) {
      markers.add(
        Marker(
          point: hubPoint,
          width: 54,
          height: 64,
          alignment: Alignment.topCenter,
          child: const _HubMarker(),
        ),
      );
    }
    if (myPoint != null) {
      markers.add(
        Marker(
          point: myPoint,
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: const _MyLocationMarker(),
        ),
      );
    }

    final accuracy = myAccuracy;
    return Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: zoom,
            minZoom: 4,
            maxZoom: 18,
            backgroundColor: const Color(0xFFDDE7D0),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.vpnexues.partner',
              maxZoom: 19,
            ),
            if (hubPoint != null && radiusKm != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: hubPoint,
                    radius: radiusKm! * 1000.0,
                    useRadiusInMeter: true,
                    color: const Color(0xFF9CC42C).withValues(alpha: 0.18),
                    borderColor: C.green,
                    borderStrokeWidth: 2.2,
                  ),
                ],
              ),
            if (myPoint != null && accuracy != null && accuracy > 0 && accuracy < 500)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: myPoint,
                    radius: accuracy.clamp(20, 200),
                    useRadiusInMeter: true,
                    color: const Color(0xFF2F80ED).withValues(alpha: 0.10),
                    borderColor: const Color(0xFF2F80ED).withValues(alpha: 0.35),
                    borderStrokeWidth: 1,
                  ),
                ],
              ),
            if (markers.isNotEmpty) MarkerLayer(markers: markers),
            const RichAttributionWidget(
              alignment: AttributionAlignment.bottomRight,
              showFlutterMapAttribution: false,
              popupInitialDisplayDuration: Duration.zero,
              attributions: [
                TextSourceAttribution('© OpenStreetMap'),
              ],
            ),
          ],
        ),
        if (hubPoint == null && !loading)
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              margin: const EdgeInsets.symmetric(horizontal: 40),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: C.line),
                boxShadow: sh(8, 20, .08),
              ),
              child: Text(
                hasHub
                    ? 'Hub location is not available yet.\nThe map will show your zone once hub coordinates are set.'
                    : 'No hub assigned yet.\nYour delivery zone will appear here once a hub is set.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: C.ink,
                  height: 1.45,
                ),
              ),
            ),
          ),
        if (loading)
          Positioned(
            left: 16,
            top: 96,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.line),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: C.green),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Loading zone...',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),

      ],
    );
  }

  static double _zoomFor(int? km) {
    switch (km) {
      case null:
        return 13.2;
      case 1:
        return 14.5;
      case 2:
        return 14.0;
      case 3:
        return 13.5;
      case 5:
        return 12.8;
      case 7:
        return 12.3;
      case 10:
        return 11.8;
      default:
        if (km <= 3) return 13.5;
        if (km <= 5) return 12.8;
        if (km <= 8) return 12.2;
        return 11.5;
    }
  }
}

class _HubMarker extends StatelessWidget {
  const _HubMarker();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: C.green,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: C.green.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(LucideIcons.store, color: Colors.white, size: 18),
        ),
        Container(
          width: 3,
          height: 10,
          decoration: BoxDecoration(
            color: C.green,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Container(
          width: 10,
          height: 4,
          decoration: BoxDecoration(
            color: C.green.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
  }
}

class _MyLocationMarker extends StatelessWidget {
  const _MyLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF2F80ED).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
        ),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF2F80ED),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2F80ED).withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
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
  static const _majorCityNames = <String>[
    'Mumbai',
    'New Delhi',
    'Bengaluru',
    'Hyderabad',
    'Chennai',
    'Kolkata',
    'Pune',
    'Ahmedabad',
    'Jaipur',
    'Kochi',
  ];

  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _hubs = [];
  int? _cityId;
  String? _hubId;
  bool _loading = true;
  bool _hubsLoading = false;
  bool _hubsFailed = false;
  bool _saving = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final city = widget.state.partner?['city'];
    _cityId = city is Map ? asInt(city['id']) : null;
    final hub = widget.state.partner?['hub'];
    _hubId = hub is Map ? asString(hub['id']) : null;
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
      showToast(context, e is ApiException ? e.message : 'Could not load cities');
    }
  }

  Future<void> _loadHubs(int cityId) async {
    final previousHubId = _hubId;
    setState(() {
      _hubsLoading = true;
      _hubsFailed = false;
      _hubs = [];
      _hubId = null;
    });
    try {
      final res = await widget.state.api.get('/v1/cities/$cityId/hubs');
      if (!mounted || _cityId != cityId) return;
      final hubs = mapList(res);
      setState(() {
        _hubs = hubs;
        _hubsLoading = false;
        // Keep current selection if it belongs to this city; otherwise auto-select.
        final stillValid = previousHubId != null && hubs.any((h) => asString(h['id']) == previousHubId);
        if (stillValid) {
          _hubId = previousHubId;
        } else if (hubs.length == 1) {
          _hubId = asString(hubs.first['id']);
        }
      });
    } catch (_) {
      if (!mounted || _cityId != cityId) return;
      setState(() {
        _hubsLoading = false;
        _hubsFailed = true;
      });
    }
  }

  List<Map<String, dynamic>> get _visibleCities {
    final q = _query.trim().toLowerCase();
    final list = _cities.where((c) {
      if (q.isEmpty) return true;
      final name = asString(c['name']).toLowerCase();
      final state = asString(c['state']).toLowerCase();
      return name.contains(q) || state.contains(q);
    }).toList();
    // Major cities first, then alphabetical.
    final major = <Map<String, dynamic>>[];
    final rest = <Map<String, dynamic>>[];
    for (final c in list) {
      final name = asString(c['name']);
      if (_majorCityNames.any((m) => m.toLowerCase() == name.toLowerCase())) {
        major.add(c);
      } else {
        rest.add(c);
      }
    }
    major.sort((a, b) {
      final ai = _majorCityNames.indexWhere((m) => m.toLowerCase() == asString(a['name']).toLowerCase());
      final bi = _majorCityNames.indexWhere((m) => m.toLowerCase() == asString(b['name']).toLowerCase());
      return ai.compareTo(bi);
    });
    rest.sort((a, b) => asString(a['name']).compareTo(asString(b['name'])));
    return [...major, ...rest];
  }

  Future<void> _switchZone() async {
    if (_saving) return;
    if (_cityId == null) {
      showToast(context, 'Please select a city.');
      return;
    }
    if (_hubsLoading) {
      showToast(context, 'Please wait, loading hubs...');
      return;
    }
    if (_hubsFailed) {
      showToast(context, 'Could not load hubs. Please try again.');
      return;
    }
    if (_hubs.isEmpty) {
      showToast(context, 'No hubs are available for this city yet.');
      return;
    }
    if (_hubId == null || _hubId!.isEmpty) {
      showToast(context, 'Please select a hub.');
      return;
    }
    // Ensure selected hub belongs to the loaded list.
    final hubOk = _hubs.any((h) => asString(h['id']) == _hubId);
    if (!hubOk) {
      showToast(context, 'Please select a valid hub.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.state.api.post(
        '/v1/me/zone/change-request',
        body: {
          'cityId': _cityId,
          'hubId': _hubId,
        },
      );
      // Refresh profile so the new zone is reflected everywhere.
      try {
        await widget.state.loadMe();
      } catch (_) {}
      if (!mounted) return;
      showToast(context, 'Zone updated successfully.');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      showToast(context, e is ApiException ? e.message : 'Could not update zone');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.partner ?? {};
    final city = asString(nestedMap(me['city'])['name']);
    final hub = asString(nestedMap(me['hub'])['name']);
    final visible = _visibleCities;
    final selectedHub = _hubs.where((h) => asString(h['id']) == _hubId).toList();
    final hubTitle = _hubsLoading
        ? 'Loading hubs...'
        : _hubsFailed
            ? 'Could not load hubs'
            : selectedHub.isNotEmpty
                ? asString(selectedHub.first['name'])
                : _hubs.isNotEmpty
                    ? 'Select a hub'
                    : _cityId == null
                        ? 'Select a city first'
                        : 'No hubs available for this city';

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          const BackBar(title: 'Change city or hub'),
          const DTxt(
            'Switch your delivery zone',
            x: 20,
            y: 112,
            s: 22,
            wt: FontWeight.w700,
            lh: 30,
          ),
          DTxt(
            'Current: ${city.isEmpty ? 'Not set' : city}${hub.isNotEmpty ? ' - $hub' : ''}',
            x: 20,
            y: 146,
            w: 372,
            s: 13,
            lh: 18.2,
            c: C.muted,
            maxLines: 1,
          ),

          // Search box
          DBox(
            x: 20,
            y: 176,
            w: 372,
            h: 46,
            r: 14,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          Positioned(
            left: 34,
            top: 188,
            child: Icon(LucideIcons.search, size: 18, color: C.muted),
          ),
          Positioned(
            left: 60,
            top: 176,
            width: 316,
            height: 46,
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr(context, 'Search city or state'),
                hintStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  color: C.muted,
                ),
                border: InputBorder.none,
              ),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: C.ink,
              ),
            ),
          ),

          const DTxt(
            'Major cities',
            x: 20,
            y: 234,
            s: 12,
            wt: FontWeight.w700,
            lh: 16,
            c: C.muted,
          ),

          // City list
          Positioned(
            left: 20,
            top: 254,
            width: 372,
            height: 250,
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: C.green))
                : visible.isEmpty
                    ? const Center(
                        child: Text(
                          'No cities found.',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: C.muted),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final c = visible[i];
                          final id = asInt(c['id']);
                          final selected = id == _cityId;
                          final name = asString(c['name']);
                          final stateName = asString(c['state']);
                          return GestureDetector(
                            onTap: () {
                              setState(() => _cityId = id);
                              _loadHubs(id);
                            },
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: selected ? C.green : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: selected ? null : Border.all(color: C.line),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      stateName.isNotEmpty ? '$name, $stateName' : name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: selected ? Colors.white : C.ink,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    const Icon(Icons.check_circle, size: 18, color: Colors.white),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Hub card
          DBox(
            x: 20,
            y: 520,
            w: 372,
            h: 150,
            r: 22,
            bg: Colors.white,
            border: Border.all(color: C.line),
          ),
          const DTxt(
            'Delivery hub',
            x: 38,
            y: 536,
            s: 15,
            wt: FontWeight.w700,
            lh: 21,
          ),
          DTxt(
            hubTitle,
            x: 38,
            y: 562,
            w: 336,
            s: 15,
            wt: FontWeight.w600,
            lh: 22,
            maxLines: 1,
            c: selectedHub.isNotEmpty ? C.ink : C.muted,
          ),
          if (_hubs.isNotEmpty)
            Positioned(
              left: 38,
              top: 592,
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
                          onTap: () => setState(() => _hubId = asString(h['id'])),
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: asString(h['id']) == _hubId ? C.green : Colors.white,
                              border: asString(h['id']) == _hubId ? null : Border.all(color: C.line),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              asString(h['name'], 'Hub'),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: asString(h['id']) == _hubId ? Colors.white : C.ink,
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
                ? 'Could not load hubs. Check your connection and try again.'
                : 'Select a city and hub, then tap "Switch zone" to apply the change.',
            x: 38,
            y: 632,
            w: 336,
            s: 12,
            lh: 18,
            c: C.muted,
          ),

          DBox(
            x: 20,
            y: 686,
            w: 372,
            h: 72,
            r: 18,
            bg: const Color(0xFFEAF2D9),
          ),
          DTxt(
            'Your zone will be updated right away after switching.',
            x: 38,
            y: 706,
            w: 336,
            s: 13,
            lh: 19,
            c: const Color(0xFF333333),
          ),

          Btn(
            y: 784,
            label: _saving ? 'SWITCHING...' : 'SWITCH ZONE',
            onTap: _saving ? null : _switchZone,
          ),
          DTxt(
            'Keep my current zone',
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
