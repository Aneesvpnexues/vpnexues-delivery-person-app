import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../i18n/tr_text.dart';
import '../models/verification_models.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'document_upload_screen.dart';
import 'support_screen.dart';

class VerificationDashboardScreen extends StatefulWidget {
  const VerificationDashboardScreen({super.key, required this.state});

  final AppState state;

  @override
  State<VerificationDashboardScreen> createState() =>
      _VerificationDashboardScreenState();
}

class _VerificationDashboardScreenState
    extends State<VerificationDashboardScreen> {
  VerificationSnapshot? _snapshot;
  Object? _error;
  bool _loading = true;
  bool _refreshing = false;
  Future<void>? _request;
  int? _activeRequestId;
  int _generation = 0;
  int _sessionGeneration = 0;
  String? _partnerId;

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
    final nextId = widget.state.partnerId;
    final nextSession = widget.state.api.sessionGeneration;
    if (nextId == _partnerId && nextSession == _sessionGeneration) return;
    _partnerId = nextId;
    _sessionGeneration = nextSession;
    _generation++;
    if (!mounted) return;
    setState(() {
      _snapshot = null;
      _error = nextId == null
          ? 'Your session has ended. Sign in again to view verification.'
          : null;
      _loading = nextId != null;
      _refreshing = false;
    });
    if (nextId != null) {
      final pending = _request;
      if (pending == null) {
        _load();
      } else {
        pending.whenComplete(() {
          if (mounted && widget.state.partnerId == nextId) _load();
        });
      }
    }
  }

  Future<void> _load({bool refreshProfile = false}) {
    final pending = _request;
    if (pending != null) return pending;
    final requestId = ++_generation;
    _activeRequestId = requestId;
    final requestSession = widget.state.api.sessionGeneration;
    final requestPartner = widget.state.partnerId;
    final expectedPartner = requestPartner ?? '';
    setState(() {
      _loading = _snapshot == null;
      _refreshing = _snapshot != null;
      _error = null;
    });
    final future = Future<void>.microtask(() async {
      try {
        if (requestPartner == null) {
          throw ApiException(
            401,
            'UNAUTHENTICATED',
            'Sign in again to view verification.',
          );
        }
        if (refreshProfile) await widget.state.loadMe();
        if (!_isCurrent(requestId, requestSession, expectedPartner)) return;
        final response = await widget.state.api.get('/v1/documents');
        if (!_isCurrent(requestId, requestSession, expectedPartner)) return;
        if (response is! Map) {
          throw const FormatException('The verification response is invalid.');
        }
        final data = Map<String, dynamic>.from(response);
        // Driving licence, RC and insurance are mandatory for motor vehicles,
        // even when the server does not list them. Bicycles do not need them.
        final docs = data['documents'];
        final missing = data['missing'];
        if (data['requiredDocuments'] == null &&
            data['requiredCount'] == null &&
            docs is List &&
            missing is List &&
            !widget.state.isBicycleVehicle) {
          data['missing'] = [
            ...missing,
            for (final t in ['driving_licence', 'vehicle_rc', 'vehicle_insurance'])
              if (!docs.any((d) => d is Map && d['type'] == t) &&
                  !missing.contains(t))
                t,
          ];
        }
        final snapshot = VerificationSnapshot.fromJson(data);
        if (!mounted ||
            !_isCurrent(requestId, requestSession, expectedPartner)) {
          return;
        }
        setState(() {
          _snapshot = snapshot;
          _error = null;
        });
      } catch (error) {
        if (!mounted ||
            !_isCurrent(requestId, requestSession, expectedPartner)) {
          return;
        }
        setState(() => _error = error);
      } finally {
        if (_activeRequestId == requestId) {
          _activeRequestId = null;
          _request = null;
        }
        if (mounted && _isCurrent(requestId, requestSession, expectedPartner)) {
          setState(() {
            _loading = false;
            _refreshing = false;
          });
        }
      }
    });
    _request = future;
    return future;
  }

  bool _isCurrent(int generation, int session, String partner) =>
      mounted &&
      generation == _generation &&
      session == widget.state.api.sessionGeneration &&
      partner == widget.state.partnerId;

  Future<void> _refresh() async {
    final pending = _request;
    if (pending != null) await pending;
    if (!mounted) return;
    await _load(refreshProfile: true);
  }

  Future<void> _upload(VerificationDocument document) async {
    if (!document.canSubmit) return;
    final partner = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadScreen(
          state: widget.state,
          type: document.type,
          existing: _existingMap(document),
        ),
      ),
    );
    if (result == true && mounted && partner == widget.state.partnerId &&
        session == widget.state.api.sessionGeneration) {
      await _load(refreshProfile: true);
    }
  }

  Map<String, dynamic> _existingMap(VerificationDocument document) => {
    'id': document.id,
    'type': document.type,
    'status': document.status,
    'numberMasked': document.numberMasked,
    'validUntil': document.validUntil?.toIso8601String(),
    'submittedAt': document.submittedAt?.toIso8601String(),
    'reviewedAt': document.reviewedAt?.toIso8601String(),
    'rejectionReason': document.rejectionReason,
    'expiringSoon': document.expiringSoon,
  };

  bool _needsAttention(VerificationDocument d) =>
      d.canSubmit || d.dateExpired || d.isExpiringSoon ||
      const {'missing', 'pending_upload', 'rejected', 'expired'}
          .contains(d.displayStatus);

  bool _wasSubmitted(VerificationDocument d) =>
      !(const {'missing', 'pending_upload'}.contains(d.status)) &&
      (d.submittedAt != null ||
          const {'in_review', 'verified', 'rejected', 'expired'}.contains(d.status));

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final required = snapshot?.requiredDocuments ?? <VerificationDocument>[];
    final actions = required.where(_needsAttention).toList();
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF2),
      body: Stack(children: [
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFFFAFAF2), Color(0xFFFAFAF2), Color(0xFFF1F6E9)])))),
        Positioned(top: -115, right: -75, child: IgnorePointer(child: Container(width: 280, height: 250, decoration: const BoxDecoration(color: Color(0xFFE3EFD3), shape: BoxShape.circle)))),
        SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: _header()),
          if (_refreshing || _loading)
            const LinearProgressIndicator(color: C.green, minHeight: 2),
          Expanded(child: RefreshIndicator(color: C.green, onRefresh: _refresh,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
                if (_loading && snapshot == null) _loadingCard()
                else if (_error != null && snapshot == null)
                  _errorCard(message: _error is ApiException ? (_error as ApiException).message :
                    'Could not load verification details. Check your connection and retry.', onRetry: () => _load())
                else if (snapshot != null) ...[
                  if (_error != null) ...[_inlineError(onRetry: _refresh), const SizedBox(height: 8)],
                  if (snapshot.hasCountMismatch) ...[
                    const _InfoBanner(icon: LucideIcons.info, text: 'Document totals are inconsistent. Refresh to confirm your progress.', tone: _Tone.neutral),
                    const SizedBox(height: 8),
                  ],
                  _statusCard(snapshot),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _sectionTitle('Action required', '${actions.length}'),
                    const SizedBox(height: 6),
                    for (final document in actions) ...[
                      _actionCard(document), const SizedBox(height: 6),
                    ],
                  ],
                  const SizedBox(height: 12),
                  _sectionTitle('Required documents', snapshot.requirementsKnown ? '${snapshot.requiredCount} items' : 'Unavailable'),
                  const SizedBox(height: 6),
                  if (!snapshot.requirementsKnown)
                    const _InfoBanner(icon: LucideIcons.info, text: 'Required documents are unavailable. Refresh to try again.', tone: _Tone.neutral)
                  else if (required.isEmpty)
                    const _InfoBanner(icon: LucideIcons.fileCheck2, text: 'No required documents were returned for this account.', tone: _Tone.neutral)
                  else _documentGroup(required),
                  if (snapshot.additionalDocuments.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _glass(child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      leading: const Icon(LucideIcons.fileText, color: C.green, size: 20),
                      title: Text('Other documents (${snapshot.additionalDocuments.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 14)),
                      children: [for (final document in snapshot.additionalDocuments) _documentTile(document)],
                    )),
                  ],
                  const SizedBox(height: 4),
                  Center(child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => SupportScreen(state: widget.state))),
                    icon: const Icon(LucideIcons.lifeBuoy, size: 17),
                    label: const Text('Need help? Contact support'),
                    style: TextButton.styleFrom(foregroundColor: C.green, minimumSize: const Size(48, 48)),
                  )),
                ],
              ],
            ),
          )),
        ])),
      ]),
    );
  }

  Widget _glass({required Widget child, Color tint = const Color(0xF5FFFFFF)}) =>
    ClipRRect(borderRadius: BorderRadius.circular(18), child: DecoratedBox(decoration: BoxDecoration(color: tint,
        borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE0EBE0))), child: child),
    );

  Widget _header() => Row(children: [
    IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(Icons.arrow_back, color: C.ink)),
    const Expanded(child: Text('Verification', style: TextStyle(fontFamily: 'Inter',
      fontSize: 21, fontWeight: FontWeight.w800, color: C.ink))),
    IconButton(tooltip: 'Refresh verification status', onPressed: _loading || _refreshing ? null : _refresh,
      icon: const Icon(Icons.refresh, color: C.green)),
  ]);

  Widget _statusCard(VerificationSnapshot snapshot) {
    final known = snapshot.requirementsKnown && snapshot.requiredCount > 0 && !snapshot.hasCountMismatch;
    final count = snapshot.requiredDocuments.where(_wasSubmitted).length;
    final fraction = known ? (count / snapshot.requiredCount).clamp(0.0, 1.0).toDouble() : 0.0;
    final attention = snapshot.requiredDocuments.any(_needsAttention);
    final kyc = widget.state.kycStatus;
    final submittedCount = snapshot.requiredDocuments.where(_wasSubmitted).length;
    final isFullSubmission = snapshot.requirementsKnown && snapshot.requiredCount > 0 && 
                             submittedCount == snapshot.requiredCount;
    final status = switch (kyc) {
      'verified' => 'Verified',
      'in_review' || _ when isFullSubmission => 'In review',
      'not_started' => 'Not started',
      _ => 'Unavailable',
    };
    final title = !known ? 'Check your status' : attention ? 'Complete your next step' :
      kyc == 'verified' && snapshot.verifiedCount == snapshot.requiredCount ? 'Documents verified' :
      kyc == 'in_review' || isFullSubmission ? 'Application under review' : 'Track your verification';
    final metrics = [('Verified', snapshot.verifiedCount, const Color(0xFFF6FBEF), const Color(0xFF296B31)), ('In review', snapshot.inReviewCount, const Color(0xFFDEEFF9), const Color(0xFF245F80)), ('Needs action', snapshot.actionCount, const Color(0xFFFFF0C7), const Color(0xFF825605))];
    final ring = Semantics(label: 'Document submission progress',
      value: known ? '${(fraction * 100).round()} percent' : 'Unavailable',
      child: SizedBox(width: 72, height: 72, child: Stack(alignment: Alignment.center, children: [
        SizedBox.expand(child: CircularProgressIndicator(value: fraction, strokeWidth: 6,
          backgroundColor: const Color(0xFFBDD7A0), color: const Color(0xFF4D8C22))),
        Padding(padding: const EdgeInsets.all(12), child: FittedBox(fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [Text(known ? '${(fraction * 100).round()}%' : '—', style: const TextStyle(color: Color(0xFF064D32), fontSize: 20, fontWeight: FontWeight.w800)), const Text('Submitted', style: TextStyle(color: Color(0xFF41684C), fontSize: 9))]))),
      ])));
    final overview = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('KYC status: $status', style: const TextStyle(color: Color(0xFF41684C), fontSize: 12)),
      const SizedBox(height: 4),
      Text(title, style: const TextStyle(color: Color(0xFF064D32), fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
      const SizedBox(height: 5),
      Text(known ? '$count of ${snapshot.requiredCount} documents submitted' : 'Submission progress unavailable',
        style: const TextStyle(color: Color(0xFF42634E), fontSize: 13)),
      Text(known ? '${snapshot.verifiedCount} of ${snapshot.requiredCount} verified' : 'Approval progress unavailable',
        style: const TextStyle(color: Color(0xFF42634E), fontSize: 12)),
    ]);
    return Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
      boxShadow: sh(3, 12, .035)), child: ClipRRect(borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF1F8DE), Color(0xFFCDE8A4)])))),
        Positioned(top: -55, right: -30, child: Container(width: 160, height: 160,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x55B5D88B)))),
        Container(
          padding: const EdgeInsets.all(14), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFD7E5C8))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LayoutBuilder(builder: (context, constraints) => constraints.maxWidth < 225 || MediaQuery.textScalerOf(context).scale(14) > 21
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [overview, const SizedBox(height: 8), ring])
              : Row(children: [Expanded(child: overview), const SizedBox(width: 10), ring])),
            const SizedBox(height: 10),
            if (known) Semantics(label: 'Document approval progress', value: '${snapshot.verifiedCount} of ${snapshot.requiredCount}',
              child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(
                value: snapshot.progress.clamp(0.0, 1.0).toDouble(), minHeight: 4, color: const Color(0xFF4D8C22), backgroundColor: const Color(0xFFBDD7A0)))),
            const SizedBox(height: 10),
            Container(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6), decoration: BoxDecoration(
              color: const Color(0xAAFFFFFF), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFEDF4E4))),
              child: LayoutBuilder(builder: (context, constraints) {
                final items = [for (final metric in metrics) Container(margin: const EdgeInsets.symmetric(horizontal: 2), padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3), decoration: BoxDecoration(color: metric.$3, borderRadius: BorderRadius.circular(10)), child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(known ? '${metric.$2}' : '—', style: TextStyle(color: metric.$4, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(metric.$1, textAlign: TextAlign.center, style: TextStyle(color: metric.$4, fontSize: 11)),
                ]))];
                return constraints.maxWidth < 205 || MediaQuery.textScalerOf(context).scale(12) > 18
                  ? Wrap(spacing: 16, runSpacing: 8, children: items)
                  : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final item in items) Expanded(child: item)]);
              })),
            if (kyc == 'verified' && (!known || attention || snapshot.verifiedCount != snapshot.requiredCount)) ...[
              const SizedBox(height: 8), const Text('Some documents need attention. Refresh or contact support.', style: TextStyle(color: Color(0xFF825605), fontSize: 12)),
            ],
          ]),
        ),
      ]),
    ));
  }

  Widget _actionCard(VerificationDocument document) {
    final status = document.displayStatus;
    final action = status == 'missing' || status == 'pending_upload' ? 'Upload' :
      status == 'verified' || status == 'expired' ? 'Renew' : 'Resubmit';
    return _glass(tint: const Color(0xECFFF5DC), child: Padding(padding: const EdgeInsets.all(10),
      child: Row(children: [
        Icon(_documentIcon(document.type), color: _toneColor(_documentTone(document)), size: 24),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(docLabel(document.type), style: const TextStyle(color: C.ink, fontWeight: FontWeight.w800, fontSize: 14)),
          Text(_statusLabel(document), style: TextStyle(color: _toneColor(_documentTone(document)), fontSize: 12)),
          if (document.rejectionReason != null && status == 'rejected')
            Text(document.rejectionReason!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.ink, fontSize: 12)),
        ])),
        const SizedBox(width: 6),
        FilledButton(onPressed: document.canSubmit ? () => _upload(document) : () => _showDetails(document),
          style: FilledButton.styleFrom(backgroundColor: C.green, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 12)),
          child: Text(document.canSubmit ? action : 'Details')),
      ]),
    ));
  }

  Widget _documentGroup(List<VerificationDocument> documents) => _glass(child: Material(
    type: MaterialType.transparency,
    child: Column(children: [
      for (var i = 0; i < documents.length; i++) ...[
        if (i > 0) const Divider(height: 1, indent: 52, endIndent: 12, color: Color(0xFFE7EDE1)),
        _documentTile(documents[i]),
      ],
    ]),
  ));

  Widget _documentTile(VerificationDocument document) => ListTile(
    key: ValueKey('verification-${document.type}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    minTileHeight: 48, dense: true, visualDensity: VisualDensity.standard,
    leading: Container(width: 32, height: 32, decoration: BoxDecoration(color: _documentPalette(document.type).$1, borderRadius: BorderRadius.circular(10)),
      child: Icon(_documentIcon(document.type), color: _documentPalette(document.type).$2, size: 18)),
    title: Text(docLabel(document.type), style: const TextStyle(color: C.ink, fontWeight: FontWeight.w700, fontSize: 14)),
    subtitle: Text(_statusLabel(document), style: TextStyle(color: _toneColor(_documentTone(document)), fontSize: 12, fontWeight: FontWeight.w600)),
    trailing: const Icon(Icons.chevron_right, color: C.muted, size: 20),
    onTap: () => _showDetails(document),
  );

  Future<void> _showDetails(VerificationDocument document) async {
    final partner = widget.state.partnerId;
    final session = widget.state.api.sessionGeneration;
    final state = widget.state;
    if (partner == null) return;
    final upload = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      useSafeArea: true, showDragHandle: true, backgroundColor: const Color(0xFFF5F9F2),
      builder: (sheetContext) => AnimatedBuilder(animation: state, builder: (context, _) {
        if (state.partnerId != partner || state.api.sessionGeneration != session) {
          return const Padding(padding: EdgeInsets.all(24), child: Text('Your session has changed. Close this panel.'));
        }
        return SafeArea(top: false, child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: _documentCard(document, onAction: () => Navigator.of(sheetContext).pop(true))));
      }),
    );
    if (upload == true && mounted && state.partnerId == partner && state.api.sessionGeneration == session) {
      await _upload(document);
    }
  }

  Widget _sectionTitle(String title, String trailing) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: C.ink,
          ),
        ),
      ),
      Text(
        trailing,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: C.muted,
        ),
      ),
    ],
  );

  Widget _documentCard(VerificationDocument document, {VoidCallback? onAction}) {
    final status = document.displayStatus;
    final tone = _documentTone(document);
    final title = docLabel(document.type);
    final actionLabel = status == 'missing' || status == 'pending_upload'
        ? (document.type == 'selfie' ? 'Upload selfie' : 'Upload')
        : status == 'verified' || status == 'expired'
        ? 'Renew'
        : 'Resubmit';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _needsAttention(document) ? const Color(0xFFFFFAEE) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: C.line),
        boxShadow: sh(4, 14, .035),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _toneBg(tone),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _documentIcon(document.type),
                  color: _toneColor(tone),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: C.ink,
                      ),
                    ),
                    if (document.numberMasked != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        document.numberMasked!,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: C.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            ],
          ),
          const SizedBox(height: 8),
          _StatusBadge(label: _statusLabel(document), tone: tone),
          if (document.canSubmit && (status == 'missing' || status == 'pending_upload')) ...[
            const SizedBox(height: 8),
            const Text('Submit this document to continue verification.', style: TextStyle(color: C.muted, fontSize: 13)),
          ],
          if (document.submittedAt != null ||
              document.reviewedAt != null ||
              document.validUntil != null) ...[
            const SizedBox(height: 13),
            Wrap(
              spacing: 14,
              runSpacing: 7,
              children: [
                if (document.submittedAt != null)
                  _dateLabel('Submitted', document.submittedAt!),
                if (document.reviewedAt != null)
                  _dateLabel('Reviewed', document.reviewedAt!),
                if (document.validUntil != null)
                  _dateLabel(
                    document.dateExpired ? 'Expired' : 'Expires',
                    document.validUntil!,
                  ),
              ],
            ),
          ],
          if (document.rejectionReason != null && status == 'rejected') ...[
            const SizedBox(height: 12),
            _InfoBanner(
              icon: LucideIcons.messageCircleWarning,
              text: document.rejectionReason!,
              tone: _Tone.danger,
            ),
          ],
          if (document.dateExpired && document.status != 'expired') ...[
            const SizedBox(height: 10),
            const _InfoBanner(
              icon: LucideIcons.calendarX2,
              text: 'The recorded expiry date has passed. Check the renewal requirements with support if needed.',
              tone: _Tone.danger,
            ),
          ] else if (document.isExpiringSoon && status == 'verified') ...[
            const SizedBox(height: 10),
            const _InfoBanner(
              icon: LucideIcons.calendarClock,
              text: 'This document expires soon.',
              tone: _Tone.warning,
            ),
          ],
          if (document.canSubmit) ...[
            const SizedBox(height: 13),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAction ?? () => _upload(document),
                icon: const Icon(LucideIcons.upload, size: 16),
                label: Text(actionLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: C.green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dateLabel(String label, DateTime value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '${tr(context, label)}: ',
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          color: C.muted,
        ),
      ),
      Text(
        dateOnly(value),
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          color: C.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );

  Widget _loadingCard() => const Center(
    child: Padding(
      padding: EdgeInsets.all(44),
      child: CircularProgressIndicator(color: C.green),
    ),
  );

  Widget _errorCard({required String message, required VoidCallback onRetry}) =>
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.line),
        ),
        child: Column(
          children: [
            const Icon(Icons.cloud_off_outlined, size: 38, color: C.muted),
            const SizedBox(height: 12),
            const Text(
              'Verification details unavailable',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: C.ink,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                height: 1.45,
                color: C.muted,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: FilledButton.styleFrom(backgroundColor: C.green),
            ),
          ],
        ),
      );

  Widget _inlineError({required VoidCallback onRetry}) => _InfoBanner(
    icon: LucideIcons.wifiOff,
    text: 'Could not refresh the latest status. The displayed records may be out of date.',
    tone: _Tone.warning,
    action: TextButton(onPressed: onRetry, child: const Text('Retry')),
  );

  _Tone _documentTone(VerificationDocument document) {
    if (document.isExpiringSoon && document.displayStatus == 'verified') {
      return _Tone.warning;
    }
    return switch (document.displayStatus) {
      'verified' => _Tone.success,
      'in_review' => _Tone.info,
      'rejected' || 'expired' => _Tone.danger,
      'missing' || 'pending_upload' => _Tone.warning,
      _ => _Tone.neutral,
    };
  }

  String _statusLabel(VerificationDocument document) {
    if (document.isExpiringSoon && document.displayStatus == 'verified') {
      return 'Expiring soon';
    }
    return switch (document.displayStatus) {
      'missing' => 'Missing',
      'pending_upload' => 'Pending upload',
      'in_review' => 'In review',
      'verified' => 'Verified',
      'rejected' => 'Rejected',
      'expired' => 'Expired',
      _ => 'Status unavailable',
    };
  }

  (Color, Color) _documentPalette(String type) => switch (type) {
    'aadhaar' => (const Color(0xFFE0EDC5), const Color(0xFF557D36)),
    'pan' => (const Color(0xFFD7EDF9), const Color(0xFF245F80)),
    'driving_licence' => (const Color(0xFFFFF0C7), const Color(0xFF825605)),
    'vehicle_rc' => (const Color(0xFFFFE3C8), const Color(0xFF99501C)),
    'vehicle_insurance' => (const Color(0xFFE7DAF7), const Color(0xFF68429B)),
    'selfie' => (const Color(0xFFF9DEE2), const Color(0xFF994354)),
    _ => (const Color(0xFFE0EDC5), const Color(0xFF557D36)),
  };

  IconData _documentIcon(String type) => switch (type) {
    'vehicle_rc' => Icons.directions_car_outlined,
    'driving_licence' => LucideIcons.idCard,
    'aadhaar' => Icons.badge_outlined,
    'pan' => Icons.credit_card_rounded,
    'vehicle_insurance' || 'pucc' => LucideIcons.shieldCheck,
    'selfie' => LucideIcons.userRound,
    _ => LucideIcons.fileText,
  };
}

enum _Tone { success, info, warning, danger, neutral }

Color _toneColor(_Tone tone) => switch (tone) {
  _Tone.success => C.green,
  _Tone.info => const Color(0xFF145B73),
  _Tone.warning => const Color(0xFF825605),
  _Tone.danger => const Color(0xFFB3261E),
  _Tone.neutral => C.muted,
};

Color _toneBg(_Tone tone) => switch (tone) {
  _Tone.success => const Color(0xFFE5F1D9),
  _Tone.info => const Color(0xFFE8F1F7),
  _Tone.warning => const Color(0xFFFFF0D4),
  _Tone.danger => const Color(0xFFFDE0DD),
  _Tone.neutral => C.tint5,
};

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.tone});
  final String label;
  final _Tone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: _toneBg(tone),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        color: _toneColor(tone),
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.text,
    required this.tone,
    this.action,
  });
  final IconData icon;
  final String text;
  final _Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: _toneBg(tone),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: _toneColor(tone)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              height: 1.4,
              color: _toneColor(tone),
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}
