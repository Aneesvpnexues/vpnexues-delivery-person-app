import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/labels.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'document_upload_screen.dart';

class DocsScreen extends StatefulWidget {
  const DocsScreen({super.key, required this.state});

  final AppState state;

  static (String, Color, Color) pillFor(
    AppLocalizations l,
    Map<String, dynamic>? d,
  ) {
    if (d == null) return (l.notAdded, pillBad.bg, pillBad.fg);

    final status = asString(d['status']);
    if (status == 'uploaded')
      return (l.statusUploaded, pillInfo.bg, pillInfo.fg);

    if (status == 'verified') {
      return asBool(d['expiringSoon'])
          ? (l.statusExpiring, pillWarn.bg, pillWarn.fg)
          : (l.statusVerified, pillOk.bg, pillOk.fg);
    }

    if (status == 'in_review') {
      return (l.statusInReview, pillInfo.bg, pillInfo.fg);
    }

    if (status == 'rejected') {
      return (l.statusReupload, pillBad.bg, pillBad.fg);
    }

    if (status == 'expired') {
      return (l.statusExpired, pillBad.bg, pillBad.fg);
    }

    return (l.statusPending, pillWarn.bg, pillWarn.fg);
  }

  static String subFor(BuildContext context, Map<String, dynamic>? d) {
    final l = AppLocalizations.of(context);
    final m = MaterialLocalizations.of(context);
    if (d == null) return l.tapToUpload;
    if (asString(d['fileName']).isNotEmpty) return asString(d['fileName']);

    if (asString(d['rejectionReason']).isNotEmpty) {
      return asString(d['rejectionReason']);
    }

    if (d['validUntil'] != null) {
      final v = parseDate(d['validUntil']);
      final date = v == null ? '' : m.formatShortDate(v);
      return asString(d['status']) == 'expired'
          ? l.expiredOn(date)
          : l.validTill(date);
    }

    if (asString(d['numberMasked']).isNotEmpty) {
      return asString(d['numberMasked']);
    }

    final submitted = parseDate(d['submittedAt']);
    return l.submittedOn(
      submitted == null
          ? dateOnly(d['submittedAt'])
          : m.formatShortDate(submitted),
    );
  }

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
  ];

  static const _thumbs = [
    [Color(0xFFE6F1CF), Color(0xFFD5E6B4)],
    [Color(0xFFE0EFF5), Color(0xFFC2E1EC)],
    [Color(0xFFFFF2BB), Color(0xFFFDE492)],
  ];

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onDocumentsChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onDocumentsChanged);
    super.dispose();
  }

  void _onDocumentsChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _upload(String type) async {
    final existing = widget.state.getLocalDocument(type);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DocumentUploadScreen(
          state: widget.state,
          type: type,
          existing: existing,
        ),
      ),
    );

    if (saved == true && mounted) {
      showToast(
        context,
        AppLocalizations.of(context)
            .docSavedToast(docText(AppLocalizations.of(context), type)),
      );
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final byType = <String, Map<String, dynamic>>{};
    for (final entry in widget.state.localDocuments.entries) {
      byType[entry.key] = entry.value;
    }
    final attention = <Map<String, dynamic>>[];
    final missing = _grid
        .map((item) => item.$1)
        .where((type) => !byType.containsKey(type))
        .toList();

    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          SingleChildScrollView(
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
                        l.myDocsTitle,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 28 / 20,
                          color: C.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _upload(missing.isNotEmpty ? missing.first : 'aadhaar'),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: sh(4, 12, .05),
                        ),
                        child: const Center(child: Icon(LucideIcons.plus, size: 20, color: C.green)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (attention.isNotEmpty || missing.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5D9),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFF0DC8C)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(LucideIcons.alertTriangle, size: 16, color: Color(0xFF795109)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            attention.isNotEmpty
                                ? (asString(attention.first['status']) == 'rejected'
                                      ? l.docNotApproved(docText(l, asString(attention.first['type'])))
                                      : asString(attention.first['status']) == 'expired'
                                      ? l.docHasExpired(docText(l, asString(attention.first['type'])))
                                      : l.docExpiresSoon(docText(l, asString(attention.first['type']))))
                                : l.docsStillToUpload(missing.length, missing.map((t) => docText(l, t)).join(', ')),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              height: 19.5 / 13.5,
                              color: Color(0xFF795109),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Btn(
                          w: 90,
                          h: 40,
                          fs: 13,
                          kind: BtnKind.yellow,
                          label: attention.isNotEmpty ? l.updateBtn : l.uploadBtn,
                          onTap: () => _upload(missing.isNotEmpty ? missing.first : 'aadhaar'),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF5DB),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFDDEBC3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(LucideIcons.shieldCheck, size: 16, color: C.green),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            missing.isNotEmpty ? l.docsStillToAdd(missing.length) : l.allDocsSelected,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              height: 19.5 / 13.5,
                              color: C.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardW = (constraints.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (var i = 0; i < _grid.length; i++)
                          SizedBox(
                            width: cardW,
                            child: _card(i, byType[_grid[i].$1]),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showToast(context, l.verificationDashboardSoon),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: C.line),
                      boxShadow: sh(8, 20, .04),
                    ),
                    child: Row(
                      children: [
                        const Tile(s: 44, icon: LucideIcons.layoutGrid, isize: 20),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.verificationDashboard,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: C.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l.verificationDashboardSub,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: C.muted,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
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

  Widget _card(int i, Map<String, dynamic>? d) {
    final l = AppLocalizations.of(context);
    final type = _grid[i].$1;
    final tone = _thumbs[_grid[i].$2];
    final p = DocsScreen.pillFor(l, d);

    return GestureDetector(
      onTap: () => _upload(type),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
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
              height: 60,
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
                      top: t,
                      width: 101,
                      height: 3.5,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(color: Color(0xFFA9C4A2)),
                      ),
                    ),
                  if (d == null)
                    const Positioned(
                      right: 10,
                      bottom: 10,
                      child: Icon(LucideIcons.upload, size: 18, color: C.green),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Text(
              docText(l, type),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: C.ink,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              DocsScreen.subFor(context, d),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: C.muted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Pill(label: p.$1, bg: p.$2, fg: p.$3, dot: p.$3),
          ],
        ),
      ),
    );
  }
}
