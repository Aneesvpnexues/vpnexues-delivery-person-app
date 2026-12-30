import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../l10n/generated/app_localizations.dart';
import '../state/app_state.dart';
import '../ui/design.dart';
import 'about_screen.dart';
import 'bank_screen.dart';
import 'docs_screen.dart';
import 'personal_info_screen.dart';
import 'settings_screen.dart';
import 'sos_screen.dart';
import 'support_screen.dart';
import 'vehicle_screen.dart';
import '../i18n/tr_text.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.state, required this.onOpenTab});

  final AppState state;
  final ValueChanged<int> onOpenTab;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> with SingleTickerProviderStateMixin {
  List _methods = [];
  Map<String, dynamic>? _vehicle;
  int? _missing;
  int _expiring = 0;
  bool _out = false;
  late final AnimationController _enterCtrl;
  bool _documentsFailed = false;
  int _loadGeneration = 0;
  bool _methodsFailed = false;
  bool _vehicleFailed = false;

  bool _isBicycleVehicle(Map<String, dynamic>? v) =>
      v != null && v['type'] == 'bicycle';

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _load();
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    bool current() => mounted && generation == _loadGeneration;
    Future<void> loadMethods() async {
      try {
        final result = await widget.state.api.get('/v1/payout-methods');
        if (current()) {
          setState(() {
          _methods = mapList(result);
          _methodsFailed = false;
          });
        }
      } catch (_) {
        if (current()) setState(() => _methodsFailed = true);
      }
    }
    Future<void> loadVehicle() async {
      try {
        final result = await widget.state.api.get('/v1/vehicle');
        if (current()) {
          setState(() {
          _vehicle = result is Map ? Map<String, dynamic>.from(result) : null;
          _vehicleFailed = false;
          });
        }
      } catch (_) {
        if (current()) setState(() => _vehicleFailed = true);
      }
    }
    Future<void> loadDocs() async {
      try {
        final result = await widget.state.loadDocumentStatus();
        if (current()) {
          setState(() {
          _missing = result.missing.length;
          _expiring = result.documents
              .where((d) => asBool(d['expiringSoon'])).length;
          _documentsFailed = false;
          });
        }
      } catch (_) {
        if (current()) setState(() => _documentsFailed = true);
      }
    }
    await Future.wait([loadMethods(), loadVehicle(), loadDocs()]);
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  static const _kycColors = {
    'verified': Color(0xFFDFEE91),
    'in_review': Color(0xFFFFE08A),
    'not_started': Color(0xFFFFD0C8),
    'rejected': Color(0xFFFFD0C8),
  };

  static String _kycLabel(AppLocalizations l, String status) {
    switch (status) {
      case 'verified':
        return l.kycVerified;
      case 'in_review':
        return l.kycInReview;
      case 'rejected':
        return l.kycNeedsAttention;
      default:
        return l.kycNotStarted;
    }
  }


  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    final me = widget.state.partner ?? {};
    final rawKycStatus = asString(me['kycStatus'], 'not_started');
    final isFullSubmission = _missing == 0;
    final kycStatus = (rawKycStatus == 'not_started' && !_documentsFailed && isFullSubmission) ? 'in_review' : rawKycStatus;
    final kycColor = _kycColors[kycStatus] ?? _kycColors['not_started']!;
    final primary = _methods.where((m) => asBool(m['isPrimary'])).toList();
    final method = primary.isNotEmpty
        ? primary.first
        : (_methods.isNotEmpty ? _methods.first : null);
    final methodText = _methodsFailed ? 'Unavailable' : method == null
        ? l.notAdded
        : asString(method['type']) == 'upi'
            ? scalarText(method['upiVpa'])
            : '${asString(method['bankName'], 'Bank')} •••• ${asString(method['accountLast4'])}';
    final hub = asString(nestedMap(me['hub'])['name']);
    final city = asString(nestedMap(me['city'])['name']);
    final since = parseDate(me['partnerSince'] ?? me['createdAt']);

    final stats = [
      (asDouble(me['rating']).toStringAsFixed(1), l.statRating),
      (asInt(me['deliveries']).toString(), l.statDeliveries),
      (
        since == null ? '—' : DateFormat('MMM yyyy').format(since),
        l.statPartnerSince,
      ),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(
                  l: l,
                  me: me,
                  kycStatus: kycStatus,
                  kycColor: kycColor,
                  location: hub.isNotEmpty ? hub : city,
                  stats: stats,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StaggerFadeSlide(
                            animation: _enterCtrl,
                            tier: 1,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SectionLabel(l.secAccount),
                                const SizedBox(height: 10),
                                _MenuCard(
                                  rows: [
                                    _MenuRow(
                                      icon: LucideIcons.user,
                                      title: l.personalInfoTitle,
                                      onTap: () => _push(
                                        PersonalInfoScreen(state: widget.state),
                                      ),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.fileText,
                                      title: l.documentsTitle,
                                      right: _documentsFailed
                                          ? _pill('Unavailable')
                                          : (_missing != null && _missing! > 0)
                                              ? _pill(l.docsToUpload(_missing!))
                                              : _expiring > 0
                                                  ? _pill(l.docsExpiring(_expiring))
                                                  : null,
                                      onTap: () => _push(DocsScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.landmark,
                                      title: l.bankTitle,
                                      value: methodText,
                                      onTap: () => _push(BankScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.bike,
                                      title: l.vehicleTitle,
                                      value: _vehicleFailed
                                          ? 'Unavailable'
                                          : _vehicle == null
                                              ? l.notAdded
                                              : _isBicycleVehicle(_vehicle)
                                                  ? l.bicycle
                                                  : asString(
                                                      _vehicle!['registrationNumber'],
                                                      l.notAdded,
                                                    ),
                                      onTap: () =>
                                          _push(VehicleScreen(state: widget.state)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          StaggerFadeSlide(
                            animation: _enterCtrl,
                            tier: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SectionLabel(l.secAppSupport),
                                const SizedBox(height: 10),
                                _MenuCard(
                                  rows: [
                                    _MenuRow(
                                      icon: LucideIcons.globe,
                                      title: l.languageTitle,
                                      value: () {
                                        final lang = widget.state.locale.languageCode.trim();
                                        if (lang.isEmpty) return 'Eng';

                                        final short = lang.length > 3 ? lang.substring(0, 3) : lang;
                                        final formatted =
                                            short[0].toUpperCase() + short.substring(1).toLowerCase();

                                        return formatted == 'En' ? 'Eng' : formatted;
                                      }(),
                                      onTap: () =>
                                          _push(LanguageScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.messageCircle,
                                      title: l.helpSupport,
                                      onTap: () =>
                                          _push(SupportScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.alertTriangle,
                                      tileBg: const Color(0xFFFDE0DD),
                                      iconColor: const Color(0xFFC92526),
                                      title: l.sosContacts,
                                      onTap: () => _push(SosScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.info,
                                      title: l.aboutApp,
                                      onTap: () => _push(AboutScreen(state: widget.state)),
                                    ),
                                    _MenuRow(
                                      icon: LucideIcons.logOut,
                                      tileBg: const Color(0xFFFDE0DD),
                                      iconColor: const Color(0xFFC92526),
                                      title: l.logoutRow,
                                      onTap: () => setState(() => _out = true),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          BottomNav(
            active: 'profile',
            onTap: (k) => widget.onOpenTab({'home': 0, 'orders': 1, 'earnings': 2, 'profile': 3}[k] ?? 3),
          ),

          if (_out)
            Modal(
              onClose: () => setState(() => _out = false),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.logoutTitle,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.logoutBody,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 19 / 13,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Btn(
                    w: 324,
                    h: 48,
                    kind: BtnKind.danger,
                    icon: LucideIcons.logOut,
                    label: l.logoutBtn,
                    onTap: () async {
                      setState(() => _out = false);
                      await widget.state.logout();
                    },
                  ),
                  const SizedBox(height: 10),
                  Btn(
                    w: 324,
                    h: 48,
                    kind: BtnKind.outline,
                    label: l.cancelBtn,
                    onTap: () => setState(() => _out = false),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader({
    required AppLocalizations l,
    required Map<String, dynamic> me,
    required String kycStatus,
    required Color kycColor,
    required String location,
    required List<(String, String)> stats,
  }) {
    const statIcons = [LucideIcons.star, LucideIcons.packageCheck, LucideIcons.calendar];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF063A2A), Color(0xFF135837), Color(0xFF1F7945)],
            stops: [0.0, 0.52, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -36,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [C.lime.withValues(alpha: 0.18), C.lime.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 15,
              top: 30,
              width: 90,
              height: 130,
              child: Transform.rotate(
                angle: 25 * math.pi / 180,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0x2878B43C),
                    borderRadius: BorderRadius.circular(65),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                math.max(50.0, MediaQuery.of(context).padding.top + 14),
                20,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l.profileTitle,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 28 / 21,
                        ),
                      ),
                      BouncyTap(
                        onTap: () => _push(SettingsScreen(state: widget.state)),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                          ),
                          child: const Icon(
                            LucideIcons.settings,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 74,
                        height: 74,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF9CC42C),
                                    Color(0xFF247947),
                                  ],
                                ),
                                border: Border.all(
                                  color: const Color(0xFFDFEE91).withValues(alpha: 0.8),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    offset: const Offset(0, 8),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initials(widget.state.name),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (kycStatus == 'verified')
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF9CC42C),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF1A6A3F),
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    LucideIcons.check,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.state.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 28 / 21,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                if (asString(me['partnerCode']).isNotEmpty) ...[
                                  Container(
                                    height: 24,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: const Color(0x21FFFFFF),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFBFEAD0),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          asString(me['partnerCode']),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFFBFEAD0),
                                            height: 14 / 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Flexible(
                                  child: Container(
                                    height: 24,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: const Color(0x21FFFFFF),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: kycColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            _kycLabel(l, kycStatus),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: kycColor,
                                              height: 14 / 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (location.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                height: 24,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0x21FFFFFF),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      LucideIcons.mapPin,
                                      size: 11,
                                      color: Color(0xFFD7E8D8),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      location,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFFD7E8D8),
                                        height: 15.6 / 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  StaggerFadeSlide(
                    animation: _enterCtrl,
                    tier: 0,
                    child: Row(
                      children: [
                        for (var i = 0; i < stats.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              height: 70,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.15),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(statIcons[i], size: 13, color: const Color(0xFFDFEE91)),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            stats[i].$1,
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    stats[i].$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFFDFEEE0),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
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

  static Widget _pill(String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Pill(
          label: label,
          bg: pillWarn.bg,
          fg: pillWarn.fg,
          dot: pillWarn.fg,
        ),
      );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: C.accent,
          letterSpacing: 1.2,
          height: 15.4 / 11,
        ),
      ),
    );
  }
}

class _MenuRow {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.value,
    this.right,
    this.onTap,
    this.tileBg,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? right;
  final VoidCallback? onTap;
  final Color? tileBg;
  final Color? iconColor;
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.rows});

  final List<_MenuRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? scheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? scheme.outline : C.line),
        boxShadow: isDark ? const [] : sh(8, 20, .04),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: isDark ? scheme.outline : C.tint5,
                  ),
                InkWell(
                  onTap: rows[i].onTap,
                  child: SizedBox(
                    height: 58,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: rows[i].tileBg ??
                                  (isDark
                                      ? scheme.surfaceContainerHighest
                                      : const Color(0xFFEEF5DB)),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: rows[i].tileBg == null
                                    ? (isDark
                                        ? scheme.outline
                                        : const Color(0xFFD9E8BE))
                                    : const Color(0xFFF3C4BE),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              rows[i].icon,
                              size: 18,
                              color: rows[i].iconColor ??
                                  (isDark ? scheme.primary : C.green),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              rows[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: isDark ? scheme.onSurface : C.ink,
                              ),
                            ),
                          ),
                          if (rows[i].right != null) rows[i].right!,
                          if (rows[i].value != null) ...[
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 135),
                              child: Text(
                                rows[i].value!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? scheme.onSurfaceVariant
                                      : C.muted,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                            color: isDark
                                ? scheme.onSurfaceVariant
                                : const Color(0xFF8A988F),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
