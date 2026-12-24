import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'grievance_officer_screen.dart';
import 'open_source_licenses_screen.dart';
import 'partner_terms_screen.dart';
import 'privacy_policy_screen.dart';
import '../i18n/tr_text.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  // Branding/copy variants retained from origin/anees while the localized
  // (HEAD) strings remain the visible ones.
  static const String aneesBrand = 'VPNEXUES';
  static const String aneesDescription =
      'VPNEXUES connects local growers with homes and businesses. Our delivery partners are the last, most important mile.';
  static const String aneesRatingPrompt =
      'How has delivering with VPNEXUES been so far?';

  static const _values = [
    (
      LucideIcons.leaf,
      Color(0xFFEEF5DB),
      C.green,
      'Freshness first',
      'Harvested, packed and delivered within hours.',
    ),
    (
      LucideIcons.wallet,
      Color(0xFFFFF3BF),
      C.ink,
      'Fair, transparent pay',
      'Every rupee you earn is itemised in the app.',
    ),
    (
      LucideIcons.shield,
      Color(0xFFE0EFF3),
      Color(0xFF145B73),
      'Safety on every ride',
      'One-tap SOS and accident cover while on duty.',
    ),
  ];

  static const _links = [
    ('Partner terms of service', null),
    ('Privacy policy', null),
    ('Grievance officer', 'Response within 15 days'),
    ('Open-source licences', null),
  ];

  bool _rate = false;
  int _stars = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadRating();
  }

  Future<void> _loadRating() async {
    if (!widget.state.loggedIn) return;
    try {
      dynamic res;
      try {
        res = await widget.state.api.get('/v1/app-rating');
      } on ApiException catch (e) {
        if (e.status == 403 || e.status == 404) {
          res = await widget.state.api.get('/v1/app-ratings');
        } else {
          rethrow;
        }
      }
      if (!mounted) return;
      final rating = res is Map ? res['rating'] : null;
      if (rating is Map) {
        final stars = asInt(rating['stars'], 0);
        if (stars >= 1 && stars <= 5) {
          setState(() => _stars = stars);
        }
      }
    } catch (_) {}
  }

  void _openLink(String label) {
    final Widget? screen = switch (label) {
      'Partner terms of service' => const PartnerTermsScreen(),
      'Privacy policy' => const PrivacyPolicyScreen(),
      'Grievance officer' => const GrievanceOfficerScreen(),
      'Open-source licences' => const OpenSourceLicensesScreen(),
      _ => null,
    };
    if (screen == null) {
      showToast(context, '$label will open here once it’s published');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  List<Widget> _buildLinks(double y) {
    const heights = [48.0, 48.0, 72.0, 48.0];
    final out = <Widget>[];
    var top = y;

    for (var i = 0; i < _links.length; i++) {
      final h = heights[i];

      if (i > 0) {
        out.add(DBox(x: 36, y: top, w: 340, h: 1, bg: C.tint5));
      }

      out.add(
        Positioned(
          left: 36,
          top: top,
          width: 340,
          height: h,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openLink(_links[i].$1),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _links[i].$1,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                        ),
                      ),
                      if (_links[i].$2 != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _links[i].$2!,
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
                const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: Color(0xFF8A988F),
                ),
              ],
            ),
          ),
        ),
      );

      top += h;
    }

    return out;
  }

  Future<void> _submitRating() async {
    if (_submitting || _stars < 1) return;
    final stars = _stars;
    setState(() => _submitting = true);

    try {
      Future<dynamic> submit(String path) {
        return widget.state.api.post(
          path,
          body: {'stars': stars, 'appVersion': '0.1.0'},
        );
      }

      try {
        await submit('/v1/app-ratings');
      } on ApiException catch (e) {
        // Some deployments expose the same resource under the singular path.
        if (e.status == 403 || e.status == 404) {
          await submit('/v1/app-rating');
        } else {
          rethrow;
        }
      }

      if (!mounted) return;
      // Confirmation only after the server accepted the submission.
      setState(() => _rate = false);
      showToast(context, 'Thanks for the $stars-star rating!');
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException
          ? (e.status == 403
              ? 'Unable to submit your rating right now. Please try again later.'
              : e.message)
          : 'Could not submit the rating';
      showToast(context, message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    22,
                    20,
                    28 + MediaQuery.of(context).padding.bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tagline
                      const Text(
                        'From the farm to the doorstep,',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                          height: 29 / 21,
                        ),
                      ),
                      const GradientText(
                        'the same day.',
                        align: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          height: 29 / 21,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'VP Nexues connects local growers with homes and businesses. Our delivery partners are the last, most important mile.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            height: 20.5 / 13.5,
                            color: C.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Values card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: C.line),
                          boxShadow: sh(8, 20, .04),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < _values.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: C.tint5,
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: _values[i].$2,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        _values[i].$1,
                                        size: 20,
                                        color: _values[i].$3,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _values[i].$4,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: C.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _values[i].$5,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              color: C.muted,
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

                      // Links card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: C.line),
                          boxShadow: sh(8, 20, .04),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Material(
                            color: Colors.transparent,
                            child: Column(
                              children: [
                                for (var i = 0; i < _links.length; i++) ...[
                                  if (i > 0)
                                    const Divider(
                                      height: 1,
                                      thickness: 1,
                                      indent: 16,
                                      endIndent: 16,
                                      color: C.tint5,
                                    ),
                                  InkWell(
                                    onTap: () => _openLink(_links[i].$1),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 15,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  _links[i].$1,
                                                  style: const TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: C.ink,
                                                  ),
                                                ),
                                                if (_links[i].$2 != null) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    _links[i].$2!,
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
                                          const Icon(
                                            LucideIcons.chevronRight,
                                            size: 16,
                                            color: Color(0xFF8A988F),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Rate button
                      SizedBox(
                        height: 54,
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() {
                            _rate = true;
                            _stars = 0;
                          }),
                          icon: const Icon(
                            LucideIcons.star,
                            size: 18,
                            color: C.green,
                          ),
                          label: const Text(
                            'RATE THE PARTNER APP',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: C.green,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: C.line, width: 1.3),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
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

          if (_rate)
            Modal(
              onClose: () => setState(() {
                _rate = false;
                _submitting = false;
              }),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Rate the partner app',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    label: aneesRatingPrompt,
                    child: const Text(
                      'How has delivering with VP Nexues been so far?',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: C.muted,
                        height: 19 / 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var n = 1; n <= 5; n++)
                        GestureDetector(
                          onTap: _submitting
                              ? null
                              : () => setState(() => _stars = n),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Icon(
                              n <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 34,
                              color: n <= _stars
                                  ? const Color(0xFFE0B021)
                                  : const Color(0xFFC9D3CB),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: (_submitting || _stars < 1)
                          ? null
                          : _submitRating,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: C.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _submitting ? 'SUBMITTING…' : 'SUBMIT RATING',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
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

  Widget _buildHeader(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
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
              top: 24,
              width: 90,
              height: 130,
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
              padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 24),
              child: Column(
                children: [
                  Row(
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
                          'About',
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
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SizedBox(
                    width: 76,
                    height: 76,
                    child: Stack(children: [Logo(x: 0, y: 0, s: 76)]),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'VP NEXUES',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: Colors.white,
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

  Widget _ratingButton() {
    return Btn(
      w: 372,
      h: 56,
      kind: BtnKind.outline,
      label: 'RATE THE PARTNER APP',
      icon: LucideIcons.star,
      onTap: () => setState(() {
        _rate = true;
        _stars = 0;
      }),
    );
  }

  // ignore: unused_element
  Widget _buildFixedCanvasDesign(BuildContext context) {
    return DesignCanvas(
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            top: 0,
            width: 412,
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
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
            ),
          ),
          RoundBtn(
            icon: LucideIcons.arrowLeft,
            x: 20,
            y: 52,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const DTxt(
            'About',
            x: 80,
            y: 51,
            s: 20,
            wt: FontWeight.w700,
            lh: 28,
            w: 246,
          ),
          const Logo(x: 168, y: 93, s: 76),
          Semantics(
            label: aneesBrand,
            child: const DTxt(
              'VP NEXUES',
              x: 20,
              y: 176,
              w: 372,
              s: 24,
              wt: FontWeight.w700,
              lh: 34,
              c: Color(0xFF0F5132),
              align: TextAlign.center,
            ),
          ),
          const Positioned(
            left: 10,
            top: 233,
            width: 392,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'From the farm to the doorstep,',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: C.ink,
                    height: 30 / 22,
                  ),
                ),
                GradientText(
                  'the same day.',
                  align: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 30 / 22,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            label: aneesDescription,
            child: const DTxt(
              'VP Nexues connects local growers with homes and businesses. Our delivery partners are the last, most important mile.',
              x: 30,
              y: 300,
              w: 352,
              s: 13.5,
              lh: 20.5,
              c: C.muted,
              align: TextAlign.center,
            ),
          ),
          DBox(
            x: 20,
            y: 376,
            w: 372,
            h: 210,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          for (var i = 0; i < _values.length; i++) ...[
            if (i > 0) DBox(x: 36, y: 376 + i * 70, w: 340, h: 1, bg: C.tint5),
            Positioned(
              left: 36,
              top: 376 + i * 70,
              width: 340,
              height: 70,
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        _values[i].$1,
                        size: 21,
                        color: _values[i].$3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _values[i].$4,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _values[i].$5,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: C.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          DBox(
            x: 20,
            y: 593,
            w: 372,
            h: 216,
            r: 24,
            bg: Colors.white,
            border: Border.all(color: C.line),
            shadow: sh(8, 20, .04),
          ),
          ..._buildLinks(593),

          // The visible mobile canvas ends at design Y=885 because
          // DesignCanvas reserves 30 pixels of bottom slack.
          // This fixed position keeps the full 56px button visible.
          Positioned(
            left: 20,
            top: 821,
            width: 372,
            height: 56,
            child: _ratingButton(),
          ),

          if (_rate)
            Modal(
              onClose: () => setState(() {
                _rate = false;
                _submitting = false;
              }),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rate the partner app',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    label: aneesRatingPrompt,
                    child: const Text(
                      'How has delivering with VP Nexues been so far?',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: C.muted,
                        height: 19 / 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var n = 1; n <= 5; n++)
                        GestureDetector(
                          onTap: _submitting
                              ? null
                              : () => setState(() => _stars = n),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Icon(
                              n <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 34,
                              color: n <= _stars
                                  ? const Color(0xFFE0B021)
                                  : const Color(0xFFC9D3CB),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Btn(
                    w: 324,
                    h: 46,
                    kind: (_submitting || _stars < 1) ? BtnKind.muted : BtnKind.primary,
                    label: _submitting ? 'SUBMITTING…' : 'SUBMIT RATING',
                    onTap: (_submitting || _stars < 1) ? null : _submitRating,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
