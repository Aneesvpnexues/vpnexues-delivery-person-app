import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/document_status.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'document_upload_screen.dart';
import 'verification_dashboard_screen.dart';
import '../i18n/tr_text.dart';

class DocsScreen extends StatefulWidget {
  const DocsScreen({super.key, required this.state});

  final AppState state;

  static (String, Color, Color) pillFor(Map<String, dynamic>? d) {
    if (d == null) return ('Not added', pillBad.bg, pillBad.fg);

    final status = asString(d['status']);
    if (status == 'uploaded') return ('Uploaded', pillInfo.bg, pillInfo.fg);

    if (status == 'verified') {
      return asBool(d['expiringSoon'])
          ? ('Expiring', pillWarn.bg, pillWarn.fg)
          : ('Verified', pillOk.bg, pillOk.fg);
    }

    if (status == 'in_review') {
      return ('In review', pillInfo.bg, pillInfo.fg);
    }

    if (status == 'rejected') {
      return ('Re-upload', pillBad.bg, pillBad.fg);
    }

    if (status == 'expired') {
      return ('Expired', pillBad.bg, pillBad.fg);
    }

    return ('Pending', pillWarn.bg, pillWarn.fg);
  }

  static String subFor(Map<String, dynamic>? d) {
    if (d == null) return 'Tap to upload';

    // Frontend-only selections carry the picked file name instead of a
    // backend submission timestamp.
    if (asString(d['fileName']).isNotEmpty) return asString(d['fileName']);

    if (asString(d['rejectionReason']).isNotEmpty) {
      return asString(d['rejectionReason']);
    }

    if (d['validUntil'] != null) {
      final v = parseDate(d['validUntil']);
      return '${asString(d['status']) == 'expired' ? 'Expired' : 'Valid till'} ${v == null ? '' : _mon(v)}';
    }

    if (asString(d['numberMasked']).isNotEmpty) {
      return asString(d['numberMasked']);
    }

    return 'Submitted ${dateOnly(d['submittedAt'])}';
  }

  static String _mon(DateTime d) =>
      '${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';

  @override
  State<DocsScreen> createState() => _DocsScreenState();
}

class _DocsScreenState extends State<DocsScreen> {
  static const _grid = [
    ('aadhaar', 0),
    ('pan', 0),
    ('driving_licence', 1),
    ('vehicle_rc', 1),
    ('vehicle_insurance', 2),
    ('police_verification', 0),
    ('pucc', 2),
    ('selfie', 0),
  ];

  static const _vehicleDocTypes = {
    'driving_licence',
    'vehicle_rc',
    'vehicle_insurance',
    'pucc',
  };

  List<(String, int)> get _visibleGrid => widget.state.isBicycleVehicle
      ? _grid.where((e) => !_vehicleDocTypes.contains(e.$1)).toList()
      : _grid;

  static const _thumbs = [
    [Color(0xFFE6F1CF), Color(0xFFD5E6B4)],
    [Color(0xFFE0EFF5), Color(0xFFC2E1EC)],
    [Color(0xFFFFF2BB), Color(0xFFFDE492)],
  ];

  DocumentStatus? _data;
  bool _loading = true;
  bool _inFlight = false;
  bool _reloadAfterChange = false;
  String? _error;
  int _loadGeneration = 0;
  late int _session;

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    widget.state.addListener(_onDocumentsChanged);
    _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onDocumentsChanged);
    super.dispose();
  }

  void _onDocumentsChanged() {
    if (!mounted) return;
    if (_session != widget.state.sessionRevision) {
      _session = widget.state.sessionRevision;
      _loadGeneration++;
      setState(() {
        _data = null;
        _error = null;
        _loading = false;
      });
      if (widget.state.loggedIn) {
        if (_inFlight) {
          _reloadAfterChange = true;
        } else {
          unawaited(_load());
        }
      }
      return;
    }
    setState(() {});
  }

  Future<void> _load({bool afterChange = false}) async {
    if (_inFlight) {
      if (afterChange) _reloadAfterChange = true;
      return;
    }
    _inFlight = true;
    final generation = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await widget.state.loadDocumentStatus();
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _data = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      if (e is ApiException && e.code == 'DOCUMENTS_CHANGED') {
        _reloadAfterChange = true;
        return;
      }
      setState(() {
        _loading = false;
        _error = _documentError(e);
      });
    } finally {
      _inFlight = false;
      if (mounted && _reloadAfterChange) {
        _reloadAfterChange = false;
        if (widget.state.loggedIn) unawaited(_load());
      }
    }
  }

  static String _documentError(Object error) {
    if (error is! ApiException) {
      return 'Could not read the document status response.';
    }
    if (error.code == 'INVALID_DOCUMENT_RESPONSE') {
      return 'The server returned an unexpected document status response.';
    }
    if (error.code == 'SESSION_CHANGED' || error.status == 401) {
      return 'Your session expired. Sign in again to continue.';
    }
    if (error.status == 403) {
      return 'Your account could not access document status (HTTP 403).';
    }
    if (error.status == 404) {
      return 'The document status endpoint was not found (HTTP 404).';
    }
    if (error.code == 'TIMEOUT') {
      return 'The document request timed out. Check your connection.';
    }
    if (error.status == 0) return 'Could not connect to the document service.';
    return 'The document service could not complete the request (HTTP ${error.status}).';
  }

  Future<void> _openDashboard() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VerificationDashboardScreen(state: widget.state),
      ),
    );
    if (mounted) await _load();
  }

  /// Returns true if the document's validUntil date has passed (local midnight IST).
  bool _expired(Map<String, dynamic> d) {
    final date = DateTime.tryParse(asString(d['validUntil']));
    if (date == null) return false;
    final now = DateTime.now();
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Single rule for "needs action", shared by the banner and its button.
  bool _needsAttention(Map<String, dynamic> d) {
    final renewal = d['renewal'];
    if (renewal is Map && renewal['status'] == 'in_review') return false;
    if (asBool(d['expiringSoon'])) return true;
    if (asString(d['type']) == 'driving_licence' && _expired(d)) return true;
    return !['verified', 'uploaded', 'in_review']
        .contains(asString(d['status']).toLowerCase());
  }

  Future<void> _view(Map<String, dynamic> d) async {
    try {
      final result = await widget.state.api.get(
        '/v1/documents/${d['id']}/files',
      );
      if (!mounted) return;
      if (result is! List || result.isEmpty) throw const FormatException();
      final images = result
          .whereType<Map>()
          .where((f) => f['contentType'] != 'application/pdf')
          .map((f) => base64Decode(f['data'] as String))
          .toList();
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final bytes in images)
                  InteractiveViewer(child: Image.memory(bytes)),
                if (images.length < result.length)
                  const Text('PDF preview is unavailable in this viewer.'),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        showToast(context, 'Could not load the document. Please retry.');
      }
    }
  }

  Future<void> _openDocument(String type, Map<String, dynamic>? d) async {
    if (d == null || widget.state.api.isLocalSession) {
      return _upload(type, d);
    }
    final status = asString(d['status']);
    final renewal = d['renewal'];
    final pending = renewal is Map && renewal['status'] == 'in_review';
    final canRenew =
        type == 'driving_licence' &&
        (status == 'verified' || status == 'expired') &&
        _expired(d) &&
        !pending;
    if (status == 'rejected' || status == 'pending_upload') {
      return _upload(type, d);
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(docLabel(type)),
              subtitle: Text(DocsScreen.subFor(d)),
            ),
            ListTile(
              title: const Text('View document'),
              onTap: () => Navigator.pop(ctx, 'view'),
            ),
            if (status == 'verified')
              ListTile(
                title: const Text('Request correction'),
                onTap: () => Navigator.pop(ctx, 'correction'),
              ),
            if (canRenew)
              ListTile(
                title: const Text('Renew licence'),
                onTap: () => Navigator.pop(ctx, 'renew'),
              ),
            if (pending) const ListTile(title: Text('Renewal in review')),
            if (renewal is Map && renewal['status'] == 'rejected')
              ListTile(
                title: const Text('Renewal rejected'),
                subtitle: Text(asString(renewal['rejectionReason'])),
              ),
            if (status == 'in_review') const ListTile(title: Text('In review')),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'view') {
      await _view(d);
      return;
    }
    if (action == 'renew') {
      await _upload(type, d);
      return;
    }
    if (action == 'correction') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => _CorrectionDialog(
          state: widget.state,
          documentId: asString(d['id']),
        ),
      );
      if (confirmed == true && mounted) await _load(afterChange: true);
    }
  }

  Future<void> _upload(String type, Map<String, dynamic>? existing) async {
    final saved = widget.state.getLocalDocument(type) ?? existing;
    final hadLocalSelection =
        widget.state.api.isLocalSession &&
        widget.state.getLocalDocument(type) != null;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadScreen(
          state: widget.state,
          type: type,
          existing: saved,
        ),
      ),
    );

    if (ok == true && mounted) {
      showToast(
        context,
        hadLocalSelection && widget.state.getLocalDocument(type) == null
            ? 'Local selection removed'
            : widget.state.api.isLocalSession
            ? '${docLabel(type)} saved on this device'
            : '${docLabel(type)} submitted for review',
      );
      await _load(afterChange: true);
      try {
        await widget.state.loadMe();
      } catch (_) {
        // The document list is already refreshed; the profile can retry later.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = _data?.documents ?? const <Map<String, dynamic>>[];
    final byType = <String, Map<String, dynamic>>{
      for (final d in docs) asString(d['type']): d,
    };

    // Frontend-only selections overlay the backend response so the cards
    // immediately reflect what was picked in this session (also offline).
    if (widget.state.api.isLocalSession) {
      for (final entry in widget.state.localDocuments.entries) {
        byType[entry.key] = entry.value;
      }
    }

    final attention = byType.values
        .where(
          (d) =>
              !widget.state.isBicycleVehicle ||
              !_vehicleDocTypes.contains(AppState.documentTypeKey(asString(d['type']))),
        )
        .where(_needsAttention)
        .toList();

    final missing = (_data?.missing ?? const <String>[])
        .where(
          (t) =>
              (!widget.state.isBicycleVehicle ||
                  !_vehicleDocTypes.contains(AppState.documentTypeKey(t))) &&
              (!widget.state.api.isLocalSession ||
                  !widget.state.localDocuments.containsKey(
                    AppState.documentTypeKey(t),
                  )),
        )
        .toList();
    // Driving licence, RC and insurance are mandatory for motor vehicles, even
    // when the server does not list them. Bicycles do not need them.
    if (_data != null &&
        _data!.requiredCount == null &&
        !widget.state.isBicycleVehicle) {
      for (final t in ['driving_licence', 'vehicle_rc', 'vehicle_insurance']) {
        if (byType[t] == null && !missing.contains(t)) missing.add(t);
      }
    }
    final nextType = missing.isNotEmpty ? missing.first : 'aadhaar';

    // Use the standard grid unless the backend reports document types outside
    // it (for example `passport`); in that case show only backend types.
    final grid = _visibleGrid;
    final standardTypes = grid.map((e) => e.$1).toSet();
    final backendTypes = <String>[
      for (final d in docs) asString(d['type']),
      ...missing,
    ]
        .where(
          (t) =>
              t.isNotEmpty &&
              (!widget.state.isBicycleVehicle ||
                  !_vehicleDocTypes.contains(AppState.documentTypeKey(t))),
        )
        .toSet()
        .toList();
    final hasCustomType = backendTypes.any(
      (t) => !standardTypes.contains(AppState.documentTypeKey(t)),
    );
    final types = hasCustomType
        ? backendTypes
        : grid.map((e) => e.$1).toList();

    // Each missing type is listed once, so it is counted once.
    final toUpload = <String>{
      for (final t in [
        ...missing,
        ...DocumentStatus.requiredTypesForVehicle(widget.state.vehicleType),
      ])
        AppState.documentTypeKey(t),
    }.where((t) => byType[t] == null).toList();

    return Scaffold(
      backgroundColor: C.bg,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(
              context,
              onAdd: () => _upload(nextType, byType[nextType]),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                28 + MediaQuery.of(context).padding.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null) ...[
                    Text(
                      _data == null
                          ? 'Document status is unavailable.'
                          : 'Showing previously loaded document status.',
                    ),
                    Text(_error!),
                    TextButton(
                      onPressed: _inFlight ? null : () => _load(),
                      child: const Text('Retry'),
                    ),
                  ],
                  if (_data != null) ...[
                    if (_data!.verifiedCount != null &&
                        _data!.requiredCount != null)
                      Text(
                        'Verified: ${_data!.verifiedCount} · Required: ${_data!.requiredCount}',
                      ),
                    // Status / Attention banner
                    _buildStatusBanner(
                      attention: attention,
                      toUpload: toUpload,
                      notAdded: types.where((t) => byType[t] == null).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Verification Dashboard card
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        onTap: _openDashboard,
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: C.line),
                            boxShadow: sh(8, 20, .04),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF5DB),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  LucideIcons.layoutGrid,
                                  size: 20,
                                  color: C.green,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Verification dashboard',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: C.ink,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Status, expiry and renewals in one place',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: C.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: Color(0xFF8A988F),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 2-column responsive document grid
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(14.5) / 14.5;
                        return GridView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: types.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount:
                                    constraints.maxWidth < 320 ||
                                        textScale > 1.3
                                    ? 1
                                    : 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                mainAxisExtent:
                                    200 +
                                    90 * math.max(0.0, textScale - 1),
                              ),
                          itemBuilder: (_, i) =>
                              _card(types[i], byType[types[i]], i),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, {required VoidCallback onAdd}) {
    final topPad = MediaQuery.of(context).padding.top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF083F2A), Color(0xFF1F7945)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 15,
              top: 18,
              width: 90,
              height: 120,
              child: Transform.rotate(
                angle: 25 * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0x3878B43C),
                    borderRadius: BorderRadius.circular(65),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 22),
              child: Row(
                children: [
                  Material(
                    color: const Color(0x24FFFFFF),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          LucideIcons.arrowLeft,
                          size: 19,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'My documents',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  // Material(
                  //   color: const Color(0x24FFFFFF),
                  //   shape: const CircleBorder(),
                  //   child: InkWell(
                  //     customBorder: const CircleBorder(),
                  //     onTap: onAdd,
                  //     child: const SizedBox(
                  //       width: 42,
                  //       height: 42,
                  //       child: Icon(
                  //         LucideIcons.plus,
                  //         size: 19,
                  //         color: Colors.white,
                  //       ),
                  //     ),
                  //   ),
                  // ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner({
    required List<Map<String, dynamic>> attention,
    required List<String> toUpload,
    required List<String> notAdded,
  }) {
    final attentionCount = attention.length;
    final missingCount = toUpload.length;
    final bool hasIssues = attentionCount > 0 || missingCount > 0;

    if (hasIssues) {
      final List<String> attentionReasons = [];

      if (attentionCount > 0) {
        final firstDoc = attention.first;
        final status = asString(firstDoc['status']);
        final type = asString(firstDoc['type']);
        if (status == 'rejected') {
          attentionReasons.add('${docLabel(type)} was not approved');
        } else if (status == 'expired' ||
            (type == 'driving_licence' && _expired(firstDoc))) {
          attentionReasons.add('${docLabel(type)} has expired');
        } else if (asBool(firstDoc['expiringSoon'])) {
          attentionReasons.add('${docLabel(type)} expires soon');
        } else {
          attentionReasons.add('${docLabel(type)} needs update');
        }
        if (attentionCount > 1) {
          attentionReasons.add('${attentionCount - 1} more need attention');
        }
      }

      if (missingCount > 0) {
        attentionReasons.add(
          'Documents still to upload',
        );
      }

      final message = '${attentionReasons.join('. ')}.';

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5D9),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFF0DC8C)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.alertTriangle,
              size: 18,
              color: Color(0xFF795109),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 19 / 13,
                      color: Color(0xFF795109),
                    ),
                  ),
                  // Also list the document types that have not been added yet.
                  if (notAdded.isNotEmpty)
                    Text(
                      'Documents not added yet: ${notAdded.map((t) => tr(context, docLabel(t))).join(', ')}.',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        height: 17 / 12,
                        color: Color(0xFF795109),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: () {
                if (attention.isNotEmpty) {
                  final doc = attention.first;
                  _openDocument(asString(doc['type']), doc);
                } else if (toUpload.isNotEmpty) {
                  _openDocument(toUpload.first, null);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: C.yellow,
                foregroundColor: const Color(0xFF3A3E34),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                minimumSize: const Size(0, 38),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                attentionCount > 0 ? 'VIEW' : 'UPLOAD',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF5DB),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDDEBC3)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.shieldCheck, size: 18, color: C.green),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _loading
                  ? 'Loading your documents…'
                  : 'No missing documents reported.',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: C.green,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(String type, Map<String, dynamic>? d, int index) {
    final gridIndex = _grid.indexWhere((e) => e.$1 == type);
    final tone = _thumbs[
      gridIndex >= 0 ? _grid[gridIndex].$2 : index % _thumbs.length
    ];
    final basePill = DocsScreen.pillFor(d);
    final p = d?['renewal'] is Map && d!['renewal']['status'] == 'in_review'
        ? ('Renewal pending', pillInfo.bg, pillInfo.fg)
        : d != null && type == 'driving_licence' && _expired(d)
        ? ('Expired', pillBad.bg, pillBad.fg)
        : basePill;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: () => _openDocument(type, d),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: p.$2 == pillWarn.bg ? const Color(0xFFF0DC8C) : C.line,
            ),
            boxShadow: sh(8, 20, .04),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 68,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: tone,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 12,
                      top: 14,
                      width: 26,
                      height: 26,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xBFFFFFFF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    for (final t in [17.0, 27.0, 36.0])
                      Positioned(
                        left: 46,
                        right: 14,
                        top: t,
                        height: 3.5,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(color: Color(0xFFA9C4A2)),
                        ),
                      ),
                    if (const ['driving_licence', 'vehicle_rc', 'vehicle_insurance'].contains(type))
                      Positioned(
                        right: 8,
                        top: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            child: Text(
                              'Mandatory',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: C.green,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (d == null)
                      const Positioned(
                        right: 10,
                        bottom: 10,
                        child: Icon(
                          LucideIcons.upload,
                          size: 18,
                          color: C.green,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              SizedBox(
                height: 20,
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    docLabel(type),
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 34,
                child: Text(
                  DocsScreen.subFor(d),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    height: 1.35,
                    color: C.muted,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Pill(label: p.$1, bg: p.$2, fg: p.$3, dot: p.$3),
            ],
          ),
        ),
      ),
    );
  }
}

class _CorrectionDialog extends StatefulWidget {
  const _CorrectionDialog({required this.state, required this.documentId});
  final AppState state;
  final String documentId;
  @override
  State<_CorrectionDialog> createState() => _CorrectionDialogState();
}

class _CorrectionDialogState extends State<_CorrectionDialog> {
  final reason = TextEditingController();
  final description = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    reason.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (reason.text.trim().length < 3 || description.text.trim().length < 3) {
      setState(() => error = 'Enter a reason and description.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final session = widget.state.sessionRevision;
    try {
      final result = await widget.state.api.post(
        '/v1/documents/${widget.documentId}/correction',
        body: {
          'reason': reason.text.trim(),
          'description': description.text.trim(),
        },
      );
      if (!mounted || session != widget.state.sessionRevision) return;
      if (result is! Map || result['id'] == null || result['status'] == null) {
        throw const FormatException();
      }
      final message = 'Ticket ${result['id']} · ${result['status']}';
      showToast(context, message);
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not create the ticket. Please retry.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Request correction'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Do not include Aadhaar, PAN or licence numbers.'),
          TextField(
            controller: reason,
            maxLength: 80,
            decoration: InputDecoration(labelText: tr(context, 'Reason')),
          ),
          TextField(
            controller: description,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(labelText: tr(context, 'Description')),
          ),
          if (error != null) Text(error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: busy ? null : submit,
        child: Text(busy ? 'Submitting…' : 'Submit'),
      ),
    ],
  );
}