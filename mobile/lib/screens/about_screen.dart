import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  static const _values = [
    (LucideIcons.leaf, Color(0xFFEEF5DB), C.green),
    (LucideIcons.wallet, Color(0xFFFFF3BF), C.ink),
    (LucideIcons.shield, Color(0xFFE0EFF3), Color(0xFF145B73)),
  ];

  static const _links = [0, 1, 2, 3];

  static String _valueTitle(AppLocalizations l, int i) => switch (i) {
    0 => l.valueFreshnessTitle,
    1 => l.valuePayTitle,
    _ => l.valueSafetyTitle,
  };

  static String _valueSub(AppLocalizations l, int i) => switch (i) {
    0 => l.valueFreshnessSub,
    1 => l.valuePaySub,
    _ => l.valueSafetySub,
  };

  static String _linkLabel(AppLocalizations l, int i) => switch (i) {
    0 => l.linkTerms,
    1 => l.linkPrivacy,
    2 => l.linkGrievance,
    _ => l.linkLicences,
  };

  static String? _linkSub(AppLocalizations l, int i) =>
      i == 2 ? l.linkGrievanceSub : null;

  bool _rate = false;
  int _stars = 5;

  Future<void> _submitRating() async {
    setState(() => _rate = false);

    try {
      await widget.state.api.post(
        '/v1/app-rating',
        body: {'stars': _stars, 'appVersion': '0.1.0'},
      );

      if (!mounted) return;
      showToast(context, AppLocalizations.of(context).thanksRating(_stars));
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          e is ApiException
              ? e.message
              : AppLocalizations.of(context).errSubmitRating,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DesignCanvas(
      child: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFF1F6E3),
                        Color(0xFFF1F6E3),
                        Color(0xFFE4EED0),
                        Color(0xFFE4EED0),
                      ],
                      stops: [0, 0.62, 0.62, 1],
                    ),
                  ),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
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
                                l.aboutTitle,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  height: 28 / 20,
                                  color: C.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Logo(s: 76),
                      const SizedBox(height: 10),
                      Text(
                        l.brandName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          height: 34 / 24,
                          color: Color(0xFF0F5132),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        l.taglineLine1,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                          height: 1.5,
                        ),
                      ),
                      GradientText(
                        l.taglineLine2,
                        align: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l.aboutBody,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          height: 20.5 / 13.5,
                          color: C.muted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: C.line),
                          boxShadow: sh(8, 20, .04),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _values.length; i++) ...[
                              if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: C.tint5),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Center(
                                        child: Icon(_values[i].$1, size: 21, color: _values[i].$3),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _valueTitle(l, i),
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: C.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _valueSub(l, i),
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              color: C.muted,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: C.line),
                          boxShadow: sh(8, 20, .04),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _links.length; i++) ...[
                              if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: C.tint5),
                              InkWell(
                                onTap: () => showToast(context, l.linkSoonToast(_linkLabel(l, i))),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _linkLabel(l, i),
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: C.ink,
                                              ),
                                            ),
                                            if (_linkSub(l, i) != null) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                _linkSub(l, i)!,
                                                style: const TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 12,
                                                  color: C.muted,
                                                  height: 1.45,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Padding(
                                        padding: EdgeInsets.only(top: 2),
                                        child: Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFF8A988F)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Btn(
                        w: double.infinity,
                        h: 56,
                        kind: BtnKind.outline,
                        label: l.ratePartnerAppBtn,
                        icon: LucideIcons.star,
                        onTap: () => setState(() => _rate = true),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_rate)
            Modal(
              onClose: () => setState(() => _rate = false),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.rateAppTitle,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.rateAppQuestion,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: C.muted,
                      height: 19 / 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var n = 1; n <= 5; n++)
                        GestureDetector(
                          onTap: () => setState(() => _stars = n),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Icon(
                              LucideIcons.star,
                              size: 34,
                              color: n <= _stars ? const Color(0xFFE0B021) : const Color(0xFFC9D3CB),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Btn(
                    w: double.infinity,
                    h: 46,
                    label: l.submitRatingBtn,
                    onTap: _submitRating,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
