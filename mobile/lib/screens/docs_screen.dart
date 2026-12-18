import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../models/verification_models.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'document_upload_screen.dart';
import 'verification_dashboard_screen.dart';

class DocsScreen extends StatefulWidget {
  const DocsScreen({super.key, required this.state});

  final AppState state;

  static (String, Color, Color) pillFor(Map<String, dynamic>? d) {
    if (d == null) return ('Not added', pillBad.bg, pillBad.fg);
    final status = asString(d['status']);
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
    if (status == 'pending_upload') {
      return ('Pending', pillWarn.bg, pillWarn.fg);
    }
    return ('Unavailable', C.tint5, C.muted);
  }

  static String subFor(Map<String, dynamic>? d) {
    if (d == null) return 'Tap to upload';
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
  VerificationSnapshot? _snapshot;
  bool _loading = true;
  Object? _error;
  Future<void>? _request;
  int? _activeRequestId;
  String? _partnerId;
  int _generation = 0;
  int _sessionGeneration = 0;

  @override
  void initState() {
    super.initState();
    _partnerId = widget.state.partnerId;
    _sessionGeneration = widget.state.api.sessionGeneration;
    widget.state.addListener(_onAppStateChanged);
    _load();
  }

  @override
  void dispose() {
    widget.state.removeListener(_onAppStateChanged);
    _generation++;
    super.dispose();
  }

  void _onAppStateChanged() {
    final next = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    if (next == _partnerId && session == _sessionGeneration) return;
    _sessionGeneration = session;
    _partnerId = next;
    _generation++;
    if (!mounted) return;
    setState(() {
      _snapshot = null;
      _error = next == null
          ? 'Your session has ended. Sign in again to view documents.'
          : null;
      _loading = next != null;
    });
    if (next != null) {
      final pending = _request;
      if (pending == null) {
        _load();
      } else {
        pending.whenComplete(() {
          if (mounted && widget.state.partnerId == next) _load();
        });
      }
    }
  }

  Future<void> _load() {
    if (_request != null) return _request!;
    final requestId = ++_generation;
    _activeRequestId = requestId;
    final requestPartner = widget.state.partnerId;
    final requestSession = widget.state.api.sessionGeneration;
    setState(() {
      _loading = _snapshot == null;
      _error = null;
    });
    final future = Future<void>.microtask(() async {
      try {
        if (requestPartner == null) {
          throw ApiException(
            401,
            'UNAUTHENTICATED',
            'Sign in again to view documents.',
          );
        }
        final response = await widget.state.api.get('/v1/documents');
        if (!_current(requestId, requestPartner, requestSession)) return;
        if (response is! Map) {
          throw const FormatException('The document response is invalid.');
        }
        final parsed = VerificationSnapshot.fromJson(
          Map<String, dynamic>.from(response),
        );
        setState(() {
          _snapshot = parsed;
          _error = null;
        });
      } catch (error) {
        if (!_current(requestId, requestPartner, requestSession)) return;
        setState(() => _error = error);
      } finally {
        if (_activeRequestId == requestId) {
          _activeRequestId = null;
          _request = null;
        }
        if (_current(requestId, requestPartner, requestSession)) {
          setState(() => _loading = false);
        }
      }
    });
    _request = future;
    return future;
  }

  bool _current(int requestId, String? partner, int session) =>
      mounted &&
      requestId == _generation &&
      partner == widget.state.partnerId &&
      session == widget.state.api.sessionGeneration;

  Future<void> _openDashboard() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VerificationDashboardScreen(state: widget.state),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _upload(String type, Map<String, dynamic>? existing) async {
    if (_error != null || widget.state.partnerId == null) return;
    final partner = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadScreen(
          state: widget.state,
          type: type,
          existing: existing,
        ),
      ),
    );
    if (ok == true && mounted && partner == widget.state.partnerId && session == widget.state.api.sessionGeneration) {
      showToast(context, '${docLabel(type)} submitted for review');
      await widget.state.loadMe();
      if (mounted) await _load();
    }
  }

  static const _cream = Color(0xFFFAFAF2);
  static const _forest = Color(0xFF064D32);
  static const _muted = Color(0xFF576B60);
  static const _line = Color(0xFFE0E9DA);

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final docs = snapshot?.documents ?? const <VerificationDocument>[];
    final byType = {for (final d in docs) d.type: d};
    final required = snapshot?.requiredDocuments ?? const <VerificationDocument>[];
    final attention = required.where((d) => d.needsAction).toList();
    final missing = required.where((d) => d.displayStatus == 'missing').toList();
    final uploadable = required.where((d) => d.canSubmit).toList();
    final types = <String>{...?snapshot?.requiredTypes, ...docs.map((d) => d.type)}.toList();
    final first = uploadable.isEmpty ? null : uploadable.first;
    final canAct = _error == null && !_loading && widget.state.partnerId != null;
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _forest,
        title: const Text('My documents', style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w800, fontSize: 20)),
        actions: [
          IconButton(
            tooltip: 'Refresh documents',
            onPressed: _loading ? null : () => _load(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filled(
              tooltip: 'Add or update document',
              style: IconButton.styleFrom(backgroundColor: _forest, foregroundColor: Colors.white),
              onPressed: !canAct || first == null ? null : () => _chooseUpload(uploadable, byType),
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            const Positioned(right: -65, top: -80, child: _PastelOrb(size: 220)),
            RefreshIndicator(
              color: _forest,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _summaryPanel(_summaryText(snapshot, missing, attention), snapshot, first, byType, canAct),
                  const SizedBox(height: 14),
                  _dashboardEntry(),
                  const SizedBox(height: 20),
                  if (_loading && snapshot == null)
                    const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator(color: _forest)))
                  else if (types.isNotEmpty) ...[
                    Row(children: [
                      const Expanded(child: Text('Your documents', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _forest))),
                      Text('${types.length} items', style: const TextStyle(color: _muted, fontSize: 12)),
                    ]),
                    const SizedBox(height: 12),
                    LayoutBuilder(builder: (context, constraints) {
                      final scale = MediaQuery.textScalerOf(context).scale(1);
                      final columns = constraints.maxWidth < 300 || scale > 1.3 ? 1 : constraints.maxWidth >= 700 ? 3 : 2;
                      const gap = 12.0;
                      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                      return Wrap(
                        spacing: gap, runSpacing: gap,
                        children: [for (final type in types) SizedBox(width: width, child: _card(type, byType[type], required, canAct))],
                      );
                    }),
                  ] else if (!_loading && _error == null)
                    const Padding(padding: EdgeInsets.all(16), child: Text('No document records available.', style: TextStyle(color: _muted))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? _map(VerificationDocument? d) => d == null ? null : {
    'id': d.id, 'type': d.type, 'status': d.status,
    'numberMasked': d.numberMasked,
    'fileUrl': d.fileUrl,
    'submittedAt': d.submittedAt?.toIso8601String(),
    'reviewedAt': d.reviewedAt?.toIso8601String(),
    'validUntil': d.validUntil?.toIso8601String(),
    'rejectionReason': d.rejectionReason,
    'expiringSoon': d.isExpiringSoon,
  };

  Future<void> _chooseUpload(List<VerificationDocument> items, Map<String, VerificationDocument> byType) async {
    final partner = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    final type = await showModalBottomSheet<String>(context: context, useSafeArea: true, isScrollControlled: true, builder: (context) => SafeArea(child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Choose a document', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Flexible(child: ListView(shrinkWrap: true, children: [for (final d in items) ListTile(leading: const Icon(Icons.upload_file_rounded), title: Text(docLabel(d.type)), onTap: () => Navigator.pop(context, d.type))])),
      ]),
    )));
    if (type != null && mounted && partner == widget.state.partnerId && session == widget.state.api.sessionGeneration) await _upload(type, _map(byType[type]));
  }

  String _summaryText(
    VerificationSnapshot? snapshot,
    List<VerificationDocument> missing,
    List<VerificationDocument> attention,
  ) {
    if (_error != null && snapshot != null) {
      return 'Could not refresh. These records may be out of date; tap retry.';
    }
    if (_loading && snapshot == null) {
      return 'Loading your documents…';
    }
    if (_error != null && snapshot == null) {
      return 'Document status is unavailable. Retry to load your records.';
    }
    if (snapshot == null || !snapshot.requirementsKnown) {
      return 'Required documents are not available yet. Refresh to try again.';
    }
    if (snapshot.hasCountMismatch) {
      return 'Document totals are inconsistent. Refresh to check your status.';
    }
    if (snapshot.requiredCount == 0) {
      return 'No required documents were returned for this account.';
    }
    if (missing.isNotEmpty) {
      return '${missing.length} required document${missing.length == 1 ? ' is' : 's are'} still missing.';
    }
    if (attention.isNotEmpty) {
      return '${attention.length} document${attention.length == 1 ? ' needs' : 's need'} an update.';
    }
    if (snapshot.inReviewCount > 0) {
      return '${snapshot.inReviewCount} document${snapshot.inReviewCount == 1 ? ' is' : 's are'} under review.';
    }
    if (snapshot.verifiedCount == snapshot.requiredCount) {
      return 'All required documents are verified.';
    }
    return 'Check the document statuses below for the latest details.';
  }

  Widget _summaryPanel(String text, VerificationSnapshot? snapshot, VerificationDocument? first, Map<String, VerificationDocument> byType, bool canAct) {
    final warning = _error != null || first != null;
    final tone = warning ? const Color(0xFF8A5A13) : _forest;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: warning ? const [Color(0xFFFFFBED), Color(0xFFFFEBC2)] : const [Color(0xFFF0F8DE), Color(0xFFCDE8A4)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: warning ? const Color(0xFFEEDBAA) : const Color(0xFFD5E6C1)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: Colors.white.withAlpha(155), shape: BoxShape.circle), child: Icon(warning ? Icons.info_outline_rounded : Icons.verified_user_outlined, color: tone, size: 25)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: TextStyle(color: tone, fontFamily: 'Inter', fontWeight: FontWeight.w800, fontSize: 15, height: 1.3)),
            if (_error == null && snapshot != null && snapshot.inReviewCount > 0) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Our team is reviewing your submitted documents.', style: TextStyle(color: _muted, fontSize: 12, height: 1.4))),
          ])),
        ]),
        if (_error != null || (canAct && first != null)) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _error != null ? () => _load() : first == null ? null : () => _upload(first.type, _map(byType[first.type])), icon: Icon(_error != null ? Icons.refresh : Icons.upload_file), label: Text(_error != null ? 'Retry' : 'Update document'), style: TextButton.styleFrom(foregroundColor: tone))),
        ],
      ]),
    );
  }

  Widget _dashboardEntry() => Material(
    color: _forest,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: _forest)),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      leading: Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.dashboard_outlined, color: Colors.white)),
      title: const Text('Verification dashboard', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 15)),
      subtitle: const Text('Track status, expiry and renewals', style: TextStyle(color: Color(0xFFD1E8D0), fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white),
      onTap: _openDashboard,
    ),
  );

  (Color, Color, IconData, String) _art(String type) => switch (type) {
    'aadhaar' => (const Color(0xFFE0EDC5), const Color(0xFF557D36), Icons.badge_outlined, 'ID'),
    'pan' => (const Color(0xFFD7EDF9), const Color(0xFF347B9A), Icons.credit_card_rounded, 'PAN'),
    'driving_licence' => (const Color(0xFFFFF0C7), const Color(0xFF9D6E21), Icons.directions_car_outlined, 'DL'),
    'vehicle_rc' => (const Color(0xFFFFE3C8), const Color(0xFF99501C), Icons.directions_car_outlined, 'RC'),
    'vehicle_insurance' => (const Color(0xFFE7DAF7), const Color(0xFF68429B), Icons.verified_user_outlined, ''),
    'selfie' => (const Color(0xFFF9DEE2), const Color(0xFF994354), Icons.face_retouching_natural, ''),
    _ => (const Color(0xFFE0EDC5), const Color(0xFF557D36), Icons.description_outlined, ''),
  };

  Widget _card(String type, VerificationDocument? record, List<VerificationDocument> required, bool canAct) {
    VerificationDocument? effective = record;
    for (final item in required) {
      if (item.type == type) { effective = item; break; }
    }
    final d = _map(record);
    final p = DocsScreen.pillFor(d);
    final art = _art(type);
    final canUpload = canAct && (effective?.canSubmit ?? false);
    final expired = effective?.displayStatus == 'expired';
    final status = expired ? ('Expired', pillBad.bg, pillBad.fg) : p;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: _line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _details(type, record, canUpload),
        child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _DocumentArt(background: art.$1, foreground: art.$2, icon: art.$3, label: art.$4),
          const SizedBox(height: 10),
          Text(docLabel(type), style: const TextStyle(fontFamily: 'Inter', color: _forest, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.calendar_today_outlined, size: 13, color: _muted),
            const SizedBox(width: 5),
            Expanded(child: Text(DocsScreen.subFor(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 11.5, height: 1.3))),
          ]),
          const SizedBox(height: 9),
          Pill(label: status.$1, bg: status.$2, fg: status.$3, dot: status.$3),
          if (canUpload) ...[
            const SizedBox(height: 4),
            TextButton.icon(onPressed: () => _upload(type, d), icon: const Icon(Icons.upload_outlined, size: 16), label: Text(record == null ? 'Upload' : 'Update'), style: TextButton.styleFrom(foregroundColor: _forest)),
          ],
        ])),
      ),
    );
  }

  Future<void> _details(String type, VerificationDocument? d, bool canUpload) async {
    final partner = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    final map = _map(d);
    final p = d?.displayStatus == 'expired' ? ('Expired', pillBad.bg, pillBad.fg) : DocsScreen.pillFor(map);
    final upload = await showModalBottomSheet<bool>(context: context, useSafeArea: true, isScrollControlled: true, showDragHandle: true, builder: (context) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 0, 22, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(docLabel(type), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _forest)),
      const SizedBox(height: 10),
      Pill(label: p.$1, bg: p.$2, fg: p.$3, dot: p.$3),
      const SizedBox(height: 14),
      if (d == null) const Text('This document has not been submitted.'),
      if (d?.numberMasked != null) Text('Document number: ${d!.numberMasked}'),
      if (d?.submittedAt != null) Text('Submitted: ${dateOnly(d!.submittedAt)}'),
      if (d?.reviewedAt != null) Text('Reviewed: ${dateOnly(d!.reviewedAt)}'),
      if (d?.validUntil != null) Text('Valid until: ${dateOnly(d!.validUntil)}'),
      if (d?.dateExpired == true) const Text('The recorded expiry date has passed.', style: TextStyle(color: Color(0xFF9D382A))),
      if (d?.rejectionReason != null) Text('Review feedback: ${d!.rejectionReason}'),
      if (d?.status == 'in_review') const Text('Your document is awaiting review.'),
      if (canUpload) ...[
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context, true), style: FilledButton.styleFrom(backgroundColor: _forest, minimumSize: const Size(0, 48)), child: Text(d == null ? 'Upload document' : 'Update document'))),
      ],
    ]))));
    if (upload == true && mounted && partner == widget.state.partnerId && session == widget.state.api.sessionGeneration) await _upload(type, map);
  }
}

class _PastelOrb extends StatelessWidget {
  const _PastelOrb({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: Container(width: size, height: size, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE7F1D8))));
}

class _DocumentArt extends StatelessWidget {
  const _DocumentArt({required this.background, required this.foreground, required this.icon, required this.label});
  final Color background, foreground;
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    height: 76,
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), gradient: LinearGradient(colors: [Colors.white, background], begin: Alignment.topLeft, end: Alignment.bottomRight)),
    child: Stack(alignment: Alignment.center, children: [
      Positioned(right: -25, bottom: -45, child: Container(width: 130, height: 100, decoration: BoxDecoration(shape: BoxShape.circle, color: foreground.withAlpha(20)))),
      Transform.rotate(angle: -0.035, child: Container(
        width: 84, height: 50,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: Colors.white.withAlpha(165), borderRadius: BorderRadius.circular(9), border: Border.all(color: foreground.withAlpha(180), width: 1.5), boxShadow: [BoxShadow(color: foreground.withAlpha(30), blurRadius: 6, offset: const Offset(0, 3))]),
        child: Row(children: [Icon(icon, color: foreground, size: 25), const SizedBox(width: 6), Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (label.isNotEmpty) Text(label, textScaler: TextScaler.noScaling, style: TextStyle(color: foreground, fontSize: 8, fontWeight: FontWeight.w800)),
          for (final w in [1.0, .8, .6]) Padding(padding: const EdgeInsets.only(top: 3), child: FractionallySizedBox(widthFactor: w, child: Container(height: 2.5, decoration: BoxDecoration(color: foreground.withAlpha(135), borderRadius: BorderRadius.circular(3))))),
        ]))]),
      )),
    ]),
  );
}
