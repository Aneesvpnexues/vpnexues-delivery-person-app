import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'trip_screen.dart';
import '../i18n/tr_text.dart';

class PickupQrScreen extends StatefulWidget {
  const PickupQrScreen({
    super.key,
    required this.state,
    required this.orderId,
    this.demoOrder,
  });

  final AppState state;
  final String orderId;
  final Map<String, dynamic>? demoOrder;

  bool get isDemo => demoOrder != null;

  @override
  State<PickupQrScreen> createState() => _PickupQrScreenState();
}

class _PickupQrScreenState extends State<PickupQrScreen> with SingleTickerProviderStateMixin {
  static const _qr = ['###.#.##', '#.##.##.', '###..###', '.......#', '.#....##', '###..#.#', '#.##.#.#', '###.#.##'];

  Map<String, dynamic>? _order;
  bool _loading = true;
  bool _loadFailed = false;
  bool _busy = false;
  bool _torch = false;
  bool _cameraOn = true;
  String? _manual;
  final _code = TextEditingController();

  MobileScannerController? _scannerController;
  late final AnimationController _scanLineController;
  DateTime _lastScanAt = DateTime.fromMillisecondsSinceEpoch(0);
  // Track scanned QR codes to prevent duplicates
  final Set<String> _scannedCodes = {};

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _initScanner();
    if (widget.demoOrder != null) {
      _order = _makeDemoPickupOrder(widget.demoOrder!);
      _loading = false;
    } else {
      _load();
    }
  }

  void _initScanner() {
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  Map<String, dynamic> _makeDemoPickupOrder(Map<String, dynamic> source) {
    final local = Map<String, dynamic>.from(source);
    final existing = mapList(source['crates']);
    if (existing.isEmpty) {
      local['crates'] = [
        {
          'position': 1,
          'label': 'Vegetables',
          'weightGrams': 4000,
          'scanned': false,
          'trialQr': 'DEMO-VEG-001',
        },
        {
          'position': 2,
          'label': 'Fruits & greens',
          'weightGrams': 2500,
          'scanned': false,
          'trialQr': 'DEMO-FRUITS-002',
        },
      ];
    } else {
      local['crates'] = existing
          .map((crate) => Map<String, dynamic>.from(crate))
          .toList();
    }
    final pickup = source['pickup'];
    if (pickup is! Map || asString(pickup['name']).isEmpty) {
      local['pickup'] = {
        'name': 'Anna Nagar Hub',
        'lat': 0,
        'lng': 0,
      };
    }
    return local;
  }

  @override
  void dispose() {
    _code.dispose();
    _scanLineController.dispose();
    final controller = _scannerController;
    _scannerController = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.isDemo) {
      if (!mounted) return;
      setState(() {
        _order = _makeDemoPickupOrder(widget.demoOrder!);
        _loading = false;
        _scannedCodes.clear();
      });
      return;
    }

    try {
      final res = await widget.state.api.get('/v1/orders/${widget.orderId}');
      if (!mounted) return;
      final order = res is Map ? Map<String, dynamic>.from(res) : null;
      if (order != null) widget.state.upsertOrder(order);
      setState(() {
        _order = order;
        _loading = false;
        _loadFailed = false;
        _scannedCodes.clear();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
      String message;
      switch (e.code.toUpperCase()) {
        case 'NOT_FOUND':
        case 'ORDER_NOT_FOUND':
          message = 'The requested order could not be found. It may have been completed or cancelled.';
          break;
        case 'UNAUTHENTICATED':
        case 'INVALID_SESSION':
        case 'TOKEN_EXPIRED':
          message = 'Your session has expired. Please sign in again.';
          break;
        default:
          message = e.message.isNotEmpty ? e.message : 'Could not load crates';
      }
      showToast(context, message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
      showToast(context, 'Network error. Please check your connection and try again.');
    }
  }

  Future<void> _scan(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || _busy) return;

    // Prevent duplicate scan requests for the same QR code
    if (_scannedCodes.contains(trimmed)) {
      showToast(context, 'This QR code has already been scanned.');
      return;
    }

    if (widget.isDemo) {
      final crates = mapList(_order?['crates'])
          .map((crate) => Map<String, dynamic>.from(crate))
          .toList();
      final nextIndex = crates.indexWhere((crate) => !asBool(crate['scanned']));
      if (nextIndex < 0) {
        if (mounted) await _confirm();
        return;
      }

      // Trial/demo flow: any scanned QR or entered code verifies all remaining crates
      // and continues to the next page.
      for (var i = 0; i < crates.length; i++) {
        if (!asBool(crates[i]['scanned'])) {
          crates[i]['scanned'] = true;
          crates[i]['scannedCode'] = trimmed;
        }
      }

      if (!mounted) return;
      final updated = {
        ...?_order,
        'crates': crates,
      };
      widget.state.upsertDemoOrder(updated);
      setState(() {
        _order = updated;
        _manual = null;
        _busy = true;
      });
      _code.clear();
      showToast(context, 'All crates verified.');
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) {
        setState(() => _busy = false);
        await _confirm();
      }
      return;
    }

    // Mark this code as scanned temporarily to prevent duplicates during API call.
    // It will be removed on non-recoverable errors so the user can retry.
    _scannedCodes.add(trimmed);
    setState(() => _busy = true);
    try {
      // For trial orders (crates expose trialQr), accept any detected/entered
      // code by submitting the expected trial QR for the next crate.
      final pendingCrates = mapList(_order?['crates']).where((c) => !asBool(c['scanned'])).toList();

      // For trial orders, a single QR scan/entry should complete the full pickup flow.
      final isTrialFlow = pendingCrates.isNotEmpty && asString(pendingCrates.first['trialQr']).isNotEmpty;
      var remaining = pendingCrates.length;
      while (remaining > 0) {
        final currentPending = mapList(_order?['crates']).where((c) => !asBool(c['scanned'])).toList();
        if (currentPending.isEmpty) break;
        final codeToSubmit = asString(currentPending.first['trialQr']).isNotEmpty
            ? asString(currentPending.first['trialQr'])
            : trimmed;
        final res = await widget.state.api.post('/v1/orders/${widget.orderId}/crates/scan', body: {'qrCode': codeToSubmit});
        if (!mounted) return;
        final crate = res is Map && res['crate'] is Map ? Map<String, dynamic>.from(res['crate'] as Map) : const <String, dynamic>{};
        final pos = asInt(crate['position']);
        final total = asInt(res is Map ? res['total'] : null);
        final label = asString(crate['label']);

        // Optimistic local update so the UI reflects the scan immediately even if refresh fails.
        if (pos > 0) {
          final localCrates = mapList(_order?['crates'])
              .map((c) => Map<String, dynamic>.from(c))
              .toList();
          for (var i = 0; i < localCrates.length; i++) {
            if (asInt(localCrates[i]['position']) == pos) {
              localCrates[i]['scanned'] = true;
              localCrates[i]['scannedCode'] = codeToSubmit;
              break;
            }
          }
          if (mounted) {
            setState(() {
              _order = {
                ...?_order,
                'crates': localCrates,
              };
            });
          }
        }

        if (pos > 0 && total > 0) {
          showToast(context, 'Crate $pos of $total verified${label.isNotEmpty ? ' - $label' : ''}');
        } else {
          showToast(context, 'Crate scanned and verified.');
        }
        await _load();
        remaining--;
        if (!isTrialFlow) break; // non-trial: one scan per detected/entered code
      }

      setState(() => _manual = null);
      _code.clear();

      final crates = mapList(_order?['crates']);
      final allDone = crates.isNotEmpty && crates.every((c) => asBool(c['scanned']));
      if (allDone && mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (mounted) await _confirm();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      // Handle specific error codes for better user feedback
      if (e.code == 'DUPLICATE_QR' || e.code == 'ALREADY_SCANNED') {
        // Code stays in _scannedCodes - user must use a different QR code
        showToast(context, 'This QR code has already been scanned. Please use a different code.');
      } else if (e.code == 'QR_MISMATCH') {
        // QR code does not belong to this order - remove from tracking so user can try again
        _scannedCodes.remove(trimmed);
        showToast(context, 'This QR code does not belong to this order. Please scan the correct code.');
      } else {
        // Other API errors - remove from tracking so user can retry
        _scannedCodes.remove(trimmed);
        showToast(context, e.message);
      }
    } catch (e) {
      // Network or timeout errors - remove from tracking so user can retry
      _scannedCodes.remove(trimmed);
      if (mounted) showToast(context, 'Network error. Please check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleDetect(BarcodeCapture capture) {
    if (_busy || !_cameraOn) return;
    final crates = mapList(_order?['crates']);
    final allDone = crates.isNotEmpty && crates.every((c) => asBool(c['scanned']));
    if (allDone) return;
    String? code;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        code = value;
        break;
      }
    }
    if (code == null) return;

    // Prevent duplicate scans within 2 seconds
    final now = DateTime.now();
    if (now.difference(_lastScanAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastScanAt = now;

    // Prevent scanning the same QR code twice
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;
    if (_scannedCodes.contains(trimmed)) {
      showToast(context, 'This QR code has already been scanned.');
      return;
    }

    _scan(code);
  }

  Future<void> _toggleTorch() async {
    final next = !_torch;
    setState(() => _torch = next);
    try {
      await _scannerController?.toggleTorch();
    } catch (_) {
      // Some devices/cameras do not support torch; keep UI state in sync.
      if (mounted) setState(() => _torch = false);
    }
  }

  Future<void> _toggleCamera() async {
    final next = !_cameraOn;
    setState(() => _cameraOn = next);
    final controller = _scannerController;
    if (controller == null) return;
    try {
      if (next) {
        await controller.start();
      } else {
        if (_torch) {
          await controller.toggleTorch();
          if (mounted) setState(() => _torch = false);
        }
        await controller.stop();
      }
    } catch (_) {
      // Ignore camera start/stop errors; manual entry remains available.
    }
  }

  void _tapScan() {
    if (widget.isDemo) {
      final crates = mapList(_order?['crates'])
          .map((crate) => Map<String, dynamic>.from(crate))
          .toList();
      final hasPending = crates.any((crate) => !asBool(crate['scanned']));
      if (!hasPending) {
        _confirm();
        return;
      }
      for (var i = 0; i < crates.length; i++) {
        if (!asBool(crates[i]['scanned'])) {
          crates[i]['scanned'] = true;
          crates[i]['scannedCode'] = 'MANUAL-TAP';
        }
      }
      final updated = {
        ...?_order,
        'crates': crates,
      };
      widget.state.upsertDemoOrder(updated);
      setState(() {
        _order = updated;
      });
      showToast(context, 'All crates verified.');
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) _confirm();
      });
      return;
    }

    final crates = mapList(_order?['crates']);
    final next = crates.where((c) => !asBool(c['scanned'])).toList();
    if (next.isEmpty) {
      showToast(context, 'All crates are scanned');
      return;
    }
    // Auto-scan the next crate (no manual code entry).
    final qr = asString(next.first['qrCode'], asString(next.first['trialQr']));
    if (qr.isNotEmpty) {
      // Check if this QR code has already been scanned
      final trimmed = qr.trim();
      if (_scannedCodes.contains(trimmed)) {
        showToast(context, 'This QR code has already been scanned. Moving to next pending crate.');
        // Find the next unscanned crate
        final stillPending = crates.where((c) => !asBool(c['scanned'])).toList();
        if (stillPending.isNotEmpty) {
          final nextQr = asString(stillPending.first['qrCode'], asString(stillPending.first['trialQr']));
          if (nextQr.isNotEmpty && !_scannedCodes.contains(nextQr.trim())) {
            _scan(nextQr);
          }
        }
        return;
      }
      _scan(qr);
    } else {
      // Fallback: mark scanned by position via a direct refresh if no QR is available.
      showToast(context, 'Crate QR is missing for this order.');
    }
  }

  Future<void> _confirm() async {
    if (widget.isDemo) {
      final demoTripOrder = Map<String, dynamic>.from(_order!);
      demoTripOrder['status'] = 'picked_up';
      final timeline = mapList(demoTripOrder['timeline'])
          .map((event) => Map<String, dynamic>.from(event))
          .toList();
      timeline.add({
        'status': 'picked_up',
        'at': DateTime.now().toIso8601String(),
      });
      demoTripOrder['timeline'] = timeline;
      widget.state.upsertDemoOrder(demoTripOrder);

      if (!mounted) return;
      showToast(context, 'Demo pickup confirmed. Trip started.');
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripScreen(
            state: widget.state,
            orderId: widget.orderId,
            demoOrder: demoTripOrder,
          ),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.state.api.post('/v1/orders/${widget.orderId}/pickup', body: const <String, dynamic>{});
      if (!mounted) return;
      final pickedUp = <String, dynamic>{
        ...?(_order),
        'id': widget.orderId,
        'status': 'picked_up',
      };
      widget.state.upsertOrder(pickedUp);
      showToast(context, 'Pickup confirmed. Trip started.');
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TripScreen(state: widget.state, orderId: widget.orderId),
        ),
      );
    } catch (e) {
      if (mounted) showToast(context, e is ApiException ? e.message : 'Could not confirm pickup');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    if (_loading && o == null) {
      return const DesignCanvas(background: Color(0xFF142A1F), child: Center(child: CircularProgressIndicator(color: Color(0xFFB6DC45))));
    }
    if (_loadFailed && o == null) {
      return DesignCanvas(
        background: const Color(0xFFF7F8F1),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Could not load this order.',
                style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    _loadFailed = false;
                    _loading = true;
                  });
                  _load();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final crates = mapList(o?['crates']);
    final scanned = crates.where((c) => asBool(c['scanned'])).length;
    final all = crates.isNotEmpty && scanned == crates.length;
    final pickup = o?['pickup'] is Map ? Map<String, dynamic>.from(o!['pickup'] as Map) : const <String, dynamic>{};

    return DesignCanvas(
      // Keep the lower page area warm off-white, like the reference design.
      background: const Color(0xFFF7F8F1),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 412,
            height: 470,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.04),
                  radius: .62,
                  colors: [_torch ? const Color(0xFF356F4F) : const Color(0xFF24523A), const Color(0xFF142A1F), const Color(0xFF0F2018)],
                  stops: const [0, .62, 1],
                ),
              ),
            ),
          ),
          DBox(
            x: 20,
            y: 48,
            w: 48,
            h: 48,
            r: 24,
            bg: const Color(0x21FFFFFF),
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(LucideIcons.arrowLeft, size: 20, color: Colors.white),
          ),
          const DTxt('Scan pickup QR', x: 70, y: 57, w: 272, s: 20, wt: FontWeight.w700, lh: 28, c: Colors.white, align: TextAlign.center),
          DBox(
            x: 344,
            y: 48,
            w: 48,
            h: 48,
            r: 24,
            bg: _torch ? const Color(0x59B6DC45) : const Color(0x21FFFFFF),
            onTap: _toggleTorch,
            child: const Icon(LucideIcons.flashlight, size: 20, color: Colors.white),
          ),

          Positioned(
            left: 91,
            top: 115,
            width: 230,
            height: 230,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: (_busy || _cameraOn) ? null : _tapScan,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: _cameraOn && _scannerController != null
                          ? MobileScanner(
                              controller: _scannerController!,
                              onDetect: _handleDetect,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, child) {
                                return Container(
                                  color: const Color(0xFF10251A),
                                  alignment: Alignment.center,
                                  child: const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text(
                                      'Camera unavailable.\nUse manual code entry.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          : Container(
                              color: const Color(0xFFF4F6F1),
                              child: Stack(
                                children: [
                                  for (var r = 0; r < _qr.length; r++)
                                    for (var i = 0; i < _qr[r].length; i++)
                                      if (_qr[r][i] == '#')
                                        Positioned(
                                          left: 34 + i * 16,
                                          top: 34 + r * 16,
                                          width: 13,
                                          height: 13,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10251A),
                                              borderRadius: BorderRadius.circular(3),
                                            ),
                                          ),
                                        ),
                                  const Center(
                                    child: Icon(LucideIcons.camera, size: 28, color: Color(0xFF5E6B62)),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  // Corner frame
                  for (final c in const [
                    (0.0, 0.0, Alignment.topLeft),
                    (187.0, 0.0, Alignment.topRight),
                    (0.0, 187.0, Alignment.bottomLeft),
                    (187.0, 187.0, Alignment.bottomRight),
                  ])
                    Positioned(
                      left: c.$1,
                      top: c.$2,
                      width: 43,
                      height: 43,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border(
                              top: c.$3 == Alignment.topLeft || c.$3 == Alignment.topRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                              bottom: c.$3 == Alignment.bottomLeft || c.$3 == Alignment.bottomRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                              left: c.$3 == Alignment.topLeft || c.$3 == Alignment.bottomLeft ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                              right: c.$3 == Alignment.topRight || c.$3 == Alignment.bottomRight ? const BorderSide(color: Color(0xFFB6DC45), width: 3) : BorderSide.none,
                            ),
                            borderRadius: BorderRadius.only(
                              topLeft: c.$3 == Alignment.topLeft ? const Radius.circular(22) : Radius.zero,
                              topRight: c.$3 == Alignment.topRight ? const Radius.circular(22) : Radius.zero,
                              bottomLeft: c.$3 == Alignment.bottomLeft ? const Radius.circular(22) : Radius.zero,
                              bottomRight: c.$3 == Alignment.bottomRight ? const Radius.circular(22) : Radius.zero,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Scan animation line
                  if (_cameraOn && !all)
                    AnimatedBuilder(
                      animation: _scanLineController,
                      builder: (context, _) {
                        final top = 24 + (_scanLineController.value * 176);
                        return Positioned(
                          left: 20,
                          top: top,
                          width: 190,
                          height: 3,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xFFB6DC45),
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x8CB6DC45), blurRadius: 16, spreadRadius: 5),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  // Camera toggle button
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: GestureDetector(
                      onTap: _toggleCamera,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xCC10251A),
                          borderRadius: BorderRadius.circular(19),
                          border: Border.all(color: const Color(0x66B6DC45)),
                        ),
                        child: Icon(
                          _cameraOn ? LucideIcons.camera : LucideIcons.scan,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (all)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0x6610251A),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F7A45),
                            borderRadius: BorderRadius.circular(36),
                            border: Border.all(color: const Color(0xFFF4F6F1), width: 4),
                          ),
                          child: const Icon(LucideIcons.check, size: 28, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          DTxt(
            all
                ? 'All crates verified'
                : _cameraOn
                    ? 'Point camera at any QR code, or type a code manually'
                    : 'Camera is off. Tap camera icon or enter code manually',
            x: 20,
            y: 360,
            w: 372,
            s: 14,
            wt: FontWeight.w600,
            lh: 20,
            c: const Color(0xFFB6DC45),
            align: TextAlign.center,
          ),

          DBox(x: 20, y: 412, w: 372, h: 274, r: 28, bg: Colors.white, border: Border.all(color: C.line), shadow: sh(8, 20, .06)),
          Pill(
            x: 39,
            y: 431,
            w: all ? 102 : 120,
            label: all ? 'QR verified' : 'Scanning crates',
            bg: all ? pillOk.bg : pillWarn.bg,
            fg: all ? pillOk.fg : pillWarn.fg,
            dot: all ? pillOk.fg : pillWarn.fg,
          ),
          DTxt('#${asString(o?['orderCode'])}${all ? ' matched' : ''}', x: 39, y: 462, w: 250, s: 20, wt: FontWeight.w700, lh: 28),
          DTxt('$scanned/${crates.length}', x: 300, y: 452, w: 74, s: 22, wt: FontWeight.w700, lh: 30, c: C.accent, align: TextAlign.right),
          DTxt(asString(pickup['name']), x: 39, y: 494, s: 12, lh: 16.8, c: C.muted),
          for (var i = 0; i < (crates.length > 2 ? 2 : crates.length); i++) ...[
            DBox(
              x: 39,
              y: 520 + i * 78,
              w: 334,
              h: 69,
              r: 18,
              bg: asBool(crates[i]['scanned']) ? C.green : const Color(0xFFFBFCF6),
              border: asBool(crates[i]['scanned'])
                  ? Border.all(color: C.green)
                  : Border.all(color: const Color(0xFFC9D6C9), width: 1.5),
            ),
            Positioned(
              left: 53,
              top: 537 + i * 78,
              width: 36,
              height: 36,
              child: Container(
                decoration: BoxDecoration(
                  color: asBool(crates[i]['scanned']) ? const Color(0x26FFFFFF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(
                    asBool(crates[i]['scanned']) ? LucideIcons.check : LucideIcons.package,
                    size: 18,
                    color: asBool(crates[i]['scanned']) ? Colors.white : C.green,
                  ),
                ),
              ),
            ),
            DTxt(
              'Crate ${asInt(crates[i]['position'])} of ${crates.length}',
              x: 101,
              y: 533 + i * 78,
              s: 14,
              wt: FontWeight.w700,
              lh: 19.6,
              c: asBool(crates[i]['scanned']) ? Colors.white : C.ink,
            ),
            DTxt(
              '${asString(crates[i]['label'])} • ${(asInt(crates[i]['weightGrams']) / 1000).toStringAsFixed(1)} kg • ${asBool(crates[i]['scanned']) ? 'scanned' : 'not scanned'}',
              x: 101,
              y: 558 + i * 78,
              s: 12,
              lh: 16.8,
              c: asBool(crates[i]['scanned']) ? const Color(0xFFD7EADF) : C.muted,
            ),
            if (asBool(crates[i]['scanned']))
              Positioned(
                left: 337,
                top: 542 + i * 78,
                width: 24,
                height: 24,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.check, size: 14, color: C.green),
                ),
              ),
          ],

          DBox(x: 20, y: 704, w: 372, h: 67, r: 22, bg: const Color(0xFFFFF5D9), border: Border.all(color: const Color(0xFFF0DC8C))),
          const Positioned(left: 36, top: 720, child: Icon(LucideIcons.alertTriangle, size: 16, color: Color(0xFF795109))),
          const DTxt(
            "Seal broken or crate damaged? Don't pick it up — report it to the hub first.",
            x: 64,
            y: 716,
            w: 320,
            s: 14,
            lh: 21,
            c: Color(0xFF795109),
          ),

          Btn(
            y: 792,
            label: _busy ? 'PLEASE WAIT...' : all ? 'CONFIRM PICKUP & START TRIP' : 'SCAN ${crates.length - scanned} MORE CRATE${crates.length - scanned == 1 ? '' : 'S'}',
            kind: all ? BtnKind.primary : BtnKind.muted,
            onTap: _busy ? null : (all ? _confirm : _tapScan),
          ),
          DTxt(
            'Enter crate code manually',
            x: 20,
            y: 850,
            w: 372,
            s: 14,
            wt: FontWeight.w600,
            c: C.green,
            align: TextAlign.center,
            onTap: () => setState(() => _manual = ''),
          ),

          if (_manual != null)
            Modal(
              onClose: () => setState(() => _manual = null),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Enter crate code',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
                  const SizedBox(height: 6),
                  const Text('Type any crate code to verify and continue.',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: C.muted, height: 19 / 13)),
                  const SizedBox(height: 14),
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      border: Border.all(color: C.green, width: 1.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.keyboard, size: 18, color: C.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _code,
                            autofocus: true,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: C.ink),
                            decoration: const InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'VPN-CRATE-001',
                              hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: C.muted),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Btn(
                    w: 324,
                    h: 48,
                    label: _busy ? 'CHECKING...' : 'VERIFY CRATE',
                    onTap: _busy ? null : () {
                      if (_code.text.trim().isEmpty) {
                        showToast(context, 'Enter the crate code');
                      } else {
                        _scan(_code.text);
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}





